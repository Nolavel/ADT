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
    if base < 2680:
        assert all(a*a+b*b < 51**2 for a,_,b in verts)
    elif base < 3100:
        assert all(abs(a) <= 88 and abs(b) <= 80 for a,_,b in verts)
    else:
        assert all(abs(a) <= 248 and abs(b) <= 192 for a,_,b in verts)
    # Reserve the weathered finishes for Glare, in both streaming rings.
    if base >= 2680:
        face = {7: 12, 8: 13, 9: 14}.get(face, face)
    parts.append([name, face, lod, verts, faces])


def service_bay(x, side, number):
    """Viewer-relative metres. Decorative equipment stays out of the collision hull."""
    def box(label, u, y, z, width, height, depth, finish):
        a, b, c = x+side*u, 3362+y, side*(156+z)
        verts = [[a+i*width/2, b+j*height/2, c+k*depth/2]
                 for j in (-1, 1) for i,k in ((-1,-1),(1,-1),(1,1),(-1,1))]
        faces = [[0,1,2,3], [7,6,5,4]]
        for i in range(4):
            n = (i+1) % 4
            faces.append([i, i+4, n+4, n])
        parts.append([label, finish, 0, verts, faces, False])

    # Two independently sized air returns on the equipment side.
    hand = 1 if number in (1, 4) else -1
    # Recessed threshold insert and two separately replaceable kick plates.
    box('Tread', 0, .018, 1.88, 3.55, .036, 3.3, 19)
    for s in (-1, 1):
        box('Kick plate', s*.78, .285, .256, 1.47, .32, .036, 20)
        box('Grip', s*.17, 1.13, .29, .055, .44, .12, 20)
        for dx in (-.64, .64):
            box('Stud', s*.78+dx, .37, .287, .048, .048, .03, 20)
    for u, count in [(4.15, 9), (6.05, 6)]:
        box('Intake', hand*u, 1.77, .07, 1.75, 1.92, .2, 14)
        box('Drain stain', hand*u, .414, .013, 1.68, .804, .034, 22)
        box('Drip rail', hand*u, .825, .155, 1.83, .09, .22, 20)
        for dx in (-.835, .835):
            box('Retainer', hand*u+dx, 1.77, .185, .083, 1.86, .073, 20)
            for y in (.94, 2.59):
                box('Bolt', hand*u+dx, y, .239, .056, .056, .041, 20)
        for i in range(count):
            box('Slat', hand*u, .99+i*1.58/(count-1), .195, 1.59, .084, .15,
                21 if number == 1 and count == 9 and i == 3 else 20)
    for i in range(3):
        u = hand*(2.32+i*.19)
        finish = 13 if i == 1 else 12
        box('Riser', u, 1.53+i*.08, .14, .104, 3.06+i*.16, .115, finish)
        box('Feed', (u+hand*7.2)/2, 3.06+i*.16, .14, 7.29-abs(u), .107, .115, finish)
    for y in (.35, 1.42, 2.72):
        box('Clamp', hand*2.51, y, .205, .68, .08, .125, 14)
    box('Junction', hand*2.51, 1.93, .19, .78, .74, .32, 14)
    # The repaired intake and its cabinet share a batch of replacement paint.
    box('Access cover', hand*2.51, 1.93, .359, .72, .675, .028, 21 if number == 1 else 20)
    for dx in (-.293, .293):
        for y in (1.66, 2.2):
            box('Fastener', hand*2.51+dx, y, .385, .054, .054, .034, 20)
    box('Latch', hand*2.73, 1.9, .401, .078, .19, .09, 20)
    box('Inspection tag', hand*2.41, 1.81, .381, .235, .104, .022, 17)
    box('Pilot', hand*2.51, 2.11, .39, .25, .055, .04, 16)
    for s in [-1, 1]:
        box('Door jamb', s*1.72, 1.65, .16, .16, 3.3, .38, 12)
        box('Warning', s*1.72, 1.2, .36, .145, .28, .04, 17)
        box('Canopy brace', s*6.9, 3.37, 2.05, .18, .46, 4.25, 12)
    box('Work light', 0, 3.48, 1.87, 3.6, .22, .46, 14)
    box('Diffuser', 0, 3.35, 1.87, 3.42, .055, .36, 16)
    # Recessed, two-digit block stencil. Orient outward on both sides.
    centre = -hand*4.35
    box('Plate', centre, 1.91, .08, 2.73, 2.48, .20, 14)
    box('Band', centre, .91, .195, 2.48, .12, .05, 17)
    segments = [(0,.74),(.41,.37),(.41,-.37),(0,-.74),(-.41,-.37),(-.41,.37),(0,0)]
    glyphs = ['012345','12','01643','01623','5612']
    for offset, digit in [(-.57,0),(.57,number)]:
        for index in glyphs[digit]:
            dx,dy = segments[int(index)]
            w,h = (.81,.144) if dx == 0 else (.144,.72)
            box('Stencil', centre+offset+dx, 2.04+dy, .196, w, h, .045, 18)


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

