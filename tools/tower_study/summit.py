"""Offline lofts for the single Maruyama landmark. Heights relative to Y 220.158."""
import json
from pathlib import Path

parts = []


def loft(name, base, top, w, d, face, x=0, z=0, taper=1, cut=.31, lod=2):
    """Half extents, clipped corners. Bottom ring faces down in Godot Y-up."""
    c = min(w, d) * cut
    ring = [(-w+c, -d), (w-c, -d), (w, -d+c), (w, d-c),
            (w-c, d), (-w+c, d), (-w, d-c), (-w, -d+c)]
    verts = [[x+a*s, y, z+b*s] for y, s in [(base, 1), (top, taper)] for a,b in ring]
    faces = [list(range(8)), list(range(15, 7, -1))]
    for i in range(8):
        j = (i+1) % 8
        faces.append([i, i+8, j+8, j])
    assert all(a*a+b*b < 51**2 for a,_,b in verts)
    parts.append([name, face, lod, verts, faces])


# Doggerland. Retaining walls and furnace ribs climb past the inhabited terraces.
loft('Rock shoe', -30, 32, 37.44, 37.44, 7, cut=.16)
loft('Kiln', 32, 780, 31, 31, 9, taper=.69)
for i, y in enumerate([32, 152, 272, 392, 512, 632]):
    r = 41 - i*2.45
    loft('Terrace', y, y+94, r, r, 1, taper=.88, cut=.66)
    loft('Drain', y+94, y+100, r*.9, r*.9, 8, cut=.66, lod=1)
    for j in range(1, 5):
        loft('Ledge', y+j*18, y+j*18+1.6, r-j*.82, r-j*.82, 7, cut=.66, lod=0)
for sign in [-1, 1]:
    for t in [-9, 9]:
        loft('Buttress', 22, 746, 6, 12, 7, t, sign*32, .25)
        loft('Duct', 28, 518, 10, 5, 8, sign*34, t, .38)
loft('Lower lock', 736, 822, 39, 39, 2, cut=.67, taper=.82)

# Manifold. Two inhabited blades and staggered horizontal exchange halls.
for sign in [-1, 1]:
    x = sign*23
    loft('Spine', 822, 2250, 11, 24, 9, x)
    for k in [-1, 1]:
        loft('Rail', 815, 2262, 3, 4, 8, x+sign*6, k*24, lod=1)
    for i in range(8):
        y = 834 + i*172
        loft('Ward', y, y+138, 12, 30 if i%2 else 26, 1, x, sign*3)
        for j in range(3):
            loft('Service floor', y+32+j*39, y+35+j*39, 12.6, 29, 7, x, sign*3, lod=0)
for i,y in enumerate([926, 1230, 1650, 1986, 2216]):
    loft('Concourse', y, y+46, 39, 26, 11, z=(-1)**i*6, cut=.52)
    loft('Truss', y-22, y, 33, 19, 2, taper=1.15)
    loft('Roof', y+46, y+53, 40, 27, 7, z=(-1)**i*6, cut=.53, lod=1)

# Glare. Reversed shoulders, quiet axial lantern and stepped needle.
loft('Upper lock', 2262, 2410, 35, 30, 7, taper=.72)
loft('Lantern', 2410, 3360, 24, 22, 10, taper=.61)
for sign in [-1, 1]:
    for side in [-1, 1]:
        loft('Fin', 2360, 3130, 8, 8, 7, sign*19, side*15, .25)
        loft('Gilt', 2390, 3100, 1.6, 2, 8, sign*19, side*19, .35, lod=1)
for y,r in [(2520,30), (2860,26), (3110,22)]:
    loft('Chalice', y, y+74, r, r, 9, taper=1.21, cut=.72)
    loft('Gallery', y+74, y+101, r*1.25, r*1.25, 11, cut=.72)
    for j in range(4):
        loft('Eave', y+75+j*7, y+76+j*7, r*1.3, r*1.3, 8, cut=.72, lod=0)
for y,r in [(3320,20), (3390,15), (3460,11), (3530,8)]:
    loft('Diadem', y, y+70, r, r, 1, taper=.78)
loft('Needle', 3600, 3700, 6, 6, 8, taper=.19)
Path('.godot/tower_faces.tmp').write_text(json.dumps({'twr_72x72_h3700_rock': parts}))
