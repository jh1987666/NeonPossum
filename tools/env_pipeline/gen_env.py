"""ComfyUI environment-art generator (playbook #4 Source B).

Queues zone facade variants + a tileable road texture on the local ComfyUI
(port 8199, JuggernautXL v9 + Glowing Neon Cyberpunk XL LoRA), waits for the
queue to drain, copies results into assets/env/zone<N>/_candidates/ and builds
a contact sheet for one-look review.

  python gen_env.py            # zone 1 default batch
  python gen_env.py --zone 2   # zone variants (prompt table below)
  python gen_env.py --lora "SDXL\\Cyberpunk & Neon\\PE Neon Sign-PENeonSign, neon sign, glowing colorful.safetensors" --lora-w 0.5
"""
import argparse, json, shutil, time, urllib.request
from pathlib import Path
from PIL import Image

SERVER = "http://127.0.0.1:8199"
COMFY_OUT = Path(r"F:\J Hayes\AI\ComfyUI\output")
GAME = Path(r"F:\J Hayes\AI\NeonPossum")
# Path updated 2026-07-19: the 7/17 model-library reorg moved checkpoints
# under BaseModel\Category (was flat GENERIC\).
CKPT = "SDXL\\GENERIC\\juggernautXL_v9.safetensors"
LORA_XL_NEON = "SDXL\\Cyberpunk & Neon\\Glowing Neon Cyberpunk XL-Glowing Neon Cyberpunk.safetensors"

NEG_FACADE = ("perspective, angled view, vanishing point, street, road, ground, sky, horizon, "
              "people, person, vehicles, car, watermark, logo, border, frame, fisheye, "
              "cartoon, illustration, painting, blurry, low quality, readable english text")
NEG_ROAD = ("perspective, horizon, vanishing point, objects, vehicles, people, feet, "
            "text, border, frame, visible seam, drawing, cartoon")
# Zone-specific extra negatives appended to NEG_ROAD (zone 3's crack-crazed
# lava-vein look kept coming back through the neon LoRA; learned 7/16).
NEG_ROAD_EXTRA = {
    3: ", cracks, cracked mud, lava, magma, veins, glowing patterns, "
       "cobblestone, stones, rubble",
    # Purple-brick failure mode, both seeds 7/19 (neon LoRA overpowers
    # "concrete" when the prompt says purple).
    5: ", bricks, brick wall, stone blocks, cobblestone, masonry, tiles, "
       "purple surface, saturated color",
}

# Per-zone facade prompt fragments (PRD section 4 themes + game ZONE_PALETTES hues).
ZONE_STYLE = {
    1: ("teal and magenta neon accents, rain-wet grimy concrete and corrugated metal, dark alley shop",
        ["glowing neon signboard with japanese glyphs, noodle bar storefront, steam vents, hanging lanterns",
         "pawn shop storefront, amber neon sign, barred windows, graffiti, trash bags",
         "dark residential tenement wall, rusty fire escape, few small neon signs, lit windows with blinds",
         "electronics arcade storefront, cyan holographic signage, screens in windows, cable bundles"]),
    2: ("amber and orange sodium lighting, concrete subway tunnel wall, Glowing Neon Cyberpunk",
        ["subway tunnel wall with support pillars and warning stripes, overhead light strip",
         "tiled underground station wall, transit signage, grime streaks",
         "concrete tunnel segment with thick cable runs and junction boxes",
         "maintenance alcove with amber caution lights and vents"]),
    3: ("teal and pink neon accents, rain-streaked dark steel and glass high-rise, industrial gantry",
        ["dark steel high-rise wall with stacked lit windows, teal neon sign panels, rain streaks",
         "industrial scaffold facade with pipes, catwalk gantries, pink neon accents, wet metal",
         "glass-and-girder tower wall, holographic ad panels, cyan glow spill, rain",
         "riveted steel wall with vent grilles, hanging cables, small neon signs, drips"]),
    4: ("cool blue corporate lighting, glass and steel curtain wall",
        ["sleek corporate tower glass facade, lit office grid, holographic ad panel",
         "polished lobby wall with blue LED strips and security panels",
         "server-room glass wall with racks and status lights",
         "atrium wall with hanging gardens and blue accent lighting"]),
    5: ("purple and pink night sky glow, rooftop structures",
        ["rooftop parapet wall with antennas and blinking beacons",
         "rooftop HVAC units and water tank against night haze",
         "billboard structure on rooftop, neon advertisement",
         "helipad edge structures with warning lights"]),
}

