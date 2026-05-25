# iPhone 镜像 OCR Compact 自动化

本项目提供一条已验证的、无需越狱的 iPhone 镜像界面读取与操作链路，当前以腾讯会议预定流程为验证场景。

## 原理

```text
Mac 上的“iPhone 镜像”窗口
  -> 截取当前窗口画面
  -> macOS Vision OCR
  -> compact JSON 节点（文字、边界、相对点击候选位置）
  -> 人或 agent 根据当前节点决定动作
  -> Mac 向镜像窗口发送点击或滚轮事件
  -> 再次截图和 OCR 复核
```

这不是 iPhone 内部 Accessibility / AXRuntime 节点读取，也不是设备注入方案。它不需要越狱、开发者模式、USB 调试或私有 MCP 桥接。

## 项目结构

| 路径 | 作用 |
| --- | --- |
| [`ocr-compact/compact-probe.sh`](./ocr-compact/compact-probe.sh) | 只读入口：截取镜像窗口并生成 compact JSON |
| [`ocr-compact/compact_vision.swift`](./ocr-compact/compact_vision.swift) | 使用 Vision OCR 从截图生成文本节点 |
| [`ocr-compact/iphone_mirror.swift`](./ocr-compact/iphone_mirror.swift) | 查找/截图镜像窗口，并在明确意图下发送点击和滚轮事件 |
| [`ocr-compact/SETUP.md`](./ocr-compact/SETUP.md) | Mac、iPhone、权限和运行约束 |
| [`完整流程.md`](./完整流程.md) | 腾讯会议业务流程与 OCR 驱动操作顺序 |
| [`agents.md`](./agents.md) | agent 操作约束与安全边界 |
| [`claude.md`](./claude.md) | Claude 类 agent 的精简执行说明 |

## 权限和设备要求

最小必要配置：

- Mac 运行 macOS Sequoia 15 或更高版本，硬件为 Apple silicon 或带 T2 芯片的 Intel Mac。
- iPhone 运行 iOS 18 或更高版本，已设置锁屏密码。
- Mac 与 iPhone 使用同一 Apple Account 并开启双重认证；两端 Wi-Fi、蓝牙已打开，且设备在附近。
- 使用镜像时 iPhone 保持锁定；Mac 未使用 AirPlay、Sidecar 或互联网共享。
- 实际运行脚本的 Mac 应用获得 `屏幕与系统音频录制` 权限。
- 若需要点击或滚动操作，实际运行脚本的 Mac 应用还需获得 `辅助功能` 权限。

完整清单见 [`ocr-compact/SETUP.md`](./ocr-compact/SETUP.md)。

## 只读探针

只读探针不会点击、滚动、输入或提交任何内容：

```bash
cd /Users/a1/Documents/tencent-meeting-schedule
./ocr-compact/compact-probe.sh /private/tmp/iphone-current current
jq -r '.elements[] | [.text, .tap.rx, .tap.ry] | @tsv' \
  /private/tmp/iphone-current/step-current.json
```

输出文件：

```text
/private/tmp/iphone-current/step-current.png
/private/tmp/iphone-current/step-current.json
```

生成的截图和 JSON 可能包含界面中的账号或会议内容，因此项目默认忽略这些运行产物，不应提交到 Git。

## 操作原则

操作命令只有在已经读取并核验当前 compact 节点之后才使用：

```bash
swift ocr-compact/iphone_mirror.swift relclick <rx> <ry>
swift ocr-compact/iphone_mirror.swift pickcol <column_rx> <selected_ry> <steps> <direction>
```

- `relclick` 的坐标是截图相对位置，范围为 `0..1000`。
- `pickcol` 的 `direction=1` 表示向更晚值滚动，`direction=-1` 表示向更早值滚动。
- 滚轮存在吸附和偏格现象，必须小批调整并在每批之后重新 OCR。
- OCR 节点中心是点击候选位置，不保证一定命中按钮热区；页面没有变化时应重新读取并定位。
- 创建会议、同步日历、分享邀请等真实外部动作，应在点击提交按钮前取得用户当下确认。

## 已验证结果

在腾讯会议预定表单中，本链路已完成以下验证：

- 从截图识别“开始时间”和“完成”按钮。
- 在时间滚轮中读取选中行并将其收敛到 `今天 | 20时 | 00分`。
- 点击当前可见的滚轮蓝色对勾后，复核表单开始时间写回为 `05月24日 20:00`。
- 依据当前画面定位表单右上角“完成”按钮，并触发提交响应。

## 官方参考

- [Apple: iPhone Mirroring requirements and usage](https://support.apple.com/en-us/120421)
- [Apple: Allow apps to use screen and audio recording on Mac](https://support.apple.com/en-mide/guide/mac-help/mchl592e5686/mac)
- [Apple: Allow accessibility apps to access your Mac](https://support.apple.com/en-ca/guide/mac-help/mh43185/mac)

## changelog
2026-05-25 使用新版codex attach 腾讯会议app,完成一个会议预定。
2026-05-24 截图 -> Vision OCR -> compact 节点 -> 操作 -> 复核的闭环 解决ios的腾讯会议时间选择器的ios滚动问题。
