"""Sort John's 2026-07-11 2am Aerisita session into game voice pools.

COPY-ONLY from _candidates/voice_zee/auditions/I DID DEEZE/ into
assets/audio/voice/zee/<category>_<nn>.mp3. Mapping was built from
faster-whisper transcripts of every take (see CLAUDE.md).

Categories match Sfx.play_voice() hooks: start, combo, boss, boss_taunt,
death, revive, powerup, gem, near_miss, shop, flavor, easter (long clips,
menu idle only).
"""
import shutil
from pathlib import Path

SRC = Path(r"F:\J Hayes\AI\NeonPossum\_candidates\voice_zee\auditions\I DID DEEZE")
DST = Path(r"F:\J Hayes\AI\NeonPossum\assets\audio\voice\zee")

# timestamp fragment -> (category, note)
# v2 mapping per John's gameplay notes 2026-07-11 ("there needs to be logic
# behind when they're used"): powerup lines split per gate type, win lines
# to boss_win, refs placed where the joke lands.
MAP = {
    "02_01_59": ("start", "Let's go!"),
    "02_02_17": ("start", "Time to run!"),
    "02_02_42": ("start", "On your left!"),
    "02_35_27": ("start", "Hey y'all, watch this (about to do something stupid)"),

    "02_03_05": ("combo", "Nailed it!"),
    "02_03_20": ("combo", "Come on!"),
    "02_03_40": ("combo", "Keep coming!"),
    "02_03_54": ("combo", "Keep going!"),
    "02_17_18": ("combo", "Nailed it, and your mom!"),
    "02_33_01": ("combo", "YEET!"),
    "02_43_50": ("combo", "Swing!"),
    "02_40_20": ("combo", "Your mama!"),

    "02_04_20": ("boss", "Oh, hell no!"),
    "02_04_39": ("boss", "Really?"),
    "02_29_43": ("boss", "You wanna fight?"),
    "02_32_45": ("boss", "You wanna go night night? (Kevin Hart)"),
    "02_19_18": ("boss", "come at you like a spider monkey (Talladega)"),
    "02_22_17": ("boss", "If you ain't first, you're last. (Talladega)"),

    "02_44_15": ("boss_taunt", "SHUT UP!"),
    "02_44_24": ("boss_taunt", "You talk too much."),
    "02_43_12": ("boss_taunt", "You will never get this! (Borat)"),
    "02_44_41": ("boss_taunt", "do that thing I like / shut up"),

    "02_35_43": ("boss_win", "Pow! Right in the kisser! (win moments)"),
    "02_38_24": ("boss_win", "King Kong ain't got nothin on me! (Malibu's Most Wanted)"),

    "02_06_19": ("death", "Uh (grunt)"),
    "02_06_23": ("death", "Oh (grunt)"),
    "02_08_54": ("death", "NOT AGAIN!"),
    "02_11_45": ("death", "I meant to do that. (sarcasm, falls)"),
    "02_39_17": ("death", "See, what had happened was..."),
    "02_32_10": ("death", "Help me Tom Cruise! Help me Oprah Winfrey! (Talladega)"),
    "02_43_59": ("death", "Swing and a miss!"),
    "02_14_34": ("death", "At least I can sleep when I'm dead."),

    "02_09_04": ("revive", "One more shot!"),
    "02_09_22": ("revive", "Not done yet!"),
    "02_09_43": ("revive", "I ain't done yet!"),
    "02_24_08": ("revive", "carrying on an old family tradition (Hank Jr)"),

    # generic powerups — any gate without a dedicated pool
    "02_09_55": ("powerup", "Yes!"),
    "02_13_53": ("powerup", "Oh, piece of candy! (Family Guy — 'almost every other powerup')"),
    "02_40_56": ("powerup", "Very nice. (Borat)"),
    "02_41_07": ("powerup", "wa wa wee wa! (Borat)"),
    "02_43_31": ("powerup", "Drop 'em out! (Wheeler Walker Jr — works for powerups)"),

    # gate-specific powerup pools (filename prefix must match gate id)
    "02_10_55": ("powerup_magnet", "Magnet! Nice! — MAGNET ONLY"),
    "02_10_26": ("powerup_speed", "Raise Hell, Praise Dale! (Earnhardt)"),
    "03_22_00": ("powerup_speed", "Raise Hail Praise Dale (alt take)"),
    "02_13_22": ("powerup_speed", "Life in the fast lane. Uh-huh. (Eagles)"),
    "02_16_40": ("powerup_speed", "zoom zoom zoom boom boom (shake yer rump)"),
    "02_10_07": ("powerup_hoverbike", "Hell yeah, brother! (biker mockery)"),

    "02_36_17": ("gem", "I need a dollar!"),
    "02_12_20": ("gem", "More!"),
    "02_36_50": ("gem", "I'ma need bout tree fiddy! (Loch Ness)"),
    "02_48_03": ("gem", "These nuts!"),

    "02_45_29": ("near_miss", "as if. (Clueless dismissal of a dodge)"),
    "02_45_20": ("near_miss", "Hang on, I don't care."),

    "02_15_14": ("shop", "Buy it! Spend your money! (shop only, occasional)"),

    "02_12_10": ("flavor", "Tell your dad I said hi."),
    "02_12_43": ("flavor", "Who? Me? Couldn't be. (cookie jar)"),
    "02_21_18": ("flavor", "First of all, he was my third cousin."),
    "02_35_56": ("flavor", "Hi, Daddy!"),
    "02_39_40": ("flavor", "Who farted?"),
    "02_40_01": ("flavor", "Who farted? Wait, that's your breath."),
    "02_14_51": ("flavor", "Eyes up here, playboy!"),
    "02_29_24": ("flavor", "Nobody puts baby in that corner!"),
    "02_14_12": ("flavor", "Look at all those chickens! (Vine)"),
    "02_29_00": ("flavor", "I got a poop. (John likes it. It stays.)"),

    # JOHN: one of these two is your accidental "mwah" kissy take — tell
    # Claude which and it gets its own moment (maybe blowing a kiss at a
    # bowled-over goblin).
    "02_40_47": ("unused", "mua take (kissy attempt, didn't land — John 7/11)"),
    "02_40_33": ("unused", "mua take sibling (benched with it — John 7/11)"),

    "02_28_36": ("easter", "Bawitdaba Zee rap (Kid Rock) — menu idle idea"),
    "02_30_29": ("easter", "infinity knives speech (Froggy Fresh) — menu idle idea"),
    "02_02_26": ("easter", "Time to run (alt take)"),
}


def main():
    DST.mkdir(parents=True, exist_ok=True)
    # destination holds only OUR generated copies — wipe for a clean re-sort
    for old in DST.glob("*.mp3"):
        old.unlink()
    for old in DST.glob("*.mp3.import"):
        old.unlink()
    counters = {}
    manifest = []
    for f in sorted(SRC.glob("*.mp3")):
        frag = next((k for k in MAP if k in f.name), None)
        if frag is None:
            print("UNMAPPED:", f.name)
            continue
        cat, note = MAP[frag]
        counters[cat] = counters.get(cat, 0) + 1
        dest = DST / f"{cat}_{counters[cat]:02d}.mp3"
        shutil.copy(f, dest)
        manifest.append(f"{dest.name}  <-  {note}")
    (DST / "_manifest.txt").write_text("\n".join(manifest), encoding="utf-8")
    print(f"copied {len(manifest)} takes into {len(counters)} pools:")
    for c, n in sorted(counters.items()):
        print(f"  {c}: {n}")


if __name__ == "__main__":
    main()
