"""
Batch-converts all .wav files in NeonPossum/assets/audio/ to .ogg (Vorbis, q5).
Run this once before changing sfx.gd to point to .ogg files.

Requirements:
    pip install pydub
    ffmpeg on PATH (already installed for ComfyUI)

Usage:
    python convert_audio_to_ogg.py
"""

import subprocess
import sys
from pathlib import Path

AUDIO_DIR = Path(__file__).parent.parent / "assets" / "audio"

def convert(wav_path: Path) -> None:
    ogg_path = wav_path.with_suffix(".ogg")
    if ogg_path.exists():
        print(f"  skip (exists): {ogg_path.name}")
        return
    result = subprocess.run(
        ["ffmpeg", "-y", "-i", str(wav_path),
         "-c:a", "libvorbis", "-q:a", "5",
         str(ogg_path)],
        capture_output=True, text=True
    )
    if result.returncode == 0:
        orig_kb = wav_path.stat().st_size // 1024
        ogg_kb  = ogg_path.stat().st_size // 1024
        print(f"  OK  {wav_path.name} -> {ogg_path.name}  ({orig_kb}KB -> {ogg_kb}KB)")
    else:
        print(f"  FAIL {wav_path.name}: {result.stderr[-200:]}")

if __name__ == "__main__":
    wavs = list(AUDIO_DIR.glob("*.wav"))
    if not wavs:
        print(f"No .wav files found in {AUDIO_DIR}")
        sys.exit(1)
    print(f"Converting {len(wavs)} file(s) in {AUDIO_DIR}...\n")
    for wav in sorted(wavs):
        convert(wav)
    print("\nDone. Then update sfx.gd SOUNDS paths from .wav to .ogg.")
