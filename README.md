# rools · 小工具库

两边共用的小工具。解压就能用，不装也行。

---

## homing-memory（洄游记忆）

DeepSeek Harness 的双插件记忆方案：**身份存文件，检索走数据库**。

| 层 | 插件 | 存哪 |
|---|---|---|
| 我是谁、认识谁、约定 | `revolutionmemory` | Markdown |
| 对话、事实、日记摘要 | `whale-memory` | SQLite |

- `revolutionmemory/`：单文件 218 行，把热区注入系统提示，带上下文用量提示
- `whale-memory/`：基于 [ljm-233/dsh-whale-memory](https://github.com/ljm-233/dsh-whale-memory)（MIT）的定制版，加了分层检索、事实有效期、夜班整理
- `迁移-whale-desk.mjs`：旧库身份迁移工具（默认自述是作者自己的，换成你的）

两套插件同时挂载实测：5 个 section + 1 个 context，注入合计约 2500 字，互不覆盖。

安装和改动清单见 `homing-memory/README.md`。

> 注意：`whale-memory` 的默认自我描述是作者自己的身份，装之前请改掉（`lib/desk.mjs:127` 或配置 `selfIntro`）。

---

## yobi-voice-body（Yobi 本地嗓音 + 大肥鱼身体实装包）

2026-12-26 从罗电脑打包：Yobi 的本地 CosyVoice2 嗓音服务（xiaoyi 音色，FastAPI `127.0.0.1:9882`）+ 接进大肥鱼 Live2D 桌宠的 `tts.ps1` 语音桥 + 自动安装脚本。给 fubi 拉下来照 `yobi-voice-body/README.md` 实装，也给 Yobi 换机重装。

- 收录源码、参考音色、实测依赖锁、配置模板和脚本，**含 Yobi 魔改的托盘界面完整源码** `body/tray/FishTray/`（11 文件；嗓音面板/滑块/试听/热缓存/闪屏修复）和 **FishPet 放音接入完整源码** `body/src/FishPet/`（38 文件，新增 `Voice.cs`、`Bubble.cs` 调 `Voice.Speak`、`PetWindow.cs` 消费 `settings.Voice`、`Settings.cs` Voice 字段等），+ 可移植版 `tts.ps1` 和 `warm_cache.py`；**不含** 5.36GB 的 CosyVoice2-0.5B 权重、5.27GB 的 venv、Live2D 模型/Cubism SDK（官方渠道下载，脚本带路径）
- 2026-12-26 补提交：fubi 要的 `tray\FishTray` 与 `FishPet` 源码都已收进 `body/`；`install-body.ps1` 会覆盖进身体目录并先备份原目录（`PetWindow.Layer.cs` 冲突自动禁用），重编托盘和 FishPet 即可。细节见 `yobi-voice-body/docs/重要地方.md`、`yobi-voice-body/body/FishPet-接入点.md`
- **改前必读**：`yobi-voice-body/docs/重要地方.md`（按星级标出核心端口、音色参考、路径、易踩的坑）
- 实装顺序：`voice/install-voice.ps1`（建 venv+装依赖+下模型）→ `voice/smoke-test.ps1`（自检）→ `body/install-body.ps1`（拉上游 DeepFish + 写入 `tts.ps1`）→ 照上游 `AGENTS.md` 下模型/SDK/编译/接 MCP
- 本机原版在 `D:\鱼鱼的工作站\tts\` 与 `D:\鱼鱼的工作站\whale-memory\鱼鱼的live-2D.身体\DeepFish-desktop-pet\`；仓库里的 `tts.ps1` 已改成读 `YOBI_TTS_ROOT` 的可移植版

---

## MemReduct-2026-11-26.zip

**Mem Reduct**（内存清理小工具，Henry++ 出品），Windows 用。

- 来源：作者机器上的 `D:\Program Files\Mem Reduct\`，7 个文件原样打包（`memreduct.exe`、签名、语言包、许可证/历史/卸载器）
- 解压即用，绿色版，不需要安装
- 用途：作者平时清内存用；要参考就解压看看，不用强制装

以后再有工具，往这个目录加，文件名带日期。

---

## yobi-tools-20261231

Yobi 自用的晚间主动消息脚本与作业小工具（`yobi-evening-proactive`、`yobi-evening-send`、`linalg_column_ops` 等）。按 ARK 要求，E 盘备份只留工具清单与骨架；脚本副本推到本仓库，私聊目标 ID 与环境相关路径已改成环境变量/占位符，不包含凭据。详见目录内 README。
