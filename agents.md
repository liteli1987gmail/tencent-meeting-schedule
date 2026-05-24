# 腾讯会议 iPhone 镜像自动化 Agent 规则

本项目只采用已经在 2026-05-24 验证的非越狱 OCR compact 路径。完整环境要求见 [ocr-compact/SETUP.md](./ocr-compact/SETUP.md)，业务流程见 [完整流程.md](./完整流程.md)。

## 唯一实现路径

```text
iPhone 镜像窗口
  -> ocr-compact/compact-probe.sh 截图
  -> compact_vision.swift 生成文字节点、边界和相对 tap 坐标
  -> agent 读取当前节点并决定最小必要动作
  -> iphone_mirror.swift 发送 relclick 或 pickcol
  -> 再次 probe 复核结果
```

禁止采用或重新引入：

- 越狱、开发者模式、USB 调试、AXRuntime 或 ios-mcp 注入。
- 依赖 iPhone App 内部 Accessibility 节点的读取逻辑。
- 未经当前 OCR 核验的固定坐标整段执行脚本。
- 自动点击创建会议、同步日历、分享或发送邀请的流程。

## 工具

| 路径 | 用途 | 是否改变界面 |
| --- | --- | --- |
| `ocr-compact/compact-probe.sh` | 捕获镜像并输出 compact JSON | 否 |
| `ocr-compact/compact_vision.swift` | 单独对截图进行 Vision OCR | 否 |
| `ocr-compact/iphone_mirror.swift find` | 检测镜像窗口 | 否 |
| `ocr-compact/iphone_mirror.swift capture` | 截取镜像窗口 | 否 |
| `ocr-compact/iphone_mirror.swift relclick` | 点击当前 OCR 确认的目标控件 | 是 |
| `ocr-compact/iphone_mirror.swift pickcol` | 调整当前 OCR 确认的滚轮列 | 是 |

## 每一步必做闭环

1. 在操作前运行只读探针并读取 JSON：

   ```bash
   ./ocr-compact/compact-probe.sh /private/tmp/tencent-meeting-run <step-name>
   jq -r '.elements[] | [.text, .tap.rx, .tap.ry] | @tsv' \
     /private/tmp/tencent-meeting-run/step-<step-name>.json
   ```

2. 只有当 compact 节点中的文字证明当前页面与目标控件正确，才执行一次动作：

   ```bash
   swift ocr-compact/iphone_mirror.swift relclick <rx> <ry>
   swift ocr-compact/iphone_mirror.swift pickcol <column_rx> <selected_ry> <small_steps> <direction>
   ```

3. 动作后立即再次运行只读探针，依据新 JSON 判断是否成功。页面未变化、读数未生效或出现未知页面时停止继续操作。

## 腾讯会议已验证路径

1. OCR 确认首页并找到“预定会议”，点击当前候选位置。
2. OCR 确认会议类型页并找到“常规会议”，点击后复核出现“开始时间”的预定表单。
3. 只点击“开始时间”，不要点击相邻的“时区”。
4. 滚轮弹出后，OCR 读取中间高亮选中行以及列的当前中心位置。
5. 对小时列执行小批 `pickcol`，每批后 OCR 复核；若滚轮吸附越过目标，按当前读数反向校正。
6. 对分钟列独立执行相同闭环。成功验证中，小时设为 `20时` 后分钟仍显示 `30分`，必须继续调至 `00分`。
7. 只有当 OCR 读到目标选中行，例如 `今天 | 20时 | 00分`，才点击当前可见的滚轮蓝色对勾。
8. 返回表单后，OCR 必须读到写回后的目标开始时间，例如 `05月24日 20:00`。
9. OCR 定位表单右上角“完成”。该按钮会创建真实会议，必须在行动时向用户确认后才可点击。
10. 提交后只读复核结果；新建日程、分享邀请等后续动作必须等待新的明确指示。

## 已验证经验与陷阱

- Mac Accessibility 树只读到了“iPhone 镜像”外层窗口，不能作为手机 App 内部文本来源；有效来源是截图加 Vision OCR。
- OCR `tap` 坐标是文本中心的候选位置，不一定命中控件热区。点击后若界面未改变，需重新定位可见按钮，不能宣称成功。
- 滚轮每次脉冲并不稳定等于一格，必须小批滚动并复读。
- 成功测试曾读出小时列中心约 `(571,707)`、分钟列约 `(724,707)`；它们只能作为历史观察，不得硬编码为永久位置。
- 旧实验中固定蓝色对勾坐标没有命中当前布局，导致滚轮已显示 `20:00` 但表单仍保持旧时间；应用后必须复核表单字段。

## 权限与数据安全

- 运行探针的 Mac 应用需要 `屏幕与系统音频录制` 权限。
- 执行点击或滚轮的 Mac 应用还需要 `辅助功能` 权限。
- 截图和 JSON 可能包含会议信息、账号文字或联系人信息，只输出到临时目录或被 Git 忽略的本地目录。
- 不将运行截图、compact JSON 或含个人会议内容的测试产物提交到仓库。
