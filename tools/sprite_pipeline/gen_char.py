import json, urllib.request, sys

SERVER = "http://127.0.0.1:8199"
CKPT = "SD15\\TOON\\samaritan3dCartoon_samaritan3dCartoonV3 SD1.safetensors"

# Winning recipe B: clean background + strong identity
WEIGHT = 0.55
WTYPE = "linear"
END_AT = 0.6

NEG = ("detailed background, bokeh, neon lights, colorful background, city, street, buildings, scenery, "
       "ground, floor, shadow, creature, animal, monster, pet, plant, grass, flowers, rocks, "
       "mech, robot, machine, weapon, sword, gun, staff, candle, spikes, crystals, objects, props, "
       "clutter, debris, pedestal, statue base, diorama, "
       "photo, realistic, multiple characters, two people, duplicate, extra limbs, extra arms, "
       "extra fingers, deformed hands, bad anatomy, nude, naked, bikini, underwear, watermark, text, "
       "signature, blurry, lowres, cropped head, out of frame")

POSES = [
    ("run_01", "running to the right, side profile view, right knee raised high, left leg pushing back, arms swinging in run cycle, dynamic motion"),
    ("run_02", "running to the right, side profile view, legs passing under body mid-stride, arms swinging, dynamic motion"),
    ("run_03", "running to the right, side profile view, left knee raised high, right leg extended back, full sprint, dynamic motion"),
    ("run_04", "running to the right, side profile view, pushing off back foot, both legs nearly extended, leaping stride, dynamic motion"),
    ("jump",   "jumping upward, side view, knees tucked up to chest, both arms raised up, airborne leap, dynamic"),
    ("slide",  "sliding low along the ground, side view, body crouched low, one leg extended forward, baseball slide pose, dynamic"),
    ("death_face", "tripping and falling forward, side view, arms flailing out, mouth open surprised expression, off balance"),
    ("death_butt", "fallen over upside down, legs up in the air, sitting on the ground comically, dazed expression, cartoon tumble"),
]

def graph(ident, pose_desc, out_folder, pose_name, ref, seed):
    pos = (ident + ", full body, full body visible, head to toe, centered, " + pose_desc +
           ", ((isolated on plain white background)), ((solid white background)), no background, "
           "sticker, 3d render, pixar style, soft lighting, high detail, best quality")
    return {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "IPAdapterUnifiedLoader", "inputs": {"model": ["1",0], "preset": "PLUS (high strength)"}},
        "3": {"class_type": "LoadImage", "inputs": {"image": ref}},
        "4": {"class_type": "IPAdapterAdvanced", "inputs": {"model": ["2",0], "ipadapter": ["2",1], "image": ["3",0],
              "weight": WEIGHT, "weight_type": WTYPE, "combine_embeds": "concat", "start_at": 0.0, "end_at": END_AT, "embeds_scaling": "K+V"}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1",1], "text": pos}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1",1], "text": NEG}},
        "7": {"class_type": "EmptyLatentImage", "inputs": {"width": 512, "height": 768, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["4",0], "positive": ["5",0], "negative": ["6",0],
              "latent_image": ["7",0], "seed": seed, "steps": 30, "cfg": 7.0, "sampler_name": "dpmpp_2m", "scheduler": "karras", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8",0], "vae": ["1",2]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9",0], "filename_prefix": "%s/%s_" % (out_folder, pose_name)}},
    }

def queue(g):
    data = json.dumps({"prompt": g}).encode()
    req = urllib.request.Request(SERVER+"/prompt", data=data, headers={"Content-Type":"application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())

def run(ident, out_folder, ref, seeds=4, base_seed=2000):
    n = 0
    for name, desc in POSES:
        for i in range(seeds):
            queue(graph(ident, desc, out_folder, name, ref, base_seed + n))
            n += 1
    print("queued %d for %s" % (n, out_folder))

if __name__ == "__main__":
    # args: ident | out_folder | ref | seeds | base_seed
    ident = sys.argv[1]; out = sys.argv[2]; ref = sys.argv[3]
    seeds = int(sys.argv[4]) if len(sys.argv) > 4 else 4
    base = int(sys.argv[5]) if len(sys.argv) > 5 else 2000
    run(ident, out, ref, seeds, base)
