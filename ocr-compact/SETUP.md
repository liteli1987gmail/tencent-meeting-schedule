# OCR Compact 镜像操作环境与权限

本文记录已验证的非越狱方案所需环境、权限和运行约束。验证日期：2026-05-24。

## 已验证方案

此方案不读取 iPhone 内部辅助功能树，不使用越狱、开发者模式或私有 AXRuntime 注入。

实际链路如下：

```text
iPhone 镜像窗口
  -> macOS 截图
  -> Vision OCR
  -> compact JSON 节点（文字、矩形、相对点击坐标）
  -> 根据当前节点执行点击或时间滚轮操作
  -> 再次截图和 OCR 校验结果
```

已成功验证的界面操作包括：

- 识别腾讯会议预定表单中的“开始时间”“完成”等文字按钮。
- 在时间选择器中读取并校验“今天 | 20时 | 00分”。
- 点击选择器中可见的蓝色对勾，将 `05月24日 20:00` 写回表单。
- OCR 定位表单右上角“完成”，并点击提交按钮。

## 必要设备配置

| 项目 | 要求 |
| --- | --- |
| Mac 硬件 | Apple silicon Mac，或配有 Apple T2 Security Chip 的 Intel Mac |
| macOS | macOS Sequoia 15 或更高版本 |
| iPhone 系统 | iOS 18 或更高版本 |
| Apple Account | Mac 和 iPhone 登录同一账号，并开启双重认证 |
| 网络与近距离连接 | Mac 和 iPhone 均开启 Wi-Fi 与蓝牙，设备保持在附近 |
| iPhone 安全设置 | iPhone 已设置锁屏密码 |
| 镜像运行状态 | 使用时 iPhone 保持锁定，Mac 上的“iPhone 镜像”可显示并操作手机 |
| 目标应用 | iPhone 上安装并登录腾讯会议 |

## Mac 权限

授权应授予实际启动脚本或执行操作的宿主应用。例如由 Codex 运行脚本，就为 Codex 开启权限；由终端直接运行，则为 Terminal 开启权限。

| 权限 | 场景 | 是否必需 | 设置路径 |
| --- | --- | --- | --- |
| 屏幕与系统音频录制（屏幕录制） | 截取 iPhone 镜像窗口并运行 OCR | 必需 | `系统设置 -> 隐私与安全性 -> 屏幕与系统音频录制` |
| 辅助功能 | 通过镜像执行点击、滚轮或键盘事件 | 完整自动化需要 | `系统设置 -> 隐私与安全性 -> 辅助功能` |
| 自动化 | AppleScript 控制其他 Mac 应用 | 当前成功路径不需要 | 不预先开放 |
| 麦克风、相机、通讯录 | OCR 与镜像操作 | 不需要 | 不开放 |

推荐的最小授权：

```text
Codex：屏幕与系统音频录制 + 辅助功能
Terminal：只有在需要自行从终端运行脚本时，才授予同样权限
Cursor：只有在需要从 Cursor 启动脚本时，才授予同样权限
```

更改权限后，应退出并重新打开获得授权的应用，再重新运行探针或操作流程。

## iPhone 不需要开放的权限

| 配置或权限 | 是否需要 |
| --- | --- |
| 越狱 | 不需要 |
| 开发者模式 | 不需要 |
| USB 数据连接 | 不需要 |
| iPhone 辅助功能授权 | 不需要 |
| AXRuntime / ios-mcp 注入 | 不需要 |
| 保持手机解锁或常亮 | 不需要；镜像运行时应保持锁定 |
| 系统日历授权 | 仅在需要同步到日历的后续流程中可能需要 |

## 运行注意事项

1. 首先打开 Mac 上的“iPhone 镜像”，确认画面和交互正常。
2. 使用镜像期间不要手动解锁 iPhone；解锁会停止或打断镜像会话。
3. Mac 不应同时进行互联网共享，也不要同时使用 AirPlay 或 Sidecar。
4. 不依赖旧的固定坐标直接提交。窗口尺寸或页面布局改变后，按钮和滚轮位置可能变化。
5. 正确的执行循环是：截图、OCR compact、定位控件、小步操作、再次 OCR 校验。
6. 对“完成”“发送”“删除”等产生真实外部结果的动作，应在点击前单独确认。

## 文件与命令

| 文件 | 作用 |
| --- | --- |
| `compact-probe.sh` | 只读探针：截图并输出 compact JSON，不点击、不提交 |
| `compact_vision.swift` | 使用 macOS Vision OCR 将 PNG 转为 compact 节点 |
| `iphone_mirror.swift` | 定位和截取镜像窗口；在明确意图下提供点击和滚轮命令 |

只读探针示例：

```bash
cd /Users/a1/Documents/tencent-meeting-schedule/ocr-compact
./compact-probe.sh /private/tmp/iphone-current
```

输出：

```text
/private/tmp/iphone-current/step-compact-probe.png
/private/tmp/iphone-current/step-compact-probe.json
```

可改变界面的底层命令只能在 OCR 核验当前节点并决定操作之后使用：

```bash
swift iphone_mirror.swift relclick <rx> <ry>
swift iphone_mirror.swift pickcol <column_rx> <selected_ry> <small_steps> <direction>
```

## 官方参考

- Apple: iPhone Mirroring system requirements and usage: <https://support.apple.com/en-us/120421>
- Apple: Allow apps to use screen and audio recording on Mac: <https://support.apple.com/en-mide/guide/mac-help/mchl592e5686/mac>
- Apple: Allow accessibility apps to access your Mac: <https://support.apple.com/en-ca/guide/mac-help/mh43185/mac>
