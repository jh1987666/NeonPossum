"""ComfyUI obstacle-sprite generator (Phase 2, 2026-07-02).

Regenerates the zone-1 obstacle sprites (assets/sprites/obstacles/<id>.png) at
the studio quality bar. Rear elevation views per PRD section 14/17. Run with
the ComfyUI venv python (has rembg + PIL):

  "F:\\J Hayes\\AI\\ComfyUI\\venv\\Scripts\\python.exe" gen_obstacle.py --type bus
  ... --type bus --count 4 --seed 9100

NO-SLOP GATE: generate ONE type, John approves from the contact sheet, then
batch the rest. Candidates land in assets/sprites/obstacles/_candidates/;
winner gets cut over the live <id>.png by hand (copy, never move).
Outputs are fetched via the /view API — the ComfyUI output dir is nonstandard,
do NOT glob the filesystem for results.
"""
import argparse, io, json, time, urllib.request, urllib.parse
from pathlib import Path
from PIL import Image

SERVER = "http://127.0.0.1:8199"
GAME = Path(r"F:\J Hayes\AI\NeonPossum")
CKPT = "SDXL\\GENERIC\\juggernautXL_v9.safetensors"
LORA_XL_NEON = "SDXL\\Cyberpunk & Neon\\Glowing Neon Cyberpunk XL-Glowing Neon Cyberpunk.safetensors"

STYLE = ("night, rain-wet, subtle neon trim glow, teal and magenta accents, "
         "photorealistic render, centered, full object visible with margin, "
         "plain dark grey studio background, Glowing Neon Cyberpunk")
NEG = ("three-quarter view, angled, rotated, tilted, side view, front view, windshield, "
       "wipers, side mirrors visible, perspective, vanishing point, street, "
       "road, buildings, people, person, driver, shadow on ground, reflection floor, "
       "cropped, cut off, watermark, text, logo, border, frame, cartoon, illustration, "
       "blurry, low quality, multiple objects")

# img2img negative: composition comes from the init image, so no view terms —
# they'd fight the init (e.g. banning "windshield" on a front-view bus)
NEG_I2I = ("people, person, driver, cropped, cut off, watermark, border, frame, "
           "cartoon, illustration, blurry, low quality")

# id -> (prompt subject, latent w, latent h)
PROMPTS = {
    "bus":      ("the back of a heavy cyberpunk city transit bus photographed from directly "
                 "behind at bumper height, perfectly centered, perfectly symmetrical flat "
                 "rear elevation, large rear window, glowing tail light bars, illuminated "
                 "route number display, grimy boxy metal panels", 1024, 1024),
    "bus_front": ("the front of a heavy cyberpunk city transit bus, straight-on flat front "
                 "elevation, large windshield, illuminated route sign, glowing neon trim "
                 "lines along the body, grimy boxy metal panels, tuned underglow", 1024, 1024),
    "car":      ("flat rear elevation view of a cyberpunk sedan car, glowing tail light bar, "
                 "wet metallic paint, aftermarket spoiler", 1024, 1024),
    "moto":     ("flat rear elevation view of a parked cyberpunk sport motorcycle, glowing "
                 "tail light, carbon panels", 832, 1216),
    "trashcan": ("flat front elevation view of a battered metal municipal trash can with "
                 "dented lid, grime and stickers", 832, 1216),
    "dumpster": ("flat front elevation view of a heavy industrial dumpster, chipped paint, "
                 "graffiti tags, rubbish poking from under the lid", 1024, 1024),
    "cart":     ("flat rear elevation view of an overloaded shopping cart stuffed with bags "
                 "and salvage, wonky wheel", 832, 1216),
    "cone":     ("flat front elevation view of a scuffed orange traffic cone with reflective "
                 "band", 832, 1216),
    "barrier":  ("flat front elevation view of a road construction barrier, striped hazard "
                 "panels, small warning beacon lamps", 1024, 1024),
}


def upload(p: Path, dark_bg: bool = True) -> str:
    """Upload an init image to ComfyUI (/upload/image), flattening alpha onto
    a dark studio bg and upscaling toward ~1MP so SDXL has pixels to work with.
    Returns the server-side filename for LoadImage."""
    im = Image.open(p).convert("RGBA")
    if dark_bg:
        bg = Image.new("RGBA", im.size, (26, 26, 32, 255))
        bg.paste(im, (0, 0), im)
        im = bg.convert("RGB")
    scale = max(1.0, 1024.0 / max(im.size))
    if scale > 1.0:
        im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, format="PNG")
    boundary = "----npobsboundary7g2"
    name = f"init_{p.stem}.png"
    body = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; "
            f"filename=\"{name}\"\r\nContent-Type: image/png\r\n\r\n").encode() \
        + buf.getvalue() + f"\r\n--{boundary}--\r\n".encode()
    req = urllib.request.Request(SERVER + "/upload/image", data=body, headers={
        "Content-Type": f"multipart/form-data; boundary={boundary}"})
    r = json.loads(urllib.request.urlopen(req, timeout=60).read())
    return r["name"]


