--- test/spec.lua —— 不启动 yazi，用假的 fcitx5-remote 跑一遍状态机。
--- 运行：lua test/spec.lua

local root = (arg and arg[0] or "test/spec.lua"):match("^(.*)[/\\][^/\\]+$") or "."
local plugin = root .. "/../main.lua"

local log, ime, tasks

-- 假的 Command：spawn 立即记账，output 先 yield 一次模拟异步 IO。
local Builder = {}
Builder.__index = Builder

function Builder:arg(v)
	self.args[#self.args + 1] = v
	return self
end
function Builder:stdin() return self end
function Builder:stdout() return self end
function Builder:stderr() return self end
function Builder:spawn()
	log[#log + 1] = self.prog .. " " .. table.concat(self.args, " ")
	if self.args[1] == "-o" then
		ime = "2"
	elseif self.args[1] == "-c" then
		ime = "1"
	end
end
function Builder:output()
	log[#log + 1] = self.prog
	coroutine.yield()
	return { stdout = ime .. "\n", stderr = "" }
end

Command = setmetatable({ NULL = 0, PIPED = 1 }, {
	__call = function(_, prog)
		return setmetatable({ prog = prog, args = {} }, Builder)
	end,
})

ya = {}
function ya.async(fn) tasks[#tasks + 1] = coroutine.create(fn) end

Status = {}
function Status:children_add(fn)
	self.hook = fn
	return 1
end

local layer_name = "mgr"
cx = { layer = setmetatable({}, { __tostring = function() return layer_name end }) }

local function pump()
	while #tasks > 0 do
		local co = table.remove(tasks, 1)
		local ok, err = coroutine.resume(co)
		assert(ok, err)
		if coroutine.status(co) ~= "dead" then
			tasks[#tasks + 1] = co
		end
	end
end

local function render() Status.hook(Status) end
local function at(name)
	layer_name = name
	render()
end

local function check(desc, expected)
	local want, got = table.concat(expected, " | "), table.concat(log, " | ")
	if want ~= got then
		error(("%s\n  期望: [%s]\n  实际: [%s]"):format(desc, want, got), 2)
	end
	log = {}
end

local function boot()
	log, tasks, ime, layer_name = {}, {}, "1", "mgr"
	dofile(plugin):setup()
	render()
	pump()
	check("启动：mgr 强制英文", { "fcitx5-remote -c" })
end

boot()

at("input")
pump()
check("首次进 input：不改变状态", {})

ime = "2" -- 用户在输入框里切到中文
at("mgr")
pump()
check("离开 input：先读状态，再切英文", { "fcitx5-remote", "fcitx5-remote -c" })

at("input")
pump()
check("再进 input：恢复中文", { "fcitx5-remote -o" })

at("cmp")
at("input")
pump()
check("cmp 与 input 之间来回：不打扰", {})

ime = "1" -- 用户在输入框里切回英文
at("mgr")
pump()
check("离开 input：记住英文", { "fcitx5-remote", "fcitx5-remote -c" })

at("input")
pump()
check("再进 input：恢复英文", { "fcitx5-remote -c" })

ime = "2" -- 输入框里切到中文，然后 mgr/input 快速来回（query 还没返回）
at("mgr")
at("input")
pump()
check("快速离开又回来：顺序仍是 读 → 关 → 恢复", { "fcitx5-remote", "fcitx5-remote -c", "fcitx5-remote -o" })
assert(ime == "2", "最终应停在中文")

at("mgr")
pump()
check("回到 mgr：继续英文", { "fcitx5-remote", "fcitx5-remote -c" })

ime = "2" -- 在 normal 层手动开中文
at("tasks")
pump()
check("非 input 层之间切换：强制英文", { "fcitx5-remote -c" })

print("ok 10")
