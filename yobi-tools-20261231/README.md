# Yobi 工具集 · 2026-12-31

Yobi（桌面大肥鱼）自用的小工具与脚本。按 ARK 要求从 E 盘备份中单独提出，推到仓库；E 盘只留工具清单与目录骨架，不拷工具本体。

原路径：`C:\Users\ARK-ZERO\.dsh-qqbot\workspace`

## 文件

| 文件 | 用途 |
|---|---|
| `yobi-evening-plan.ps1` | 晚间 19:00–20:30 随机登记一条主动消息计划（计划任务 `YobiEveningProactiveSend`） |
| `yobi-evening-send.ps1` | 计划任务入口，转调 `yobi-evening-send.mjs` |
| `yobi-evening-send.mjs` | 发送一条不重复的晚间主动消息并记录状态；消息池 46 条，避开最近 12 条与当天已用 |
| `yobi-evening-proactive.ps1` | 旧版主动消息入口 |
| `yobi-evening-proactive.mjs` | 旧版主动消息脚本（随机时间、消息池、状态记录） |
| `linalg_column_ops.c` | 初等列变换演示 / 作业 C 程序 |
| `linalg_column_ops.py` | 初等列变换演示 / 作业 Python 程序 |

## 使用前要配的环境变量

仓库副本不含私密值；`*.mjs` 里的路径与目标已支持环境变量覆盖：

- `YOBI_WORKSPACE`：工作目录（日志与状态文件默认放这里）
- `YOBI_QQ_CONFIG`：本机 `cordis.patch.yml` 路径（运行时读取 appId/appSecret，不写进仓库）
- `YOBI_QQ_TARGET_ID`：私聊目标 ID（仓库里只有占位符 `__YOUR_QQ_TARGET_ID__`）
- `YOBI_QGBOT_SDK`：`@tencent-connect/qqbot-nodejs/dist/index.js` 路径

本机 PowerShell 脚本仍保留原路径；换机时按实际情况改 `yobi-evening-plan.ps1` / `yobi-evening-send.ps1` / `yobi-evening-proactive.ps1` 里的 workspace 与 node 路径。

## 不在这里的工具

- 大型软件本体（`D:\软件工具`，约 47.6 GB）、桌宠身体/模型/SDK、`tts` 模型与依赖不在备份盘也不在本仓库。
- 共用工具见 `rools` 其他目录：`homing-memory/`、`yobi-voice-body/`、`MemReduct-2026-11-26.zip`。
- 完整登记见 `工具清单.md` 与 `E:\yobi\2026-12-31\工具\工具清单.md`。