# Glare. Load paths widen after the spiral, then clear the neighbouring roofs.
# Preserve the narrow neck through the pedestrian plates at world Y 2699.
loft('Upper lock', 2262, 2410, 35, 30, 7, taper=.72)
loft('Neck', 2410, 2520, 24, 22, 10, taper=.95)
for sign in [-1, 1]:
    for side in [-1, 1]:
        loft('Fin', 2360, 2520, 8, 8, 7, sign*19, side*15, .84)
loft('Shoulder', 2520, 2680, 28, 25, 9, taper=1.4, cut=.42)
loft('Flared base', 2680, 2940, 39, 34, 7, taper=2)
loft('Archives', 2940, 3100, 76, 66, 1)
for y in range(2950, 3100, 32):
    loft('Brise soleil', y, y+6, 84, 72, 9, lod=1)
for sign in [-1, 1]:
    for side in [-1, 1]:
        loft('Bearing', 2840, 3100, 17, 14, 8, sign*53, side*46, 2)

# A continuous haunch, stepped shadow joints and a deep inhabited cornice.
loft('Haunch', 3100, 3270, 88, 72, 7, taper=2.48, cut=.48)
for i in range(1, 6):
    y = 3100+i*27
    r = 88*(1+1.48*(i*27+7)/170)
    loft('Reveal', y, y+7, r+5, r*.82+4, 9, cut=.48, lod=1)
loft('Soffit', 3270, 3292, 244, 188, 9, cut=.49)
loft('Exchange', 3292, 3350, 229, 174, 1, cut=.45)
loft('Coping', 3350, 3362, 248, 192, 8, cut=.48)
for sign in [-1, 1]:
    for x in range(-140, 141, 20):
        loft('Fin', 3292, 3350, 2, 9, 7, x, sign*177, lod=0)
    for z in range(-80, 81, 20):
        loft('Fin', 3292, 3350, 9, 2, 7, sign*232, z, lod=0)

# A monumental open court between paired chancelleries, bridged at the roof.
for sign in [-1, 1]:
    for i in range(4):
        y = 3362 + i*60
        x = sign*(126-i*11)
        w, d = 91-i*11, 152-i*16
        loft('Chancery', y, y+48, w, d, 7, x, taper=.9, cut=.48)
        loft('Recess', y+48, y+60, w*.86, d*.86, 11, x, cut=.4)
        for side in [-1, 1]:
            for j in range(-2, 3):
                loft('Flute', y, y+45, 2, 5, 8, x+j*w*.22, side*(d-5), lod=0)
    loft('Portal jamb', 3362, 3602, 6, 99, 9, sign*36)
    loft('Inner blade', 3362, 3602, 2, 3, 8, sign*31, 94, lod=1)
    # Maintenance access at terrace level. Keep the central flight path open.
    for side in [-1, 1]:
        x = sign*126
        service_bay(x, side, 1 + int(sign < 0) + 2*int(side < 0))
        loft('Service vestibule', 3362, 3367, 8, 3, 14, x, side*153, lod=1)
        loft('Sliding doors', 3362, 3365.2, 1.65, .24, 15, x, side*156, lod=1)
        loft('Canopy', 3365.6, 3366.1, 9, 5, 13, x, side*156, lod=1)
        for j in [-1, 1]:
            loft('Guard rail', 3362.9, 3363.1, 6, .09, 13, x+j*9, side*165, lod=0)
            for dx in range(-6, 7, 3):
                loft('Stanchion', 3362, 3363, .095, .095, 14, x+j*9+dx, side*165, lod=0)
    # Deep maintenance ledges and shadow gaps across the exposed side returns.
    for i in range(4):
        y = 3362 + i*60
        for j in [1, 2, 3]:
            outer = 217 - i*22 - j*(91-i*11)*.025
            loft('Maintenance ledge', y+j*12, y+j*12+1.4, 3, 76-i*9,
                 14, sign*outer, lod=1)
loft('Lintel', 3602, 3630, 157, 106, 9)
loft('Upper council', 3630, 3656, 132, 89, 1)
loft('Parapet', 3656, 3665, 142, 96, 8)
loft('Cella', 3665, 3700, 89, 56, 7, taper=.74)
Path('.godot/tower_faces.tmp').write_text(json.dumps({'twr_72x72_h3700_rock': parts}))
