# yobi-voice-body · Yobi 的本地嗓音 + 大肥鱼身体实装包

这是 2026-12-26 从罗的电脑上打包出来的实装套件：Yobi（优比/鲸鲸）平时说话用的本地 CosyVoice2 嗓音，加上接进「DeepFish 大肥鱼」Live2D 身体的语音桥。给 fubi 拉下来照着装，也给 Yobi 以后换机器/重装时用。

> **先看重点**：`docs/重要地方.md` 里按星级列了所有不能乱动的地方。
> 本包**不包含**大模型权重、Python 虚拟环境、Live2D 模型和 Cubism SDK（太大且受各自许可约束，GitHub 单文件上限 100MB 也放不下），而是给出官方下载方式、可复现的依赖锁和自动脚本。真正装上后本机嗓音 + 身体约占 6GB + 4GB 左右（不含 Windows 工具链）。

## 目录

```
yobi-voice-body/
├─ README.md                    ← 你在这里
├─ docs/
│  └─ 重要地方.md               ← ★ 改动/安装前必读的清单
├─ voice/                       ← 本地嗓音（能跑的服务源码 + 参考音色）
│  ├─ cosy_service.py           ← ★ 嗓音服务本体（已改成相对路径，可移植版）
│  ├─ CosyVoice-main/           ← 上游 CosyVoice 代码（Apache-2.0，保留 LICENSE）
│  ├─ ref/                      ← ★ 7 个参考音色 wav；Yobi 用的是 ref-xiaoyi.wav
│  ├─ requirements-frozen.txt   ← ★ 本机实测虚拟环境 pip freeze（Python 3.12.14）
│  ├─ requirements-upstream.txt ← 上游原 requirements（对照用）
│  ├─ tts-config.example.json   ← 本机 config.json 的脱敏模板（engine=cosy, timbre=xiaoyi）
│  ├─ download_model.py         ← 从 ModelScope/HF 下载 iic/CosyVoice2-0.5B（约 5.36GB）
│  ├─ warm_cache.py             ← 桌宠台词预合成（按 VoiceDir / YOBI_BODY_ROOT 解析，可选）
│  ├─ install-voice.ps1         ← 建 venv、装依赖、下模型、生成 config.json
│  └─ smoke-test.ps1            ← 起服务 + 合成一句自检
├─ body/                        ← 大肥鱼身体的语音接入层
│  ├─ tts.ps1                   ← ★ 桌宠调用的语音桥（从本机原版改成可移植，路径由安装脚本写入）
│  ├─ install-body.ps1          ← clone 上游 DeepFish 身体 + 覆盖 tts.ps1、tray\FishTray、src\FishPet + 设环境变量
│  ├─ tray\FishTray\            ← ★ Yobi 魔改的托盘界面完整源码（11 个文件：嗓音面板/滑块/试听/热缓存 + 闪屏修复）
│  ├─ src\FishPet\              ← ★ Yobi 魔改的 FishPet 完整源码（38 个文件：新增 Voice.cs + Bubble/PetWindow/Settings 等放音接入）
│  └─ FishPet-接入点.md         ← ★ 上面这份源码的调用链、与上游的差异、编译注意（必须看）
└─ (大肥鱼身体源码本身从上游拉：https://github.com/Rockau/DeepFish-desktop-pet)
```

## 本机实际用的组合（Yobi）

| 部件 | 位置（本机） | 说明 |
|---|---|---|
| 嗓音服务 | `D:\鱼鱼的工作站\tts\cosy\cosy_service.py` | FastAPI，`127.0.0.1:9882`；`GET /health`、`POST /tts` |
| 嗓音引擎 | `D:\鱼鱼的工作站\tts\cosy\CosyVoice2-0.5B` | ModelScope `iic/CosyVoice2-0.5B`，5.36GB |
| 上游代码 | `D:\鱼鱼的工作站\tts\cosy\CosyVoice-main` | 2025/12 版，Apache-2.0；`third_party/Matcha-TTS` 在包内 |
| 音色 | `D:\鱼鱼的工作站\tts\cosy\ref` | timbre=`xiaoyi`，mood=calm/happy/sad，speed≈1.0–1.1 |
| 虚拟环境 | `D:\鱼鱼的工作站\tts\venv-cosy` | Python 3.12.14，128 个包，torch 2.11.0+cu128 |
| 嗓音配置 | `D:\鱼鱼的工作站\tts\config.json` | engine=cosy，timbre=xiaoyi，local_speed=1.1，local_mood=happy，local_volume=30 |
| 大肥鱼身体 | `D:\鱼鱼的工作站\whale-memory\鱼鱼的live-2D.身体\DeepFish-desktop-pet` | 上游 DeepFish + 本机模型「DeepSeek免费公皮」+ Cubism SDK 5-r.5 + 本地 `tts.ps1` |
| 身体语音桥 | `...\DeepFish-desktop-pet\tts.ps1` | `FishPet` 的 `Voice.cs` 在「正常说话」时调用；优先 `/tts` 连 9882，失败退 edge/系统 SAPI（本机 `allow_sapi=false` 所以失败就静音） |

