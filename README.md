# Autoshift

[English](README.en.md) · **简体中文**

Autoshift 是一个原生 macOS 菜单栏工具，可按应用自动切换输入法，也可以用全局快捷键直接切换。支持 macOS 14 或更新版本，兼容 Apple Silicon 和 Intel Mac。

[下载最新版 DMG](https://github.com/ecouus/Autoshift/releases/latest)

## 安装与使用

1. 下载并打开 `Autoshift-*-macOS-universal.dmg`，将 `Autoshift.app` 拖到「应用程序」。
2. 打开 Autoshift，在「自定义规则」中为常用应用选择输入法，或录制全局快捷键。
3. 关闭设置窗口后，Autoshift 会继续在菜单栏运行。想调整提示样式或登录时启动，可打开「通用设置」。
4. 在「通用设置 → 界面语言」可在简体中文和英文之间切换，选择会自动保存。

发布包使用临时签名，尚未经过 Apple 公证。如果 macOS 首次阻止打开，请先确认下载自上方的官方 Release，再按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」。[Apple 安全打开说明](https://support.apple.com/zh-cn/102445)

## 界面截图

<p align="center">
  <a href="docs/screenshots/rules-zh-Hans.png"><img src="docs/screenshots/rules-zh-Hans.png" alt="简体中文应用规则页" width="46%"></a>
  <a href="docs/screenshots/settings-zh-Hans.png"><img src="docs/screenshots/settings-zh-Hans.png" alt="简体中文通用设置页" width="46%"></a>
</p>

## 核心功能

- **按程序自动切换**：支持全局默认输入法、按应用绑定输入法、拖拽 `.app` 添加规则，以及菜单栏一键为当前前台应用绑定输入法。
- **按快捷键直达输入法**：基于 Carbon `RegisterEventHotKey`，无需辅助功能权限即可为每个输入法绑定全局快捷键一键直达。
- **输入法状态提示**：可选「右上角浮窗」（默认）、「刘海旁提示」或「菜单栏提示」，约 1.5 秒后消失。刘海旁提示在无刘海屏幕上居中显示，菜单栏图标隐藏时使用右上角浮窗。可在通用设置中开关和预览。
- **系统集成**：开机自启动、开窗显示 Dock / 关窗隐藏回菜单栏、冲突检测（系统「自动切换到文稿的输入法」）、本地 JSON 规则导入导出。

## 从源码构建

无需安装完整 Xcode，只要有 macOS Command Line Tools（Swift 5.10+）即可构建：

```bash
# 编译、安装到 /Applications/Autoshift.app 并启动（不会留下多余副本）
./scripts/build_app.sh --install --open

# 构建支持 Apple Silicon 和 Intel 的 DMG 与 SHA-256 校验文件
./scripts/build_app.sh --universal --dmg
```

DMG 和校验文件位于 `dist/`。将两者下载到同一个目录后，可运行 `shasum -a 256 -c Autoshift-*-macOS-universal.dmg.sha256` 校验下载。

## 权限说明

- 按程序切换、全局快捷键和所有输入法提示均无需辅助功能权限。
- **建议**：在「系统设置 > 键盘 > 输入法 > 编辑」中关闭「自动切换到文稿的输入法」，避免系统覆盖自动切换结果。

## 许可证

[MIT](LICENSE)
