# 刘海（liuhai-mac）

把 MacBook 的刘海变成 iPhone 灵动岛那样的一块区域。基于开源项目 [Boring Notch](https://github.com/TheBoredTeam/boring.notch)（GPL v3）改造，原有的音乐、日历、暂存器、电池、音量亮度提示等功能都保留，另外加了三个功能：

- **被刘海挡住的菜单栏图标**：菜单栏右边图标太多时，被挤到刘海后面的图标会出现在刘海展开后的「菜单栏」标签里，每个图标下面写着它是什么，点一下就打开它的菜单。
- **收起的刘海下面显示歌词**：放歌时，收起的刘海下面显示一行正在唱的歌词。
- **Claude Code 要你同意时，刘海弹出来问**：Claude Code 要运行命令或改文件、需要你同意时，刘海展开显示完整的命令，或者文件里删掉和新加的内容，点 ✓ 允许、点 ✗ 拒绝。

## 安装

```bash
curl -fsSL https://raw.githubusercontent.com/Solomenn/liuhai-mac/main/install.sh | bash
```

第一次打开后，在「系统设置 → 隐私与安全性 → 辅助功能」里打开 LiuHai（刘海在系统设置里显示的名字），菜单栏图标功能才能读到图标。

## 让 Claude Code 在刘海里问你

```bash
curl -fsSL https://raw.githubusercontent.com/Solomenn/liuhai-mac/main/scripts/install-claude-code-hook.sh | bash
```

这条命令往 `~/.claude/settings.json` 里加一个 PermissionRequest 钩子（刘海的「设置 → Claude Code」里也能一键复制这条命令）。刘海展开后，点 ✓ 或按 ⌃⌥↩ 允许，点 ✗ 或按 ⌃⌥⎋ 拒绝，快捷键可以在「设置 → 快捷键」里改，只在请求展开着时生效；点右上角的 ⌃ 可以先收起，刘海下面留着橙色的“等你回答”，鼠标移上去就重新展开。选择题和计划确认照常在终端里问。刘海没在运行、或者 60 秒内没回答，Claude Code 照常在终端里问你。想去掉：在命令最后加 `-s -- --remove`。

## 卸载

如果装过 Claude Code 的钩子，先去掉它：

```bash
curl -fsSL https://raw.githubusercontent.com/Solomenn/liuhai-mac/main/scripts/install-claude-code-hook.sh | bash -s -- --remove
```

再运行下面几行。它们依次是：退出刘海，关掉给过刘海的系统权限，删掉软件，删掉安装时生成的签名证书，删掉刘海的设置和暂存器（拖进暂存器的文件，原文件不受影响）：

```bash
pkill -9 -f /Applications/LiuHai.app/
tccutil reset All com.solomenn.liuhai
rm -rf /Applications/LiuHai.app
security delete-keychain ~/Library/Keychains/liuhai-signing.keychain-db
rm -rf ~/Library/Containers/com.solomenn.liuhai
```

最后一行如果提示 Operation not permitted，在访达里按 ⇧⌘G，输入 `~/Library/Containers`，把里面名叫 LiuHai（或 com.solomenn.liuhai）的文件夹拖到废纸篓。

## 许可证

GPL v3，和 Boring Notch 一样，见 LICENSE。原项目的第三方许可证见 THIRD_PARTY_LICENSES。