def graph(pos: str, w: int, h: int, seed: int, prefix: str,
          init_name: str = "", denoise: float = 1.0) -> dict:
    g = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "LoraLoader", "inputs": {
            "model": ["1", 0], "clip": ["1", 1], "lora_name": LORA_XL_NEON,
            "strength_model": 0.5, "strength_clip": 0.5}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 1], "text": pos}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 1],
              "text": NEG_I2I if init_name else NEG}},
        "7": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["2", 0], "positive": ["5", 0],
              "negative": ["6", 0], "latent_image": ["7", 0], "seed": seed, "steps": 28,
              "cfg": 6.0, "sampler_name": "dpmpp_2m", "scheduler": "karras", "denoise": denoise}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["1", 2]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }
    if init_name:
        # img2img: init image locks composition (straight-on pose), denoise
        # controls how far the restyle goes. txt2img kept refusing flat rear
        # elevations of vehicles (2026-07-02, two rounds) — this is the fix.
        g["11"] = {"class_type": "LoadImage", "inputs": {"image": init_name}}
        g["12"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["11", 0], "vae": ["1", 2]}}
        g["8"]["inputs"]["latent_image"] = ["12", 0]
        del g["7"]
    return g


def queue(g: dict) -> str:
    req = urllib.request.Request(SERVER + "/prompt", data=json.dumps({"prompt": g}).encode(),
                                 headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())["prompt_id"]


def wait_and_fetch(ids: list[str], timeout_s: int = 1200) -> list[Image.Image]:
    """Wait for jobs, pull result images through the /view API."""
    t0 = time.time()
    pending = set(ids)
    images: dict[str, Image.Image] = {}
    while pending and time.time() - t0 < timeout_s:
        time.sleep(4)
        for pid in list(pending):
            with urllib.request.urlopen(SERVER + "/history/" + pid, timeout=15) as r:
                h = json.load(r)
            if pid in h and h[pid].get("outputs"):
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
    return [images[pid] for pid in ids if pid in images]


def cutout(im: Image.Image) -> Image.Image:
    """rembg cutout, auto-cropped to content + small pad.
    NOTE: birefnet-general does NOT load in this venv (onnxruntime can't parse
    its external tensors — 2026-07-02); isnet-general-use works and handles
    hard-edged objects like vehicles well."""
    from rembg import remove, new_session
    if not hasattr(cutout, "_session"):
        cutout._session = new_session("isnet-general-use")
    out = remove(im, session=cutout._session)
    bbox = out.getchannel("A").getbbox()
    if bbox:
        pad = 12
        out = out.crop((max(0, bbox[0] - pad), max(0, bbox[1] - pad),
                        min(out.width, bbox[2] + pad), min(out.height, bbox[3] + pad)))
    return out


def contact(cands: Path, otype: str) -> None:
    imgs = sorted(cands.glob(f"gen_{otype}_*.png"))
    if not imgs:
        return
    current = cands.parent / f"{otype.replace('_front', '')}.png"   # live sprite leads the sheet
    if current.exists():
        imgs = [current] + imgs
    th = 340
    tiles = [Image.open(f).convert("RGBA") for f in imgs]
    tiles = [t.resize((max(1, int(t.width * th / t.height)), th)) for t in tiles]
    sheet = Image.new("RGBA", (sum(t.width for t in tiles) + 8 * len(tiles), th + 20), (24, 24, 30, 255))
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet)
    x = 4
    for f, t in zip(imgs, tiles):
        sheet.paste(t, (x, 0), t)
        d.text((x, th + 2), f.stem, fill=(255, 220, 60))
        x += t.width + 8
    sheet.convert("RGB").save(cands / f"review_{otype}.png")
    print("sheet:", cands / f"review_{otype}.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--type", required=True, choices=sorted(PROMPTS))
    ap.add_argument("--count", type=int, default=4)
    ap.add_argument("--seed", type=int, default=9100)
    ap.add_argument("--init", type=Path, default=None,
                    help="img2img init image (e.g. the current in-game sprite)")
    ap.add_argument("--denoise", type=float, default=0.55)
    args = ap.parse_args()

    subject, w, h = PROMPTS[args.type]
    pos = f"{subject}, {STYLE}"
    init_name = upload(args.init) if args.init else ""
    ids = []
    for i in range(args.count):
        # in img2img mode, sweep denoise around the base so one batch shows
        # the subtle-to-bold restyle range side by side
        dn = min(0.75, args.denoise + 0.07 * i) if init_name else 1.0
        ids.append(queue(graph(pos, w, h, args.seed + i,
                                f"np_obs/{args.type}_{chr(97 + i)}", init_name, dn)))
    print(f"queued {len(ids)} jobs for {args.type}")
    raws = wait_and_fetch(ids)

    cands = GAME / "assets" / "sprites" / "obstacles" / "_candidates"
    raw_dir = cands / "raw"
    raw_dir.mkdir(parents=True, exist_ok=True)
    # save raws FIRST — a cutout failure must not cost the generations
    for i, im in enumerate(raws):
        im.save(raw_dir / f"raw_{args.type}_{chr(97 + i)}.png")
    for i, im in enumerate(raws):
        out = cutout(im)
        p = cands / f"gen_{args.type}_{chr(97 + i)}.png"
        out.save(p)
        print("saved", p)
    contact(cands, args.type)


if __name__ == "__main__":
    main()
