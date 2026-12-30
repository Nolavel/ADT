"""Bring dock_probe.gd's local collision triangles into the parked take."""
import json
from mathutils.bvhtree import BVHTree
import numpy as np


class Landing:
    def __init__(self, name, item, parts, gap=4.40):
        # Pose the coupe looking back along the line. Port faces the pier.
        # Set the hover height relative to the ray hit, not the stop origin.
        self.name = name
        self.level = item['level']
        self.gate_hits = set()
        self.misses = set()
        self.obstructions = set()
        self.plants = 0
        self.nearest = float('inf')
        sections = {'solid':[], 'gates':[]}
        for kind, data in item['items']:
            xyz = np.asarray(data).reshape(-1,3)
            sections[kind].extend(xyz[:,[0,2,1]] * [-1,1,1] + [-gap,0,-.30-item['offset']])
        self.tests = []
        for kind, points in sections.items():
            if not points:
                continue
            triangles = np.arange(len(points)).reshape(-1,3).tolist()
            fixture = BVHTree.FromPolygons(points, triangles, all_triangles=True)
            if kind == 'solid':
                self.dock = fixture
            # A static part never changes relative to a parked berth.
            for i,_ in parts[None].tree.overlap(fixture):
                if kind == 'solid':
                    self.obstructions.add((parts[None].names[i],0))
            self.tests.append((kind,fixture,np.asarray(points),triangles))

    def sample(self, frame, skin, soles, moving):
        for kind,fixture,points,triangles in self.tests:
            if fixture.overlap(skin):
                if kind == 'gates':
                    self.gate_hits.add(frame)
                else:
                    self.obstructions.add(('driver',frame))
            if kind == 'solid':
                for part in moving:
                    for i,_ in part.overlap(points,triangles):
                        self.obstructions.add((part.names[i],frame))
        # Check every near-floor sole vertex, including the toe at heel lift.
        # A plane under the car would mask a missed edge here.
        for x,y,z in soles:
            if z > -.288:
                continue
            hit = self.dock.ray_cast((x,y,-.27),(0,0,-1),.06)[0]
            if hit is None or abs(hit.z+.30)>.002:
                self.misses.add(frame)
            else:
                self.plants += 1
                self.nearest = min(self.nearest,z-hit.z)

    def report(self):
        print(self.name, 'floor', round(self.level,4), 'supported samples', self.plants,
              'missed frames', sorted(self.misses), 'min z mm',round(1000*self.nearest,2),
              'obstructions', sorted(self.obstructions)[:8], 'closed gate overlaps', len(self.gate_hits))
        assert not self.obstructions and not self.misses and self.plants and self.nearest>=-.001
        if len(self.tests)>1:
            # Positive control. A departure through a closed barrier must fail.
            assert min(self.gate_hits)<100 and max(self.gate_hits)>320


def load_stops(path, parts):
    sites = json.loads(path.read_text())
    assert set(sites)=={'B1_DryDock7','B2_OpenBay3','B3_MaruyamaSouth3'}
    return [Landing(name,item,parts) for name,item in sites.items()]
