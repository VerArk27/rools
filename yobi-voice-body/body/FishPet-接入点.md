# FishPet 放音接入说明（fubi 要的那一份）

上游 `Rockau/DeepFish-desktop-pet` 的 `src\FishPet` 里**没有** `Voice.cs`，桌宠说话只出气泡、不出声。Yobi 本机魔改版在 `src\FishPet` 里加/改了放音链路——这份源码在 **`yobi-voice-body/body/src/FishPet/`**（38 个源文件，448.5KB，不含 bin/obj/.bak）。`body/install-body.ps1` 会自动覆盖进 `<身体>\src\FishPet`（先把原目录备份成 `src\FishPet.bak-时间戳`）。

## 关键调用链（★ 重要）

1. **`Settings.cs`**：加了 `Voice`（`blip` 哔哔啵啵 / `speech` 正常说话 / `off` 不出声）、`VoiceSpeed`、`VoicePitch`、`VoiceColor`、`VoiceVolume`；`Normalize()` 把 `"speech"||"tts"` 归一成 `speech`。
2. **`PetWindow.cs`**：初始化时 `Voice.Mode = settings.Voice; Voice.Pitch = ...; Voice.Color = ...; Voice.Volume = ...;`（约 125–128 行）；`update_settings` 收到 `voice` 时更新设置、重设 `Voice.*`，`off` 时 `Voice.Stop()`（约 1542–1575 行）。所以托盘把 `voice` 设成 `speech` 后，身体这边才有消费点。
3. **`Bubble.cs`**：`Speech` 显示一句时 `if (!bubble.Quiet) Voice.Speak(said.Plain, Line.CharactersPerSecond);`（约 155 行）；`Voice.IsPlaying` 时等它播完再按 `bubble_seconds` 收气泡（约 175–194 行）。`Stop()` 时 `Voice.Stop()`。
4. **`Voice.cs`（新增，核心）**：`internal static class Voice`
   - `Mode == "speech"` → `Task.Run` 里调 `SpeechFile(plain)`，完成后在 `Application.Current.Dispatcher` 上调 `PlayFile(made)`，不卡 UI。
   - `SpeechFile()`：读 `Places.Root\tts.ps1`（身体根目录的语音桥），把文本写成 UTF-8 no BOM 的 `*.txt`，起 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tts.ps1 -TextPath <txt> -WavPath <wav>`，最多等 45 秒；成功且 wav >1000 字节就缓存复用。wav 缓存目录 `Places.Cache\voice\say-{FNV1a32(plain+签名)}.wav`，与 `voice\warm_cache.py` 的命名一致。
   - `TuningSignature()` 原版写死 `D:\鱼鱼的工作站\tts\config.json`；**仓库副本已改成 `Environment.GetEnvironmentVariable("YOBI_TTS_ROOT") ?? @"__YOBI_TTS_ROOT__"`**（`install-body.ps1` 把 `__YOBI_TTS_ROOT__` 换成本机嗓音目录），调音（config）变了缓存键跟着变。
   - `PlayFile()`：单例 `MediaPlayer`，换段先静音/Stop 再 Open/Play；`MediaOpened` 后 120ms 把音量推到 `Voice.Volume`；`MediaEnded` 清 `IsPlaying`。
   - `blip` 分支是原版哔哔啵啵的合成（`SynthLine`/`WriteWav`）；`off`/broken 直接 return。
5. **`Body.cs`**：把出字速度从常量改成 `Line.CharactersPerSecond` 静态属性（默认 2.9），托盘调速度时气泡和声音用同一个速率；`Line` 构造改为可空 `double? charactersPerSecond`。
6. **`PetWindow.Bond.cs` / `PetWindow.Touch.cs` / `Tools.cs`**：有本机版本与上游当前 main 的少量旧差异（焦点期事件白名单、`RaiseAboveAll`、update_settings 帮助串），不是放音核心；为了让这 38 个文件与 Yobi 本机源码一致一起打包。

## 与上游当前 main 的兼容性（★ 必看）

- 2026-12-26 用上游 `086a507`（2026-12-03）测试：把本地 38 个文件覆盖进 `src\FishPet` 后，**上游新增的 `PetWindow.Layer.cs` 会和 Yobi 版 `PetWindow.cs` 里已有的 `ShellProcesses` / `Above` / `HwndTopmost` 重复定义，编译报 3 个错（CS0102/CS0111）**。`install-body.ps1` 会自动把上游这个文件改名为 `PetWindow.Layer.cs.disabled-for-yobi-voice`（原文件已在备份里）。改名后 `dotnet build src\FishPet\FishPet.csproj -c Release` 实测 **0 警告 0 错误**，产出 `FishPet.exe`。
- 也就是说：fubi 不需要自己补调用；拉最新 rools → 在身体目录重跑 `body\install-body.ps1` → `dotnet build` FishPet（或重跑 `setup.ps1 -Check`）→ 把新 `FishPet.exe/dll` 替换到 `bin\` 重启桌宠即可。若她不想丢上游 Layer 修复，可以自己对 `PetWindow.Layer.cs` 的三个成员做条件移除，那是另一条合并路线（本包不替她选）。
- 仓库里的 `Voice.cs` 只改了 `TuningSignature()` 的 config 路径（可移植），其他文件 38 个里除了换行编码外是从 Yobi 本机原样复制（本机原文件未动）。
