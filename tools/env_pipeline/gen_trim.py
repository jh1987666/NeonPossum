"""Trim-sheet facade generator (Pass C, 2026-07-02).

Whole-building facade photos stretched over 1450-3300-unit towers go blurry
near the camera (playbook quality-bar miss, John: "flat images on boxes...
give them texture"). Industry fix = trim sheets: a sharp STOREFRONT STRIP for
street level + a seamless UPPER-FLOOR window tile that repeats cleanly.

  "F:\\J Hayes\\AI\\ComfyUI\\venv\\Scripts\\python.exe" gen_trim.py --zone 1

Outputs to assets/env/zone<N>/_candidates/ as trim_street_X.png (X-tileable)
and trim_upper_X.png (XY-tileable) + review sheet. John picks winners; winners
are renamed trim_street_01.png / trim_upper_01.png etc. in the zone folder.
Fetches via /view API — do not glob the ComfyUI output dir.
"""
import argparse, io, json, time, urllib.request, urllib.parse
from pathlib import Path
from PIL import Image

SERVER = "http://127.0.0.1:8199"
GAME = Path(r"F:\J Hayes\AI\NeonPossum")
CKPT = "SDXL\\GENERIC\\juggernautXL_v9.safetensors"   # post-2026-07-17 reorg path
LORA_XL_NEON = "SDXL\\Cyberpunk & Neon\\Glowing Neon Cyberpunk XL-Glowing Neon Cyberpunk.safetensors"

NEG = ("perspective, angled view, vanishing point, corner, alley, street, road, ground, "
       "pavement, floor, wet floor reflections, sidewalk, sky, "
       "horizon, roofline, people, person, vehicles, watermark, text, logo, border, frame, "
       "fisheye, cartoon, illustration, painting, blurry, low quality, depth of field")

