#!/usr/bin/env python3
"""The looks of the three strata as 16^3 .cube tables (docs/three_strata_plan.md).

    python3 tools/lut_kit/make_strata_luts.py

One look for the day and one for the night of each, so that a glance says how high one is. They are laid over the
finished picture (sRGB, after the tonemapper): colours of shadows and lights, contrast, saturation. The light itself is
in data/environment/lighting_*.tres.
"""
import os

import numpy as np

SIZE = 16
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/luts")
LUMA = np.array([0.2126, 0.7152, 0.0722])

# name: title, saturation, contrast round .38, gamma (more is brighter), what shadows get added, what lights are multiplied by
LOOKS = {
    # What comes through a lid of soot: no white, no black, everything a little brown.
    "doggerland_day": ("Doggerland Day (Under the Lid)", 0.62, 0.94, 1.00, (0.034, 0.028, 0.016), (0.98, 0.91, 0.74)),
    "doggerland_night": ("Doggerland Night (Sodium)", 0.78, 1.04, 1.06, (0.020, 0.011, 0.004), (1.10, 0.90, 0.60)),
    # A working day: steel in the shadows, lamps and paint in the lights.
    "manifold_day": ("Manifold Day (Steel and Amber)", 1.14, 1.14, 1.02, (0.000, 0.012, 0.022), (1.00, 0.995, 0.965)),
    "manifold_night": ("Manifold Night (Second Shift)", 1.16, 1.12, 1.08, (0.018, 0.004, 0.034), (1.05, 0.97, 0.96)),
    # Clean: nothing is really dark, and white is white.
    "glare_day": ("Glare Day (White)", 1.02, 1.20, 1.00, (0.012, 0.018, 0.032), (1.04, 1.02, 0.99)),
    "glare_night": ("Glare Night (Moon on White)", 0.66, 1.00, 1.22, (0.012, 0.018, 0.034), (0.96, 1.03, 1.16)),
}


def grade(rgb, saturation, contrast, gamma, shadows, lights):
    grey = (rgb @ LUMA)[:, None]
    c = np.clip(grey + (rgb - grey) * saturation, 0, 1) ** (1 / gamma)
    c = np.clip(0.38 + (c - 0.38) * contrast, 0, 1)
    dark = (1 - np.clip(grey, 0, 1)) ** 3
    return np.clip(c * (dark + (1 - dark) * np.array(lights)) + dark * np.array(shadows), 0, 1)


def main():
    step = np.linspace(0, 1, SIZE)
    b, g, r = np.meshgrid(step, step, step, indexing="ij")
    table = np.stack([r.ravel(), g.ravel(), b.ravel()], 1)
    for name, (title, *look) in LOOKS.items():
        with open(os.path.join(OUT, name + ".cube"), "w") as f:
            f.write('TITLE "ADT %s"\nLUT_3D_SIZE %d\nDOMAIN_MIN 0.0 0.0 0.0\nDOMAIN_MAX 1.0 1.0 1.0\n' % (title, SIZE))
            f.writelines("%.6f %.6f %.6f\n" % tuple(c) for c in grade(table, *look))
        print(name)


if __name__ == "__main__":
    main()
