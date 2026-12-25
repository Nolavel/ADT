#!/usr/bin/env python3
"""Every sound that is asked for by name is in the bank, and every record is asked for. What
is said is what is written: tools/sound_kit/voice_lines.py, data/voice_bank.tres and
assets/voices/ hold the same lines.

A name the bank does not have is silence, by design (docs/architecture/sound.md): most events
make no noise. So a slip of the pen is silence as well, and nobody would ever hear of it.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CALL = re.compile(r'\b(?:SoundSystems\.play(?:_at)?|heard\.hum|SoundSystems\.get_def|Hum\.new|Speaker\.new)\(([^\n]*(?:\n[^\n]*)?)')
NAME = re.compile(r'&"(\w+)"')


## A line, or the first part of the names of several, asked for in so many words.
SAY = re.compile(r'\b(?:pick_line|_report)\("(\w+)"\)|\bget_line\(&"(\w+)"\)')
VOICE = re.compile(r'id = &"(\w+)"\nspeaker = "([^"]*)"\ntext = "([^"]*)"')


def check_voices() -> list[str]:
    sys.path.insert(0, str(ROOT / "tools/sound_kit"))
    sys.dont_write_bytecode = True
    from voice_lines import SAID, SPEAKERS_SAID
    bank = (ROOT / "data/voice_bank.tres").read_text(encoding="utf-8")
    recorded = {name: (who, text) for name, who, text in VOICE.findall(bank)}
    written = {name: (SPEAKERS_SAID[who], text.split("|")[0].replace('"', "'")) for name, (who, text) in SAID.items()}
    wrong = ["'%s' is written and not in the voice bank" % name for name in sorted(written.keys() - recorded.keys())]
    wrong += ["'%s' is in the voice bank and nobody has written it" % name for name in sorted(recorded.keys() - written.keys())]
    wrong += ["'%s' says one thing and is written as another: make_voices.py again" % name
            for name in sorted(written.keys() & recorded.keys()) if written[name] != recorded[name]]
    files = {path.stem for path in (ROOT / "assets/voices").rglob("*.ogg")}
    wrong += ["'%s' has no record" % name for name in sorted(written.keys() - files)]
    wrong += ["%s.ogg is said by nobody" % name for name in sorted(files - written.keys())]
    for script in ROOT.rglob("*.gd"):
        if script.relative_to(ROOT).parts[0] in (".godot", "addons"):
            continue
        for names in SAY.findall(script.read_text(encoding="utf-8")):
            name = names[0] or names[1]
            if name not in written and name + "_0" not in written:
                wrong.append("%s wants '%s' said, which nobody has written" % (script.relative_to(ROOT), name))
    return wrong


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
    wrong += check_voices()
    print("\n".join(wrong) if wrong else "%d sounds, %d records, every name known" % (len(known), len(records)))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