ZONES = {
    1: {
        "street": ("orthographic architectural elevation photograph of a row of gritty "
                   "cyberpunk storefronts, camera exactly perpendicular to the wall, the "
                   "wall fills the entire frame edge to edge, glowing neon signboards with "
                   "alien glyphs, shuttered shops, noodle bar, pawn shop, steam vents, "
                   "cable bundles, grimy concrete and metal, teal and magenta neon accents, "
                   "photorealistic, even ambient light, flat, 2D game texture", 1216, 704),
        "upper":  ("seamless repeating texture of a dark cyberpunk highrise wall, regular "
                   "grid of windows, some lit warm and some dark, grimy concrete and metal "
                   "panels between windows, faint teal and magenta neon spill, thin cable "
                   "runs, flat front elevation, straight-on orthographic view, "
                   "photorealistic, even ambient light", 1024, 1024),
    },
    3: {
        "street": ("orthographic architectural elevation photograph of a rain-streaked dark steel "
                   "street-level wall, camera exactly perpendicular to the wall, the wall fills the "
                   "entire frame edge to edge, shuttered industrial units, teal and pink neon sign "
                   "panels, pipes and cable runs, wet metal and concrete, photorealistic, even "
                   "ambient light, flat, 2D game texture", 1216, 704),
        "upper":  ("seamless repeating texture of a dark rain-streaked steel and glass high-rise wall, "
                   "regular grid of lit and dark windows, girder seams, faint teal and pink neon "
                   "spill, thin cable runs, flat front elevation, straight-on orthographic view, "
                   "photorealistic, even ambient light", 1024, 1024),
    },
    # Zone 2 — Transit Underground (PRD: subway tunnel, oncoming trains,
    # third rail). Street band = station platform wall; upper = tunnel wall.
    2: {
        "street": ("orthographic architectural elevation photograph of a gritty "
                   "cyberpunk subway station wall, camera exactly perpendicular to the "
                   "wall, the wall fills the entire frame edge to edge, cracked ceramic "
                   "tile bands, glowing holographic transit route signs and ads, graffiti "
                   "tags, rusted metal service doors, cable conduits, steam vents, amber "
                   "and cyan neon accents, photorealistic, even ambient light, flat, "
                   "2D game texture", 1216, 704),
        "upper":  ("seamless repeating texture of a dark cyberpunk subway tunnel wall, "
                   "massive riveted concrete panels, horizontal bundles of pipes and "
                   "power cables, occasional glowing amber warning lights and junction "
                   "boxes, grime and water stains, faint cyan neon spill, flat front "
                   "elevation, straight-on orthographic view, photorealistic, even "
                   "ambient light", 1024, 1024),
    },
    # Zone 4 — Corporate Arcology (PRD: glass towers, holographic ads,
    # security). Street band = lobby-level curtain wall; upper = glass tower.
    4: {
        "street": ("orthographic architectural elevation photograph of a sleek "
                   "corporate arcology street-level wall, camera exactly perpendicular "
                   "to the wall, the wall fills the entire frame edge to edge, polished "
                   "glass curtain panels, glowing holographic advertising billboards "
                   "with alien glyphs, brushed steel columns, illuminated corporate "
                   "logos, security doors and turnstile gates, white and cyan light "
                   "strips with violet accents, pristine and sinister, photorealistic, "
                   "even ambient light, flat, 2D game texture", 1216, 704),
        "upper":  ("seamless repeating texture of a corporate glass skyscraper curtain "
                   "wall at night, regular grid of mirrored glass panels, some office "
                   "floors lit cool white and some dark, thin brushed steel mullions, "
                   "faint cyan and violet holographic glow reflections, flat front "
                   "elevation, straight-on orthographic view, photorealistic, even "
                   "ambient light", 1024, 1024),
    },
    # Zone 5 — Rooftop Chase (PRD: open sky, vents, neon signs; purple storm).
    # Street band = rooftop mechanical-level wall; upper = billboard tower.
    5: {
        # v3 2026-07-30: v1 ("pink and cyan neon accents") rendered AC units on
        # a solid PINK daylight bg (neon LoRA ate the palette); v2 fixed the
        # palette but "rooftop mechanical wall" isn't a strong architectural
        # concept — SDXL gave angled pipe beds and 3/4-view machines. v3 uses
        # zone 1/3's proven language: it is a BUILDING WALL, mechanical kit is
        # mounted ON it. "penthouse / mechanical penthouse" is the real term.
        "street": ("orthographic architectural elevation photograph of the dark grey "
                   "concrete wall of a rooftop mechanical penthouse at night, camera "
                   "exactly perpendicular to the wall, the wall fills the entire frame "
                   "edge to edge, wall-mounted ventilation grilles and exhaust louvers, "
                   "vertical conduit runs, a steel service door, hazard warning stripes "
                   "painted on the concrete, grime and rust streaks, a few small glowing "
                   "neon sign fragments, photorealistic, even ambient light, flat, "
                   "2D game texture", 1216, 704),
        "upper":  ("seamless repeating texture of a dark high-rise upper facade at "
                   "night, regular grid of windows some lit warm and some dark, giant "
                   "neon billboard fragments and holographic ad panels on steel frames, "
                   "antenna arrays, faint purple storm light spill, flat front "
                   "elevation, straight-on orthographic view, photorealistic, even "
                   "ambient light", 1024, 1024),
    },
}


def graph(pos: str, w: int, h: int, seed: int, prefix: str) -> dict:
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "LoraLoader", "inputs": {
            "model": ["1", 0], "clip": ["1", 1], "lora_name": LORA_XL_NEON,
            "strength_model": 0.65, "strength_clip": 0.65}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 1], "text": pos}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 1], "text": NEG}},
        "7": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["2", 0], "positive": ["5", 0],
              "negative": ["6", 0], "latent_image": ["7", 0], "seed": seed, "steps": 28,
              "cfg": 6.0, "sampler_name": "dpmpp_2m", "scheduler": "karras", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["1", 2]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }


def queue(g: dict) -> str:
    req = urllib.request.Request(SERVER + "/prompt", data=json.dumps({"prompt": g}).encode(),
                                 headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())["prompt_id"]


