#!/usr/bin/env python3
"""Everything people.json is made of, into one folder.

    python3 tools/people_kit/fetch.py <sources> [look ...]

Two repositories, each at one commit, and out of them only the files that are named in
people.json: 1.5 GB, most of it pictures. With looks named only those, and the movements
in any case. Needs git, node and npm.

    <sources>/avatars   models and     Microsoft Rocketbox, MIT
    <sources>/textures  their pictures
    <sources>/moves     movements of a man and a woman
    <sources>/common    movements for both, Mesh2Motion, CC0 1.0

Then, in this order: make_moves.gd (man, woman, common), make_looks.gd, paint_looks.py,
bake_crowd_moves.gd, an import. Who made what is in docs/CREDITS.md.
"""

import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROCKETBOX = ("https://github.com/microsoft/Microsoft-Rocketbox.git", "0943055db6ec570bcef9f2c8b41c9e5467c808f9")
MESH2MOTION = ("https://github.com/scottpetrovic/mesh2motion-app.git", "342da14956893dab0d2a4687588c2ce09f423e01")
# What reads the compression of the latter.
PACKAGES = ["@gltf-transform/core@4.5.1", "@gltf-transform/extensions@4.5.1", "meshoptimizer@1.3.0"]
AVATARS = "Assets/Avatars/"
MOVES = "Assets/Animations/"
COMMON = "static/assets/human/"


class Repository:
    """A clone without its files: they come when they are asked for."""

    def __init__(self, source, folder):
        url, self.commit = source
        self.folder = folder
        if not os.path.isdir(folder):
            subprocess.run(["git", "clone", "--quiet", "--filter=blob:none", "--no-checkout", url, folder], check=True)
        listed = self._git("ls-tree", "-r", "-z", "--name-only", self.commit)
        self.files = [name for name in listed.split("\0") if name]

    def _git(self, *words):
        return subprocess.run(["git", "-C", self.folder, *words], check=True, capture_output=True, text=True).stdout

    def take(self, wanted, into):
        """`wanted`: name in here -> name in `into`."""
        missing = {a: b for a, b in wanted.items() if not os.path.exists(os.path.join(into, b))}
        names = sorted(missing)
        for i in range(0, len(names), 40):
            self._git("checkout", self.commit, "--", *(":(literal)" + name for name in names[i:i + 40]))
        for name, target in missing.items():
            target = os.path.join(into, target)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.move(os.path.join(self.folder, name), target)
        print(f"{into}: {len(wanted)} files, {len(missing)} of them new")


def main():
    sources, looks = os.path.abspath(sys.argv[1]), sys.argv[2:]
    with open(os.path.join(HERE, "people.json"), encoding="utf-8") as file:
        people = json.load(file)
    os.makedirs(sources, exist_ok=True)

    rocketbox = Repository(ROCKETBOX, os.path.join(sources, "_rocketbox"))
    models = {look["from"] for name, look in people["looks"].items() if not looks or name in looks}
    avatars, textures = {}, {}
    for model in models | set(people["frames"].values()):
        name = os.path.basename(model)
        avatars[f"{AVATARS}{model}/Export/{name}.fbx"] = name + ".fbx"
    for path in rocketbox.files:
        if path.startswith(AVATARS) and path.endswith(".tga") and "_color" in path:
            model = "/".join(path[len(AVATARS):].split("/")[:2])
            if model in models:
                textures[path] = os.path.basename(model) + "/" + os.path.basename(path)
    wanted = {name for pair in people["moves"].values() for name in pair}
    moves = {}
    for path in rocketbox.files:
        name = os.path.basename(path).removesuffix(".fbx").removesuffix(".max").replace(" ", "_")
        if path.startswith(MOVES) and path.endswith(".fbx") and name in wanted:
            moves[path] = name + ".fbx"
    rocketbox.take(avatars, os.path.join(sources, "avatars"))
    rocketbox.take(textures, os.path.join(sources, "textures"))
    rocketbox.take(moves, os.path.join(sources, "moves"))
    lost = wanted - {name.removesuffix(".fbx") for name in moves.values()}
    if lost:
        sys.exit("not there: " + ", ".join(sorted(lost)))

    mesh2motion = Repository(MESH2MOTION, os.path.join(sources, "_mesh2motion"))
    packed = {f"{COMMON}animations/{name.removesuffix('<')}.glb": f"{name.removesuffix('<')}.glb"
              for name in people["common"].values()}
    packed[COMMON + "model.glb"] = "model.glb"
    mesh2motion.take(packed, os.path.join(sources, "packed"))
    kit = os.path.join(sources, "_unpack")
    if not os.path.isdir(os.path.join(kit, "node_modules")):
        os.makedirs(kit, exist_ok=True)
        subprocess.run(["npm", "install", "--silent", "--no-audit", "--no-fund", "--ignore-scripts",
                        "--prefix", kit, *PACKAGES], check=True)
    shutil.copy(os.path.join(HERE, "unpack.mjs"), kit)
    subprocess.run(["node", os.path.join(kit, "unpack.mjs"), os.path.join(sources, "packed"),
                    os.path.join(sources, "common")], check=True)


if __name__ == "__main__":
    main()
