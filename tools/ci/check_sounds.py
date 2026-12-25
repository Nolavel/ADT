#!/usr/bin/env python3
"""Every sound that is asked for by name is in the bank, and every record is asked for.

A name the bank does not have is silence, by design (docs/architecture/sound.md): most events
make no noise. So a slip of the pen is silence as well, and nobody would ever hear of it.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CALL = re.compile(r'\b(?:SoundSystems\.play(?:_at)?|heard\.hum|SoundSystems\.get_def|Hum\.new)\(([^\n]*(?:\n[^\n]*)?)')
NAME = re.compile(r'&"(\w+)"')


def main() -> int:
    bank = (ROOT / "data/sound_bank.tres").read_text(encoding="utf-8")
    known = set(re.findall(r'^id = &"(\w+)"', bank, re.M))
    used = set(re.findall(r'path="res://(assets/sounds/[^"]+)"', bank))
    wrong = []
    for script in ROOT.rglob("*.gd"):
        where = script.relative_to(ROOT)
        if where.parts[0] in (".godot", "addons"):
            continue
        for call in CALL.findall(script.read_text(encoding="utf-8")):
            ## Up to the place it happens at: a name after that is something else's.
            head = call.split("\n")[0] if "&\"" in call.split("\n")[0] else call
            wrong += ["%s asks for '%s', which the bank does not have" % (where, name)
                    for name in NAME.findall(head) if name not in known]
    records = {str(path.relative_to(ROOT)) for path in (ROOT / "assets/sounds").rglob("*")
            if path.suffix in (".wav", ".ogg")}
    wrong += ["%s is in the bank and not on the disk" % path for path in sorted(used - records)]
    wrong += ["%s is on the disk and not in the bank" % path for path in sorted(records - used)]
    for folder in ("ride", "inside", "people", "city"):
        for sidecar in (ROOT / "assets/sounds" / folder).glob("*.ogg.import"):
            is_loop = not re.search(r"_\d+\.|tube_", sidecar.name)
            if is_loop and "loop=true" not in sidecar.read_text(encoding="utf-8"):
                wrong.append("%s hums and does not loop" % sidecar.relative_to(ROOT))
    print("\n".join(wrong) if wrong else "%d sounds, %d records, every name known" % (len(known), len(records)))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
