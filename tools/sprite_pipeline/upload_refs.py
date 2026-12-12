import urllib.request, os, uuid, mimetypes

SERVER = "http://127.0.0.1:8199"
BASE = r"F:\J Hayes\AI\NeonPossum\assets\sprites\Good Guys"

# character folder -> reference filename
REFS = {
    "Lumen": "1782277317139.png",
    "Zoe":   "download (85).jpeg",
    "Vibe":  "download (84).jpeg",
    "Echo":  "download (27).jpeg",
    "Pixel": "download (100).jpeg",
    "Jinx":  "download (33).jpeg",
    "Sable": "download (99).jpeg",
    "Cira":  "download.jpeg",
    "Nova":  "download (92).jpeg",
    "Rix":   "download (88).jpeg",
    "Kane":  "download (87).jpeg",
}

def upload(path, name):
    with open(path, "rb") as f:
        data = f.read()
    boundary = uuid.uuid4().hex
    ctype = mimetypes.guess_type(name)[0] or "image/png"
    body = b""
    body += ("--%s\r\n" % boundary).encode()
    body += ('Content-Disposition: form-data; name="image"; filename="%s"\r\n' % name).encode()
    body += ("Content-Type: %s\r\n\r\n" % ctype).encode()
    body += data + b"\r\n"
    body += ("--%s\r\n" % boundary).encode()
    body += b'Content-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n'
    body += ("--%s--\r\n" % boundary).encode()
    req = urllib.request.Request(SERVER + "/upload/image", data=body,
        headers={"Content-Type": "multipart/form-data; boundary=%s" % boundary})
    r = urllib.request.urlopen(req, timeout=30).read()
    return name

for folder, fname in REFS.items():
    p = os.path.join(BASE, folder, fname)
    if not os.path.exists(p):
        print("MISSING:", folder, fname)
        continue
    up_name = "ref_%s_%s" % (folder, fname)
    upload(p, up_name)
    print("uploaded:", up_name)