ROAD_PROMPT = {
    1: "seamless texture, wet asphalt road surface at night, top-down flat view, rain sheen "
       "reflecting faint pink and cyan neon, cracks, tar repair lines, subtle white paint wear, "
       "photorealistic, even lighting, Glowing Neon Cyberpunk",
    # v2 2026-07-30: v1 ("amber light sheen") rendered an ALL-YELLOW cobble
    # tile that dominated the frame (John: "everything is yellow"). Describe
    # dark concrete plainly; amber stays an accent, not the body color.
    2: "seamless texture, dark grey concrete subway platform floor at night, top-down "
       "flat view, wet grime sheen, expansion joints, faint scattered amber light "
       "reflection, oil stains, photorealistic, even lighting",
    # v3 2026-07-16: v1 (cracked+debris+teal/pink) = lava veins ("melting",
    # John); v2 ("subtle hairline cracks") still rendered crack-crazed glowing
    # mud. Ask for SMOOTH asphalt + negative-prompt the cracks instead.
    3: "seamless texture, smooth dark wet asphalt road surface at night, top-down "
       "flat view, fine asphalt grain, rain sheen, faint cool blue-grey "
       "reflection, photorealistic, even lighting",
    4: "seamless texture, polished dark corporate floor tiles, top-down flat view, faint blue "
       "reflections, photorealistic, even lighting",
    # v2 2026-07-19: v1 ("purple night sheen" + neon LoRA) rendered saturated
    # purple BRICK both seeds. Same lesson as zone 3: describe the flat
    # surface plainly and negative-prompt the failure mode instead.
    5: "seamless texture, flat poured concrete rooftop surface, top-down flat view, "
       "grey concrete, faint gravel patches, tar seams, subtle cool purple ambient "
       "reflection, photorealistic, even lighting",
}


def graph(pos: str, neg: str, w: int, h: int, seed: int, prefix: str,
          loras: list[tuple[str, float]]) -> dict:
    g = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": None, "text": pos}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": None, "text": neg}},
        "7": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": None, "positive": ["5", 0],
              "negative": ["6", 0], "latent_image": ["7", 0], "seed": seed, "steps": 28,
              "cfg": 6.0, "sampler_name": "dpmpp_2m", "scheduler": "karras", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["1", 2]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }
    model, clip, nid = ["1", 0], ["1", 1], 20
    for name, wt in loras:
        g[str(nid)] = {"class_type": "LoraLoader", "inputs": {
            "model": model, "clip": clip, "lora_name": name,
            "strength_model": wt, "strength_clip": wt}}
        model, clip = [str(nid), 0], [str(nid), 1]
        nid += 1
    g["5"]["inputs"]["clip"] = clip
    g["6"]["inputs"]["clip"] = clip
    g["8"]["inputs"]["model"] = model
    return g


def queue(g: dict) -> str:
    req = urllib.request.Request(SERVER + "/prompt", data=json.dumps({"prompt": g}).encode(),
                                 headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())["prompt_id"]


def wait(ids: list[str], timeout_s: int = 1800) -> None:
    t0 = time.time()
    pending = set(ids)
    while pending and time.time() - t0 < timeout_s:
        time.sleep(5)
        for pid in list(pending):
            with urllib.request.urlopen(SERVER + "/history/" + pid, timeout=15) as r:
                h = json.load(r)
            if pid in h and h[pid].get("outputs"):
                pending.discard(pid)
                print(f"done {pid} ({len(ids) - len(pending)}/{len(ids)})", flush=True)
    if pending:
        raise SystemExit(f"TIMEOUT waiting on {len(pending)} jobs")


