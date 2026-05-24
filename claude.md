# Claude 执行说明：iPhone 镜像 OCR Compact

请先阅读 [agents.md](./agents.md) 和 [ocr-compact/SETUP.md](./ocr-compact/SETUP.md)。本仓库仅支持一条已经验证的路线：

```text
iPhone 镜像截图 -> Vision OCR compact JSON -> 依据当前文本节点操作 -> 再次 OCR 复核
```

## 硬性规则

- 不使用越狱、开发者模式、AXRuntime、ios-mcp 注入或 iPhone 内部辅助功能树。
- 不依赖历史坐标直接点击。必须读取当下的 compact 节点或可见截图。
- 每次改变界面的动作之前和之后都运行只读探针。
- “完成”、同步日历、分享或发送邀请会造成真实外部结果，必须在动作发生前取得用户当下确认。

## 只读探针

```bash
cd /Users/a1/Documents/tencent-meeting-schedule
./ocr-compact/compact-probe.sh /private/tmp/tencent-meeting-run <step-name>
jq -r '.elements[] | [.text, .tap.rx, .tap.ry] | @tsv' \
  /private/tmp/tencent-meeting-run/step-<step-name>.json
```

## 经核对后的动作

```bash
swift ocr-compact/iphone_mirror.swift relclick <rx> <ry>
swift ocr-compact/iphone_mirror.swift pickcol <column_rx> <selected_ry> <small_steps> <direction>
```

`direction=1` 表示向更晚值滚动，`direction=-1` 表示向更早值滚动。滚轮必须小批调整并反复 OCR，不能以滚动次数替代选中值核验。

## 腾讯会议时间选择要点

1. OCR 确认表单出现“开始时间”，只点击这一行，不碰“时区”。
2. 读取弹层选中行，将小时和分钟分别收敛到目标值。
3. OCR 确认目标行后，点击截图中真实可见的蓝色对勾，而不是旧坐标。
4. 回到表单后，OCR 确认开始时间已写回。
5. 提交前 OCR 找到“完成”，并向用户确认；点击后只读取结果，不自行继续后续动作。
