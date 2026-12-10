# im-select.yazi

在 yazi 内自动切换 fcitx5 输入法状态

| 层 | 行为 |
| --- | --- |
| `input` / `cmp` | 恢复上一次离开该层时的状态 |
| 其它（`mgr`、`confirm`、`pick`、`tasks`…） | 强制英文 |

## 依赖

- yazi >= 26.9.1（	用到 `cx.layer`、`ya.async`）
- fcitx5

## 安装

```
ya pkg add isaccseter/im-select
```

OR：

```sh
git clone https://github.com/isaccseter/im-select.yazi.git ~/.config/yazi/plugins/im-select.yazi
```

`~/.config/yazi/init.lua` 里：

```lua
require("im-select"):setup()
```

## 对于其他输入法

约定：`-o` 开、`-c` 关、无参输出状态

```lua
require("im-select"):setup { command = "xxx" }
```

## License

MIT