def make_tileable(p: Path) -> None:
    """Offset by half and cross-fade the seams so the road tile repeats cleanly."""
    im = Image.open(p).convert("RGB")
    w, h = im.size
    off = Image.new("RGB", (w, h))
    off.paste(im.crop((w // 2, h // 2, w, h)), (0, 0))
    off.paste(im.crop((0, h // 2, w // 2, h)), (w // 2, 0))
    off.paste(im.crop((w // 2, 0, w, h // 2)), (0, h // 2))
    off.paste(im.crop((0, 0, w // 2, h // 2)), (w // 2, h // 2))
    # blend a band across the now-centered seams using the original image
    band = 64
    for axis in (0, 1):
        for i in range(-band, band):
            a = 0.5 * (1.0 - abs(i) / band)
            if axis == 0:
                x = w // 2 + i
                strip = Image.blend(off.crop((x, 0, x + 1, h)), im.crop((x, 0, x + 1, h)), a)
                off.paste(strip, (x, 0))
            else:
                y = h // 2 + i
                strip = Image.blend(off.crop((0, y, w, y + 1)), im.crop((0, y, w, y + 1)), a)
                off.paste(strip, (0, y))
    off.save(p)


def contact(cands: Path) -> None:
    imgs = sorted(cands.glob("gen_*.png"))
    if not imgs:
        return
    th = 300
    tiles = [Image.open(f).convert("RGB") for f in imgs]
    tiles = [t.resize((int(t.width * th / t.height), th)) for t in tiles]
    sheet = Image.new("RGB", (sum(t.width for t in tiles) + 8 * len(tiles), th + 20), (12, 12, 16))
    x = 4
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet)
    for f, t in zip(imgs, tiles):
        sheet.paste(t, (x, 0))
        d.text((x, th + 2), f.stem[-22:], fill=(255, 220, 60))
        x += t.width + 8
    sheet.save(cands / "gen_review_sheet.png")
    print("sheet:", cands / "gen_review_sheet.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--zone", type=int, default=1)
    ap.add_argument("--seed", type=int, default=7100)
    ap.add_argument("--lora", action="append", default=[])
    ap.add_argument("--lora-w", type=float, default=0.5)
    ap.add_argument("--no-road", action="store_true")
    ap.add_argument("--road-only", action="store_true",
                    help="regen just the road tile (keep approved facades)")
    args = ap.parse_args()

    loras = [(LORA_XL_NEON, 0.65)] + [(l, args.lora_w) for l in args.lora]
    common, variants = ZONE_STYLE[args.zone]
    prefix = f"np_env/z{args.zone}"
    ids = []
    if not args.road_only:
        for i, v in enumerate(variants):
            pos = (f"flat front elevation of a {v}, {common}, night, photorealistic, "
                   "straight-on orthographic view, building face fills the entire frame, "
                   "Glowing Neon Cyberpunk, highly detailed")
            ids.append(queue(graph(pos, NEG_FACADE, 832, 1216, args.seed + i,
                                    f"{prefix}_facade_{chr(97 + i)}", loras)))
    if not args.no_road:
        road_neg = NEG_ROAD + NEG_ROAD_EXTRA.get(args.zone, "")
        # Zone 3 road: neon LoRA pushes glow into the tile — plain asphalt
        # renders calmer without it.
        road_loras = [] if args.zone == 3 else loras
        ids.append(queue(graph(ROAD_PROMPT[args.zone], road_neg, 1024, 1024,
                                args.seed + 50, f"{prefix}_road", road_loras)))
    print(f"queued {len(ids)} jobs")
    wait(ids)

    cands = GAME / "assets" / "env" / f"zone{args.zone}" / "_candidates"
    cands.mkdir(parents=True, exist_ok=True)
    # Collect via the /view API — ComfyUI's on-disk output dir is nonstandard
    # on this install (filesystem glob silently finds nothing; learned 7/16).
    import urllib.parse
    hist = json.loads(urllib.request.urlopen(SERVER + "/history?max_items=60",
                                             timeout=30).read())
    n = 0
    for _pid, rec in hist.items():
        for _nid, out in rec.get("outputs", {}).items():
            for im in out.get("images", []):
                if im.get("subfolder") == "np_env" and im["filename"].startswith(f"z{args.zone}_"):
                    q = urllib.parse.urlencode({"filename": im["filename"],
                                                "subfolder": "np_env", "type": im["type"]})
                    dst = cands / f"gen_{im['filename']}"
                    dst.write_bytes(urllib.request.urlopen(SERVER + "/view?" + q, timeout=60).read())
                    if "_road_" in im["filename"]:
                        make_tileable(dst)
                    n += 1
    print(f"collected {n} images")
    contact(cands)


if __name__ == "__main__":
    main()
