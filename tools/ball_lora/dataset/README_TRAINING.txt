NEON POSSUM - PILL-BUG BALL LoRA DATASET
=========================================
Trigger word:  npb_pillbug

WHAT THIS IS
------------
Training images for a SUBJECT/CONCEPT LoRA that teaches the model the game's
roll/ball power-up as an ARMORED PILL-BUG (roly-poly isopod) shell -- NOT the old
"hair-wrapped goblin" look. Every caption already contains the trigger "npb_pillbug".

A concept LoRA like this STACKS with other LoRAs: load it together with a character
LoRA (e.g. ZEE) and prompt the character curled into the pill-bug ball.

CONTENTS
--------
1. ballpose_XX_YY.jpg  (118 files)  <-- THE CORE
   Individual pill-bug ball poses, auto-sliced out of the 8 reference sheets
   (clean isolated balls, no labels/grid). These carry the LoRA. Weight them most.

2. char_*.jpg          (29 files)  <-- supplementary
   Full goblin character sheets that merely CONTAIN a pill-bug roll row. They add
   ball color variety. RISK: trained whole, the LoRA also learns goblin characters.
   Crop to the roll rows or give low repeats if you see characters leaking in.

3. _source_sheets/     (8 files)
   The original whole reference sheets, for your reference. NOT meant for training
   (they have labels + checker background). Don't add them to the training set.

ABOUT "POSE / ACTION" CONTROL
-----------------------------
A separate pose LoRA is unreliable (pose is better done with ControlNet). The
dependable approach is THIS concept LoRA + descriptive prompts. The source sheets
label views (back / side / top-down / curling steps / impact); if you want a
specific roll frame, prompt e.g. "npb_pillbug, back view, rolling" or add view words
to the captions of the matching ballpose crops before training.

SUGGESTED CIVITAI SETTINGS (starting point)
-------------------------------------------
- Base model: SDXL (matches the JuggernautXL pipeline used for the characters)
- Repeats: high on ballpose_* (6-8), low on char_* (1-2)
- Epochs: 8-10, keep checkpoints, pick the cleanest ball epoch
- Captions already written (.txt next to each image)

TOTAL TRAINING IMAGES: 147 (each with a matching .txt caption)
