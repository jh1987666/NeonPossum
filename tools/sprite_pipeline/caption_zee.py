# Generate caption .txt files for ZEE's LoRA dataset, then write a clean zip
# (PNGs + TXTs only, no Godot .import files).

import os
import zipfile
from pathlib import Path

DATASET_DIR = Path(r"F:\J Hayes\AI\NeonPossum\tools\lora_datasets\Zee")
OUTPUT_ZIP  = Path(r"F:\J Hayes\AI\NeonPossum\tools\lora_datasets\zee_lora_upload.zip")

TRIGGER = "zee_goblin_girl"

# Core identity tags — present in every caption.
# Outfit/pose intentionally omitted here so the model learns the CHARACTER
# across varied outfits rather than locking to one look.
CHARACTER_TAGS = (
    "chibi goblin girl, green skin, olive skin, "
    "large pointed ears, orange-tipped ears, "
    "long pink and purple hair, multicolor hair, pink purple hair, "
    "amber eyes, orange eyes, large expressive eyes, "
    "black wrist cuffs, wristbands, "
    "3d rendered character, stylized chibi, fantasy character, "
    "game character, full body"
)

CAPTION = f"{TRIGGER}, {CHARACTER_TAGS}"

def main():
    pngs = sorted(DATASET_DIR.glob("*.png"))
    if not pngs:
        print("No PNGs found in", DATASET_DIR)
        return

    # Write a .txt caption file next to each PNG
    for png in pngs:
        txt = png.with_suffix(".txt")
        txt.write_text(CAPTION, encoding="utf-8")
        print(f"  captioned: {png.name}")

    # Build a clean zip: PNGs + TXTs only (no .import junk)
    with zipfile.ZipFile(OUTPUT_ZIP, "w", zipfile.ZIP_DEFLATED) as zf:
        for png in pngs:
            zf.write(png, png.name)
            txt = png.with_suffix(".txt")
            if txt.exists():
                zf.write(txt, txt.name)

    size_mb = OUTPUT_ZIP.stat().st_size / 1_048_576
    print(f"\nDone. {len(pngs)} images captioned.")
    print(f"Upload zip: {OUTPUT_ZIP}  ({size_mb:.1f} MB)")
    print(f"\nTrigger word: {TRIGGER}")
    print("Use this word in your ComfyUI prompts after training.")

if __name__ == "__main__":
    main()
