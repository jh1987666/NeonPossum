"""Character voice lines via the ElevenLabs API (John's account).

Primary voice lane per docs/AI_PIPELINE_2026-07-10.md (Bark+RVC = free
fallback). Key is read from env ELEVENLABS_API_KEY or the file
D:\\AI\\_keys\\elevenlabs.key — never passed on the command line.

Run with system Python (stdlib only):
  python eleven_lines.py --list-voices
  python eleven_lines.py --voice <voice_id> --line "Let's go!" --out out.mp3
  python eleven_lines.py --voice <voice_id> --zee-pack     (full PRD §13 set)

Output: mp3 (convert to OGG at game-ingestion time).
"""
import argparse
import json
import os
import re
import urllib.request
from pathlib import Path

API = "https://api.elevenlabs.io/v1"
KEY_FILE = Path(r"D:\AI\_keys\elevenlabs.key")
PACK_DIR = Path(r"D:\J Hayes\AI\NeonPossum\_candidates\voice_zee")

# PRD §13 — Zee's launch line set. Short, punchy, occasional.
ZEE_LINES = {
    "start_letsgo": "Let's go!",
    "start_timetorun": "Time to run!",
    "start_onyourleft": "On your left!",
    "combo_nailedit": "Nailed it!",
    "combo_comeon": "Come on!",
    "combo_keepcoming": "Keep coming!",
    "boss_ohhellno": "Oh hell no—",
    "boss_really": "Really?!",
    "death_ugh": "Ugh—",
    "death_notagain": "Not again!",
    "revive_onemoreshot": "One more shot!",
    "revive_notdoneyet": "Not done yet!",
    "powerup_yes": "YES!",
    "powerup_magnetnice": "Magnet — nice!",
}


def get_key() -> str:
    k = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not k and KEY_FILE.exists():
        k = KEY_FILE.read_text().strip()
    if not k:
        raise SystemExit("No API key: set ELEVENLABS_API_KEY or create "
                         f"{KEY_FILE}")
    return k


def req(path: str, key: str, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    r = urllib.request.Request(API + path, data,
                               {"xi-api-key": key,
                                "Content-Type": "application/json"})
    return urllib.request.urlopen(r, timeout=120).read()


def tts(key: str, voice: str, text: str, out: Path):
    audio = req(f"/text-to-speech/{voice}", key, {
        "text": text,
        "model_id": "eleven_multilingual_v2",
        "voice_settings": {"stability": 0.45, "similarity_boost": 0.8,
                           "style": 0.55, "use_speaker_boost": True},
    })
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(audio)
    print(f"{out.name}  ({len(audio)} bytes)  \"{text}\"")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--list-voices", action="store_true")
    ap.add_argument("--voice", help="ElevenLabs voice_id")
    ap.add_argument("--line", help="single line of text")
    ap.add_argument("--out", help="output mp3 for --line")
    ap.add_argument("--zee-pack", action="store_true",
                    help=f"generate all PRD §13 Zee lines into {PACK_DIR}")
    args = ap.parse_args()
    key = get_key()

    if args.list_voices:
        voices = json.loads(req("/voices", key))["voices"]
        for v in voices:
            labels = ", ".join(f"{k}={val}" for k, val in (v.get("labels") or {}).items())
            print(f"{v['voice_id']}  {v['name']:24s} {labels}")
        return
    if not args.voice:
        raise SystemExit("--voice required (find one with --list-voices)")
    if args.zee_pack:
        for name, text in ZEE_LINES.items():
            tts(key, args.voice, text, PACK_DIR / f"zee_{name}.mp3")
        print(f"\npack complete -> {PACK_DIR}")
        return
    if args.line:
        out = Path(args.out or re.sub(r"\W+", "_", args.line)[:24] + ".mp3")
        tts(key, args.voice, args.line, out)
        return
    raise SystemExit("nothing to do: use --list-voices, --line, or --zee-pack")


if __name__ == "__main__":
    main()
