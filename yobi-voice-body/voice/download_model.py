"""下载 CosyVoice2-0.5B 权重（约 5.36 GB）到指定目录。

Yobi 本机的模型来自 ModelScope：iic/CosyVoice2-0.5B（目录里有 .msc/.mv 标记）。
本脚本只调用官方 modelscope/huggingface_hub 下载，不打包、不重传权重。
用法： venv-cosy\\Scripts\\python.exe download_model.py <目标目录>
"""
import os
import sys
import time

TARGET = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "CosyVoice2-0.5B")
os.makedirs(TARGET, exist_ok=True)

if os.path.exists(os.path.join(TARGET, "llm.pt")) and os.path.exists(os.path.join(TARGET, "cosyvoice2.yaml")):
    print("already exists:", TARGET)
    sys.exit(0)

t0 = time.time()
try:
    from modelscope import snapshot_download
    print("Downloading iic/CosyVoice2-0.5B via ModelScope ->", TARGET, flush=True)
    p = snapshot_download("iic/CosyVoice2-0.5B", local_dir=TARGET)
    print("MODEL_DIR:", p or TARGET, "in", round(time.time() - t0, 1), "s")
except Exception as e:
    print("ModelScope download failed:", repr(e), flush=True)
    print("Trying Hugging Face FunAudioLLM/CosyVoice2-0.5B ...", flush=True)
    from huggingface_hub import snapshot_download as hf_download
    p = hf_download("FunAudioLLM/CosyVoice2-0.5B", local_dir=TARGET)
    print("MODEL_DIR:", p or TARGET, "in", round(time.time() - t0, 1), "s")