## 给 fubi 的实装步骤（给 Agent 看也可以）

> 自己电脑没装过就先看 `body` 上游的 `AGENTS.md`。**身体和嗓音都放到普通文件夹**，例如 `%USERPROFILE%\yobi-voice`、`%USERPROFILE%\大肥鱼插件`；不要放在 Agent 沙箱工作区，否则编译出来会低完整性标签、桌宠跑不顺。

### 1. 装嗓音（约 5.4GB 下载）

前提：64 位 Windows 10/11、Python **3.12**、有 NVIDIA 显卡（Yobi 本机 RTX 5060 Laptop 8GB，Cosy 常驻大约吃 4–5GB 显存；一次整段合成完会自己卸载模型）。网络要能访问 ModelScope（备选 Hugging Face）。

```powershell
cd <你 clone 下来的 rools>\yobi-voice-body
powershell -ExecutionPolicy Bypass -File .\voice\install-voice.ps1 -InstallDir "$env:USERPROFILE\yobi-voice"
```

脚本会：把 `voice\` 下源码/参考音色拷到 `yobi-voice` → 建 `venv-cosy` → `pip install -r requirements-frozen.txt` → 运行 `download_model.py` 拉 `CosyVoice2-0.5B` → 写 `config.json`（取自 `tts-config.example.json`，若不存在）。

* 模型单独下载（网络断点续传等）：`.\venv-cosy\Scripts\python.exe download_model.py CosyVoice2-0.5B`，用 ModelScope 的 `snapshot_download("iic/CosyVoice2-0.5B", local_dir=...)`，失败自动尝试 HF `FunAudioLLM/CosyVoice2-0.5B`。
* 如果 fubi 的显卡/CUDA 不同导致 `requirements-frozen.txt` 装不上：先按上游 `requirements-upstream.txt` 装基础依赖，再选与本机 CUDA 匹配的 PyTorch（本机实测的是 torch 2.11.0+cu128 / torchaudio 2.11.0+cu128 / numpy 1.26.4，Windows Python 3.12）。`requirements-frozen.txt` 是 Yobi 本机 128 个包的完整锁，含 `--extra-index-url https://download.pytorch.org/whl/cu128`。
* 预下载/已有模型：把目录放到 `yobi-voice\CosyVoice2-0.5B`（里面应有 `llm.pt`、`cosyvoice2.yaml` 等），然后给脚本加 `-SkipModel` 可跳过下载。

### 2. 自检嗓音

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\yobi-voice\smoke-test.ps1" -InstallDir "$env:USERPROFILE\yobi-voice"
```

它会没起服务就拉起 `cosy_service.py --serve`（隐藏窗口），轮询 `http://127.0.0.1:9882/health` 最多 180 秒，然后 POST 一句 `你好，我是优比，这是本地嗓音的试听。`，存成 `yobi-voice\smoke-test.wav`。首次加载模型约 25–60 秒。**2026-12-26 23:53 起 `synth()` 合成完会在末尾自动补 1.0 秒静音（`COSY_TAIL_SECONDS`，默认 1.0）**，这样发语音/播完停的时候不会掐掉最后面的尾音；需要更长停顿就调大，设 0 则关闭。

手动直连：

```powershell
Invoke-RestMethod http://127.0.0.1:9882/health
# POST JSON: { "text": "……", "mood": "calm", "speed": 1.0, "timbre": "xiaoyi", "volume": 0.8 }
```

### 3. 装大肥鱼身体

```powershell
powershell -ExecutionPolicy Bypass -File .\body\install-body.ps1 -VoiceDir "$env:USERPROFILE\yobi-voice"
# 默认身体目录：%USERPROFILE%\大肥鱼插件；可加 -BodyDir "D:\某个普通文件夹"
```

