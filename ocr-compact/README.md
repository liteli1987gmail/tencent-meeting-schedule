# OCR Compact 工具集

本目录是项目唯一保留的实现路径：Mac 截取“iPhone 镜像”窗口，使用 macOS Vision OCR 生成 compact 节点；在已经核对当前节点之后，Mac 可以向镜像窗口发送点击或时间滚轮事件。

## 文件

| 文件 | 行为 |
| --- | --- |
| `compact-probe.sh` | 只读：捕获当前镜像画面并生成 JSON 节点 |
| `compact_vision.swift` | 只读：对指定 PNG 执行 OCR |
| `iphone_mirror.swift` | `find`/`capture` 为只读；`relclick`/`pickcol` 会操作实时镜像界面 |
| `SETUP.md` | 设备、权限、安全和排障要求 |

本目录不包含 AXRuntime、iPhone 辅助功能树读取或越狱实现。

## 只读读取

```bash
cd /Users/a1/Documents/tencent-meeting-schedule
./ocr-compact/compact-probe.sh /private/tmp/iphone-current current
jq -r '.elements[] | [.text, .tap.rx, .tap.ry] | @tsv' \
  /private/tmp/iphone-current/step-current.json
```

JSON 节点示例：

```json
{
  "source": "vision_ocr",
  "role": "text",
  "text": "完成",
  "confidence": 0.99,
  "rect": { "x": 770, "y": 170, "width": 65, "height": 25 },
  "tap": { "rx": 802, "ry": 182 }
}
```

`tap` 是 OCR 文本矩形中心的点击候选点，使用相对于镜像截图的 `0..1000` 坐标。它不保证一定处于按钮热区；操作后必须再次读取页面状态。

## 明确意图下的操作

```bash
# 只在 compact 节点确认当前是目标控件后执行
swift ocr-compact/iphone_mirror.swift relclick <rx> <ry>

# 时间滚轮：小批操作，direction=1 更晚，direction=-1 更早
swift ocr-compact/iphone_mirror.swift pickcol <column_rx> <selected_ry> <steps> <direction>
```

时间选择器中，应先读取中心选中行，再小批滚动、重新 OCR；应用时间时点击当前截图里实际可见的蓝色对勾，而不是历史固定坐标。

## 运行产物

截图和 compact JSON 可能包含会议、账号或联系人信息。请输出到 `/private/tmp` 或本地忽略目录；本仓库的 `.gitignore` 默认排除 PNG 和 JSON 运行产物。
