"""把桌宠自带的台词预先合成好，放进它的语音缓存（Yobi 可移植版，2026-12-26）。

缓存名跟 FishPet 一致：say-{FNV1a32(UTF8(text))}.wav（FishPet 用同一个算法）。
用法：venv-cosy\\Scripts\\python.exe warm_cache.py
需要用到的环境变量（install-body.ps1 会写进用户环境变量）：
  YOBI_BODY_ROOT  大肥鱼身体目录（含 mutter.txt / cache/voice 的那一层）；默认 %USERPROFILE%\\大肥鱼插件
  YOBI_TTS_ROOT   嗓音目录，含 config.json；默认本文件所在目录
  COSY_PORT       嗓音服务端口，默认 9882
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
PET = os.environ.get("YOBI_BODY_ROOT") or os.path.join(os.environ.get("USERPROFILE", os.path.expanduser("~")), "大肥鱼插件")
CACHE = os.path.join(PET, "cache", "voice")
TTS_ROOT = os.environ.get("YOBI_TTS_ROOT") or HERE
CONFIG = os.path.join(TTS_ROOT, "config.json")
PORT = int(os.environ.get("COSY_PORT", "9882"))
SKIP = {"welcome.txt", "events.txt", "alarms.txt"}   # 格式杂，先不预热


def fnv1a32(text: str) -> int:
    h = 2166136261
    for b in text.encode("utf-8"):
        h ^= b
        h = (h * 16777619) & 0xFFFFFFFF
    return h


def mood_of(t: str) -> str:
    if "！" in t or "!" in t:
        return "happy"
    if any(k in t for k in ("……", "…", "难受", "难过", "累", "对不起", "不敢", "怕")):
        return "sad"
    return "calm"


def clean(t: str) -> str:
    t = re.sub(r"〔[^〕]*〕", "", t)
    return t.strip()


def lines_of(path: str):
    texts = []
    try:
        with open(path, encoding="utf-8") as f:
            for raw in f:
                line = raw.strip()
                if not line or line.startswith("//"):
                    continue
                parts = [p.strip() for p in line.split("|")]
                name = os.path.basename(path)
                if name in ("mutter.txt", "skits.txt"):
                    cand = parts[0]
                elif name in ("touch.txt", "hover.txt", "stroke.txt", "dizzy.txt"):
                    cand = parts[-1] if len(parts) > 1 else parts[0]
                else:
                    cand = parts[0]
                cand = clean(cand)
                if len(cand) >= 2 and not cand.startswith("@"):
                    texts.append(cand)
    except FileNotFoundError:
        pass
    return texts


def synth(text: str, mood: str, out_path: str) -> bool:
    body = json.dumps({"text": text, "mood": mood,
                       "speed": cfg.get("local_speed", 1.0),
                       "pitch": cfg.get("local_pitch", 0.0),
                       "timbre": cfg.get("timbre", "xiaoyi"),
                       "volume": float(cfg.get("local_volume", 80)) / 100.0,
                       "temperature": cfg.get("temperature", 1.0),
                       "top_k": cfg.get("top_k", 5),
                       "top_p": cfg.get("top_p", 1.0)}).encode("utf-8")
    req = urllib.request.Request(f"http://127.0.0.1:{PORT}/tts", data=body,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
        if len(data) < 2000:
            return False
        with open(out_path, "wb") as f:
            f.write(data)
        return True
    except Exception as ex:
        print("fail", text[:12], type(ex).__name__, flush=True)
        return False


if __name__ == "__main__":
    if not os.path.isdir(PET):
        raise SystemExit(f"找不到大肥鱼身体目录：{PET}（请设置 YOBI_BODY_ROOT）")
    with open(CONFIG, encoding="utf-8-sig") as f:
        raw_cfg = f.read()
    cfg = json.loads(raw_cfg)
    os.makedirs(CACHE, exist_ok=True)
    all_texts = []
    for name in sorted(os.listdir(PET)):
        if not name.endswith(".txt") or name in SKIP:
            continue
        all_texts += lines_of(os.path.join(PET, name))
    seen, todo = set(), []
    for t in all_texts:
        if t in seen:
            continue
        seen.add(t)
        sig = "|speech|{:08X}".format(fnv1a32(raw_cfg))
        path = os.path.join(CACHE, f"say-{fnv1a32(t + sig):08X}.wav")
        if os.path.exists(path) and os.path.getsize(path) > 1000:
            continue
        todo.append((t, path))
    print(f"共 {len(seen)} 句，需要合成 {len(todo)} 句", flush=True)
    ok = 0
    for i, (t, path) in enumerate(todo, 1):
        if synth(t, mood_of(t), path):
            ok += 1
        if i % 10 == 0:
            print(f"{i}/{len(todo)} 完成 {ok}", flush=True)
    print(f"预热结束：成功 {ok}/{len(todo)}", flush=True)