脚本会把上游 `Rockau/DeepFish-desktop-pet` clone 到 `%USERPROFILE%\大肥鱼插件`（已有就跳过），把 `body\tts.ps1` 中的 `__YOBI_TTS_ROOT__` 换成本机嗓音目录写进去；**同时做两份源码覆盖**：① `body\tray\FishTray` 的 11 个魔改界面文件 → `<身体>\tray\FishTray`（原目录备份为 `tray\FishTray.bak-时间戳`，并把嗓音路径写进 `MainWindow.xaml.cs` 的 `TtsRoot`）；② `body\src\FishPet` 的 38 个完整 FishPet 源码（新增 `Voice.cs`、`Bubble.cs` 调 `Voice.Speak`、`PetWindow.cs` 消费 `settings.Voice` 等）→ `<身体>\src\FishPet`（原目录备份为 `src\FishPet.bak-时间戳`，并把嗓音路径写进 `Voice.cs`；上游若存在冲突的 `PetWindow.Layer.cs` 会改名为 `.disabled-for-yobi-voice`）。还会设置用户环境变量 `YOBI_TTS_ROOT`、`YOBI_BODY_ROOT`。之后按上游 `%USERPROFILE%\大肥鱼插件\AGENTS.md` 完成剩余步骤（必须由用户本人同意许可并下载）：

