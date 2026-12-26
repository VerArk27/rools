"""Yobi 的本地嗓音：CosyVoice2-0.5B 常驻/一次性合成服务。

来源：2026-12-26 从 Yobi 本机 `D:/鱼鱼的工作站/tts/cosy/cosy_service.py` 脱敏、改成相对路径。
相对原版只改了路径：全部按本文件所在目录解析，也可用环境变量覆盖：
  COSY_REPO       默认 <本目录>/CosyVoice-main
  COSY_MODEL_DIR  默认 <本目录>/CosyVoice2-0.5B
  COSY_REF_DIR    默认 <本目录>/ref
  COSY_PORT       --serve 监听端口，默认 9882（只绑 127.0.0.1）

用法：
  常驻：venv-cosy\\Scripts\\python.exe cosy_service.py --serve
        GET  /health -> {"ok": true, "loaded": false|true}
        POST /tts    JSON {"text","mood","speed","pitch","timbre","volume",...} -> audio/wav
  一次：venv-cosy\\Scripts\\python.exe cosy_service.py "要说的话" "out.wav"

mood: calm / happy / sad（对应三份官方参考音色 + 三条语气指令）
timbre: xiaoyi=Yobi 实际使用的晓伊音色；另有 xiaoxiao / xiaoyu / xiaobei / yunxi
"""
import io
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.environ.get("COSY_REPO", os.path.join(HERE, "CosyVoice-main"))
MODEL = os.environ.get("COSY_MODEL_DIR", os.path.join(HERE, "CosyVoice2-0.5B"))
REF_DIR = os.environ.get("COSY_REF_DIR", os.path.join(HERE, "ref"))
PORT = int(os.environ.get("COSY_PORT", "9882"))
sys.path.insert(0, REPO)
sys.path.insert(0, os.path.join(REPO, "third_party", "Matcha-TTS"))

import numpy as np  # noqa: E402

# 老代码还在用 numpy 1.x 的旧别名，numpy 1.26 已经删了，这里补回来
for _k, _v in {"long": int, "ulong": np.uint64, "unicode": str, "str": str, "bool": bool,
               "int": int, "float": float, "complex": complex, "object": object}.items():
    if not hasattr(np, _k):
        setattr(np, _k, _v)

import soundfile as sf  # noqa: E402
import torch  # noqa: E402
import torchaudio  # noqa: E402


def _ta_load(path, **kwargs):
    data, sr = sf.read(path, always_2d=True)
    return torch.from_numpy(np.ascontiguousarray(data.T)).float(), sr


torchaudio.load = _ta_load

from cosyvoice.cli.cosyvoice import AutoModel  # noqa: E402

# 2026-11-19 版；原样保留，改音色只要选 timbre，不必改这里
TIMBRES = {
    "xiaoxiao": ("calm.wav", "晓晓 · 温柔自然，适合日常听读"),
    "xiaoyi": ("ref-xiaoyi.wav", "晓伊 · 稳一些，成熟些（Yobi 本机配的是这个）"),
    "xiaoyu": ("ref-xiaoyu.wav", "晓雨 · 台湾腔，轻软年轻"),
    "xiaobei": ("ref-xiaobei.wav", "晓北 · 东北腔，带点爽利"),
    "yunxi": ("ref-yunxi.wav", "云希 · 男声，低而温和"),
}

PROMPTS = {
    "calm": ("calm.wav", "我在这儿，慢慢说，别急。今天的事，一件一件来。",
             "用年轻、轻软一点的语气说这句话，像跟亲近的人说话<|endofprompt|>"),
    "happy": ("happy.wav", "真的吗！那太好了，我一直在等你说这句话！",
              "用开心兴奋的语气说这句话，语速快一点<|endofprompt|>"),
    "sad": ("sad.wav", "我不知道该说什么了……心里有点难受。",
            "用低落难过的语气说这句话，慢一点<|endofprompt|>"),
}

_model = None


def model():
    global _model
    if _model is None:
        t0 = time.time()
        print(f"loading model from {MODEL}", flush=True)
        _model = AutoModel(model_dir=MODEL)
        print(f"model loaded in {time.time() - t0:.1f}s", flush=True)
    return _model


def synth(text, mood="calm", speed=1.0, pitch=0.0, timbre="xiaoyi", volume=0.8,
          temperature=1.0, top_k=5, top_p=1.0):
    """合成一段文字，返回 (float32 mono audio, sample_rate)。"""
    ref_name, _, instr = PROMPTS.get(mood, PROMPTS["calm"])
    if timbre in TIMBRES:
        ref_name = TIMBRES[timbre][0]
    m = model()
    chunks = []
    # CosyVoice2 的 inference_instruct2 不接受采样参数；高级区那几个先收着。
    for piece in m.inference_instruct2(text, instr, os.path.join(REF_DIR, ref_name), stream=False, speed=speed):
        chunks.append(piece["tts_speech"])
    audio = torch.cat(chunks, dim=1).squeeze(0).cpu().numpy().astype(np.float32)
    if abs(pitch) > 0.05:
        import librosa
        audio = librosa.effects.pitch_shift(audio, sr=m.sample_rate, n_steps=float(pitch))
    gain = max(0.0, min(1.0, float(volume)))
    if gain < 0.999:
        audio = audio * gain
    # 罗 2026-12-26 定：说完后留 1 秒尾部静音缓存，别把最后面的声音掐断（可用 COSY_TAIL_SECONDS 调）
    tail_seconds = max(0.0, float(os.environ.get("COSY_TAIL_SECONDS", "1.0")))
    if tail_seconds > 0:
        audio = np.concatenate([audio, np.zeros(int(m.sample_rate * tail_seconds), dtype=np.float32)])
    return audio, m.sample_rate


def serve():
    from fastapi import FastAPI, Request
    from fastapi.responses import Response
    import uvicorn

    app = FastAPI()

    @app.get("/health")
    def health():
        return {"ok": True, "loaded": _model is not None}

    @app.post("/tts")
    async def tts(req: Request):
        body = await req.json()
        t0 = time.time()
        audio, sr = synth(body.get("text", ""), body.get("mood", "calm"),
                          float(body.get("speed", 1.0)), float(body.get("pitch", 0.0)),
                          body.get("timbre", "xiaoyi"), float(body.get("volume", 0.8)),
                          float(body.get("temperature", 1.0)), int(body.get("top_k", 5)),
                          float(body.get("top_p", 1.0)))
        buf = io.BytesIO()
        sf.write(buf, audio, sr, format="WAV")
        print(f"synth {time.time() - t0:.1f}s  {len(audio) / sr:.1f}s audio", flush=True)
        return Response(buf.getvalue(), media_type="audio/wav")

    uvicorn.run(app, host="127.0.0.1", port=PORT, log_level="warning")


if __name__ == "__main__":
    if "--serve" in sys.argv:
        serve()
    else:
        if len(sys.argv) < 3:
            print("用法: python cosy_service.py --serve  或  python cosy_service.py \"文字\" out.wav")
            sys.exit(2)
        text = sys.argv[1]
        out = sys.argv[2]
        a, s = synth(text)
        sf.write(out, a, s)
        print(out)
