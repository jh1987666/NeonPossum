import gen_char

# (out_folder, ref_uploaded_name, identity_prompt)
ROSTER = [
    ("LUMEN", "ref_Lumen_1782277317139.png",
     "1girl, solo, green skin goblin girl, long messy purple hair, large pointed ears, purple eyes, grey graphic tank top, grey shorts, brown combat boots"),
    ("ZOE", "ref_Zoe_download (85).jpeg",
     "1girl, solo, small cute green skin goblin girl, messy pink and purple hair, huge pointed ears, big amber eyes, oversized black hoodie worn as a dress, hood up"),
    ("VIBE", "ref_Vibe_download (84).jpeg",
     "1girl, solo, green skin goblin girl, magenta and purple twintails hair, pointed ears, purple eyes, freckles, black crop top, black shorts, brown boots"),
    ("ECHO", "ref_Echo_download (27).jpeg",
     "1girl, solo, green skin goblin girl, purple and pink twintails hair, pointed ears, purple eyes, freckles, teal tank top, dark leggings, brown boots"),
    ("PIXEL", "ref_Pixel_download (100).jpeg",
     "1girl, solo, green skin goblin girl, purple twintails hair, pointed ears, purple eyes, purple lips, freckles, black tank top, denim shorts, brown boots"),
    ("JINX", "ref_Jinx_download (33).jpeg",
     "1girl, solo, green skin goblin girl, purple and magenta hair in a side braid, pointed ears, purple eyes, freckles, black tank top, dark shorts, tall brown boots"),
    ("SABLE", "ref_Sable_download (99).jpeg",
     "1girl, solo, green skin goblin girl, purple twintails with pink streaks, pointed ears, purple eyes, freckles, dark grey crop top, black shorts, brown boots"),
    ("CIRA", "ref_Cira_download.jpeg",
     "1girl, solo, green skin goblin girl, purple and pink hair, very large pointed ears, yellow green eyes, black choker, green tank top, shorts, brown lace-up boots"),
    ("NOVA", "ref_Nova_download (92).jpeg",
     "1girl, solo, small cute green skin goblin girl, big fluffy pink and purple hair, huge pointed ears, big amber eyes, pink tank dress, pink boots"),
    ("RIX", "ref_Rix_download (88).jpeg",
     "1boy, solo, green skin goblin boy, spiky pink and purple hair, pointed ears, amber eyes, brown leather vest, green cargo pants, brown boots, scrappy"),
    ("KANE", "ref_Kane_download (87).jpeg",
     "1boy, solo, green skin goblin boy, long pink and blue hair, pointed ears, amber eyes, purple leather jacket, yellow shirt, brown pants, rugged"),
]

base = 5000
for folder, ref, ident in ROSTER:
    gen_char.run(ident, folder, ref, seeds=4, base_seed=base)
    base += 1000
print("ALL ROSTER QUEUED")