def wait_and_fetch(ids: list[str], timeout_s: int = 1800) -> dict:
    t0 = time.time()
    pending = set(ids)
    images = {}
    while pending and time.time() - t0 < timeout_s:
        time.sleep(4)
        for pid in list(pending):
            with urllib.request.urlopen(SERVER + "/history/" + pid, timeout=15) as r:
                h = json.load(r)
            if pid in h:
                st = h[pid].get("status", {})
                if st.get("status_str") == "error":
                    raise SystemExit(f"job {pid} ERRORED on the server (check ComfyUI console)")
                if h[pid].get("outputs"):
                    for node in h[pid]["outputs"].values():
                        for im in node.get("images", []):
                            q = urllib.parse.urlencode({
                                "filename": im["filename"],
                                "subfolder": im.get("subfolder", ""),
                                "type": im.get("type", "output")})
                            with urllib.request.urlopen(SERVER + "/view?" + q, timeout=60) as vr:
                                images[pid] = Image.open(io.BytesIO(vr.read())).convert("RGB")
                    pending.discard(pid)
                    print(f"done {pid} ({len(ids) - len(pending)}/{len(ids)})", flush=True)
    if pending:
        raise SystemExit(f"TIMEOUT waiting on {len(pending)} jobs")
    return images


def tile_x(im: Image.Image, band: int = 72) -> Image.Image:
    """Cross-fade left/right edges so the image repeats along X."""
    w, h = im.size
    out = im.copy()
    for i in range(band):
        a = 0.5 * (1.0 - i / band)
        left = im.crop((i, 0, i + 1, h))
        right = im.crop((w - 1 - i, 0, w - i, h))
        out.paste(Image.blend(left, right, 0.5 + a * 0.0), (i, 0))
        out.paste(Image.blend(right, left, 0.5), (w - 1 - i, 0))
    return out


def tile_xy(im: Image.Image) -> Image.Image:
    """Offset by half and cross-fade the centered seams (repeats X and Y)."""
    w, h = im.size
    off = Image.new("RGB", (w, h))
    off.paste(im.crop((w // 2, h // 2, w, h)), (0, 0))
    off.paste(im.crop((0, h // 2, w // 2, h)), (w // 2, 0))
    off.paste(im.crop((w // 2, 0, w, h // 2)), (0, h // 2))
    off.paste(im.crop((0, 0, w // 2, h // 2)), (w // 2, h // 2))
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
    return off


def contact(cands: Path) -> None:
    imgs = sorted(cands.glob("trim_*.png"))
    if not imgs:
        return
    th = 300
    tiles = [Image.open(f).convert("RGB") for f in imgs]
    tiles = [t.resize((max(1, int(t.width * th / t.height)), th)) for t in tiles]
    sheet = Image.new("RGB", (sum(t.width for t in tiles) + 8 * len(tiles), th + 20), (12, 12, 16))
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet)
    x = 4
    for f, t in zip(imgs, tiles):
        sheet.paste(t, (x, 0))
        d.text((x, th + 2), f.stem, fill=(255, 220, 60))
        x += t.width + 8
    sheet.save(cands / "review_trim.png")
    print("sheet:", cands / "review_trim.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--zone", type=int, default=1)
    ap.add_argument("--count", type=int, default=4)
    ap.add_argument("--seed", type=int, default=7300)
    ap.add_argument("--only", choices=["street", "upper", "both"], default="both")
    args = ap.parse_args()

    z = ZONES[args.zone]
    ids, kinds = [], []
    for kind in ("street", "upper") if args.only == "both" else (args.only,):
        pos, w, h = z[kind]
        for i in range(args.count):
            ids.append(queue(graph(pos, w, h, args.seed + i * 7 + (0 if kind == "street" else 1000),
                                   f"np_trim/z{args.zone}_{kind}_{chr(97 + i)}")))
            kinds.append((kind, chr(97 + i)))
    print(f"queued {len(ids)} jobs")
    images = wait_and_fetch(ids)

    cands = GAME / "assets" / "env" / f"zone{args.zone}" / "_candidates"
    cands.mkdir(parents=True, exist_ok=True)
    for pid, (kind, tag) in zip(ids, kinds):
        if pid not in images:
            continue
        im = images[pid]
        im = tile_x(im) if kind == "street" else tile_xy(im)
        p = cands / f"trim_{kind}_{tag}.png"
        im.save(p)
        print("saved", p)
    contact(cands)


if __name__ == "__main__":
    main()
