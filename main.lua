--- im-select.yazi —— 输入法跟着 yazi 的层级走。
---
--- input / cmp 层：恢复上一次离开时的状态（第一次进入不改变）。
--- 其它层（mgr、confirm、pick、tasks…）：强制英文。
---
--- 依赖 fcitx5-remote，以及 yazi >= 26.9.1（cx.layer / ya.async）。

local M = {}

-- cmp 是输入框弹出的补全菜单，层级比 input 高，必须视作 input 的一部分。
local INPUT = { input = true, cmp = true }

local function switch(st, chinese)
	Command(st.command)
		:arg(chinese and "-o" or "-c")
		:stdin(Command.NULL)
		:stdout(Command.NULL)
		:stderr(Command.NULL)
		:spawn()
end

local function snapshot(st)
	local out = Command(st.command):output()
	return out and out.stdout:match("%d") or nil
end

-- 命令串行执行：离开 input 时「先读状态、再关输入法」不能被下一次恢复插队。
local function push(st, job)
	st.tail = st.tail + 1
	st.jobs[st.tail] = job
	if st.busy then
		return
	end

	st.busy = true
	ya.async(function()
		local ok, err = pcall(function()
			while st.head <= st.tail do
				local job = st.jobs[st.head]
				st.jobs[st.head] = nil
				st.head = st.head + 1
				job()
			end
		end)
		if not ok then
			ya.err("im-select.yazi: " .. tostring(err))
		end
		st.head, st.tail, st.busy = 1, 0, false
	end)
end

local function enter(st)
	push(st, function()
		if st.memo ~= nil then
			switch(st, st.memo)
		end
	end)
end

local function leave(st)
	push(st, function()
		local state = snapshot(st)
		if state then
			st.memo = state == "2"
		end
		switch(st, false)
	end)
end

function M.setup(st, opts)
	st.command = (opts or {}).command or "fcitx5-remote"
	st.memo, st.layer = nil, nil
	st.jobs, st.head, st.tail, st.busy = {}, 1, 0, false

	Status:children_add(function()
		local now = tostring(cx.layer)
		if now == st.layer then
			return ""
		end

		local prev = st.layer
		st.layer = now

		local was, is = INPUT[prev], INPUT[now]
		if is and not was then
			enter(st)
		elseif was and not is then
			leave(st)
		elseif not is then
			push(st, function()
				switch(st, false)
			end)
		end

		return ""
	end, 1)
end

return M