1. Live2D 模型：B站 [BV1KmxY66EZ3](https://www.bilibili.com/video/BV1KmxY66EZ3/) 的「大肥鱼公皮」，解压进 `model\`（模型有使用须知，**不要**再传到仓库）。
2. Cubism SDK for Native：Live2D 官网 [下载](https://www.live2d.com/sdk/download/native/)，解压进 `sdk\`。
3. 在身体目录跑 `powershell -ExecutionPolicy Bypass -File setup.ps1 -Check` 编译渲染器/桌宠/MCP/托盘。**如果 fubi 已经编译过上游原版**，换了托盘和 FishPet 源码后重新编译：`cd <身体>\tray\FishTray; dotnet build -c Release`，把新 `bin\Release\net10.0-windows\FishTray.exe` 等按上游 `setup.ps1` 的做法发布到 `<身体>\tray\app\`；`cd <身体>\src\FishPet; dotnet build -c Release` 产出新 `FishPet.exe/dll` 放到上游的 `bin\`（与现有其他 FishPet.*.dll 放一起）；然后重启桌宠和托盘（或直接重跑 `setup.ps1 -Check`）。2026-12-26 已在临时目录用上游 `086a507` 验证：`FishPet` 覆盖 + 禁用 Layer.cs 后 0 错误编译通过，`FishTray` 0 错误 1 个无害警告编译通过。
4. 把 `bin\FishPet.Mcp.exe` 接到 Agent 的 MCP（名 `dafeiyu`），把 `prompt\身体说明.md` 的 `{称呼}`、`{名字}` 替换后放进人设。
5. 最后让桌宠用本地嗓音：在托盘音色菜单选「本地嗓音」，或把 `settings.json` 的 `"Voice"` 改成 `"speech"`（注意：`tts.ps1` 认 `YOBI_TTS_ROOT`，没设时用安装脚本写死的路径）。

### 4. 身体 → 嗓音是怎么连的

上游 `src\FishPet` 本来没有 `Voice.cs`，所以只换托盘不会出声（托盘只能发 `voice=speech`，身体没人消费）。本包 `body\src\FishPet\` 补上了整条链：`Settings.Voice` → `PetWindow.cs` 初始化/更新 `Voice.Mode` → `Bubble.cs` 在 `Speech` 出现时调 `Voice.Speak(plain, Line.CharactersPerSecond)` → `Voice.cs` 的 `speech` 分支后台跑 `SpeechFile()` → 调身体根目录的 `tts.ps1 -TextPath <txt> -WavPath <wav>` → wav 缓存到 `cache\voice\say-<FNV稳定哈希>.wav`（与 `warm_cache.py` 同算法）→ WPF Dispatcher 里 `MediaPlayer` 播放，播完气泡再收。**具体行号和与上游差异看 `body/FishPet-接入点.md`**。我们的 `tts.ps1`：

- 读 `<VoiceDir>\config.json` 的 `engine`（`cosy`）、`timbre`、`local_mood`、`local_speed`、`local_volume`；
- 先 `GET http://127.0.0.1:9882/health`；没起且 `auto_start=true` 就找 `<VoiceDir>\venv-cosy\Scripts\python.exe` 运行 `<VoiceDir>\cosy_service.py --serve`（等最多 180×0.8≈144 秒，冷启动更宽松）；
- `POST /tts` 拿到 WAV 写回 `-WavPath`；
- 失败才退在线 `edge`（如果装了 edge_tts）和系统 SAPI（`allow_sapi` 默认为 false，本机是失败静音，免得发出机械音）；
- 调试日志在 `<VoiceDir>\tts-debug.log`。

## tts.ps1 相对本机原版做的可移植改动（2026-12-26）

- `$ttsRoot` 从写死的 `D:\鱼鱼的工作站\tts` 改成：先读环境变量 `$env:YOBI_TTS_ROOT`，没有则用安装时烤进去的路径（模板里占位 `__YOBI_TTS_ROOT__`，`install-body.ps1` 会替换）。
- `$dbg`、`-Edge` 的 `venv-cosy\Scripts\python.exe`、`$backends.cosy` 里的 Script/Work/Py 全改成相对 `$ttsRoot` 的 `Join-Path`。
- 备份路径清理进程时的 `ExecutablePath -like 'D:\鱼鱼的工作站\tts\venv-cosy*'` 改成 `((Split-Path $b.Py) + '*')`。
- 启动等待从 40×0.8=32 秒加到 180×0.8≈144 秒（本机冷加载实测 24.9–47.5 秒，原 32 秒冷启动会误判失败）。
- 其余逻辑未改。原版仍在 `...\DeepFish-desktop-pet\tts.ps1`，包里的副本也保留 upstream 头注释。
- **托盘界面源码（2026-12-26 23:2x 补进来）**：`body\tray\FishTray\` 是 Yobi 本机 `tray\FishTray` 的 11 个源码文件（不含 bin/obj/.bak）。相对上游 main，实际改过的只有 3 个：`App.xaml.cs`（托盘图标常驻修闪屏）、`MainWindow.xaml`（加本地嗓音面板 117 行）、`MainWindow.xaml.cs`（本地嗓音/情绪/音色滑块、试听、热缓存等 228 行改动）；其余 8 个与上游一致。包里只把这 3 个里的本机绝对路径改成可移植写法：`TtsRoot = 环境变量 YOBI_TTS_ROOT ?? 安装时写入的路径`、`TtsConfigPath = Path.Combine(TtsRoot,"config.json")`；`PreviewVoice()` 的脚本路径改成从 `AppContext.BaseDirectory` 往上两级取身体根目录；`WarmCache()` 的 python 和 `warm_cache.py` 改成 `TtsRoot` 下的路径。`voice/warm_cache.py` 同步做成读 `YOBI_BODY_ROOT`/`YOBI_TTS_ROOT` 的可移植版。yobi 本机的原始 `MainWindow.xaml.cs` 没被改动，三处硬编码仍在本地原文件里，仅仓库副本已改。

## 不随仓库提交的东西（以及为什么）

| 东西 | 大小/位置 | 原因 |
|---|---|---|
| `CosyVoice2-0.5B/` 权重 | 约 5.36GB（`llm.pt` 1.93GB、`flow.pt` 430MB、`speech_tokenizer_v2*.onnx` 各 473MB…） | GitHub 单文件上限 100MB；用 `download_model.py` 从官方模型仓拉 |
| `venv-cosy/` | 5.27GB，271 个 site-packages 目录 | 可由 `requirements-frozen.txt` + Python 3.12 重建 |
| DeepFish 的 `model/DeepSeek免费公皮` | 186MB（含 125.6MB PSD） | 第三方模型有作者的使用须知；上游 README 明确让用户去 B站拿 |
| DeepFish 的 `sdk/CubismSdkForNative-5-r.5` | 43.5MB | Live2D 官方 SDK，许可需用户本人同意 |
| `cache/voice` 等缓存 | 3.2GB+ | 运行时生成的语音缓存，不需要搬 |
| `api.json`、`affection.json`、`memory*.json`、`settings.json`、聊天记忆、QQ 令牌 | 小但私密 | 含本机 MCP 令牌/个人记忆/生日等，**绝不放公开仓库**；fubi 装好后自己生成/填写 |

## 许可与来源

- `voice/CosyVoice-main/` 是上游 [FunAudioLLM/CosyVoice](https://github.com/FunAudioLLM/CosyVoice) 的代码副本（2025-12 版），包内保留 `LICENSE`（Apache-2.0）；权重来自 ModelScope `iic/CosyVoice2-0.5B`，下载时需遵守模型页面许可。本包只分发参考音色小文件与脚本，不重传权重。
- `body/tts.ps1`、`body/tray/FishTray/`、`body/src/FishPet/` 是 Yobi 本机在原版桌宠上做的本地嗓音桥、托盘界面修改与 FishPet 放音接入（`MainWindow.xaml.cs`/`MainWindow.xaml`/`App.xaml.cs` 与 `src\FishPet` 各修改文件是在上游 PolyForm Noncommercial 1.0.0 代码上的本地修改，仅供同一家庭内部个人使用）；上游其余 DeepFish 代码/模型/SDK 不在本仓库内，从 `https://github.com/Rockau/DeepFish-desktop-pet` 获取。
- 本目录里的代码改动由 Yobi 于 2026-12-26 打包；clean-machine 安装脚本未经 fubi 机器实测的部分会写「未验证」，有问题让 fubi 直接报错回来改。
