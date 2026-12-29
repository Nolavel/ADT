"""Matched inspection cameras for saved Ordinata studies. Do not edit either source."""
from pathlib import Path
import os
import bpy as b
from mathutils import Vector

scene = b.context.scene
out = Path(os.environ['OUT']).resolve()
out.mkdir(exist_ok=True, parents=True)
tag = Path(b.data.filepath).stem
for col in b.data.collections:
    if 'Dock ' in col.name:
        col.hide_render = True
for obj in scene.objects:
    if obj.type == 'LIGHT':
        obj.hide_render = True


def area(name, pos, aim, power, w, h, tint):
    data = b.data.lights.new(name, 'AREA')
    o = b.data.objects.new(name, data)
    scene.collection.objects.link(o)
    o.location = pos
    o.rotation_euler = (Vector(aim)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    data.shape = 'RECTANGLE'
    data.energy, data.size, data.size_y, data.color = power,w,h,tint


area('North',(-2,1,4),(-.5,0,.8),365,6,2.4,(.83,.92,1))
area('Rake',(-1.8,-3.9,2.55),(-.6,0,.7),142,1.4,4.4,(1,.81,.64))
area('Silk',(1.7,-1.1,3.1),(0,0,.7),430,4,2.1,(.69,.82,1))
area('Line',(-4.1,.58,1.56),(0,0,.88),69,5,.25,(.78,.89,1))
area('Key',(-.31,.4,1.19),(-.35,.08,.55),2.65,.56,.24,(1,.77,.55))
floor = b.data.materials.new('Matte slate')
floor.diffuse_color = (.104,.132,.161,1)
floor.use_nodes = True
floor.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .59
b.ops.mesh.primitive_plane_add(size=160,location=(0,0,-.420))
b.context.object.data.materials.append(floor)
bg = scene.world.node_tree.nodes['Background']
bg.inputs[0].default_value = (.28,.362,.475,1)
bg.inputs[1].default_value = .78
scene.view_settings.exposure = -.17
scene.render.resolution_percentage = int(os.getenv('PCT','80'))
scene.cycles.samples = int(os.getenv('SAMPLES','36'))
scene.cycles.adaptive_threshold = .032
scene.cycles.max_bounces = 3
scene.cycles.diffuse_bounces = 2
scene.render.resolution_x, scene.render.resolution_y = 1800, 1000
shots = {
    'Glass':(1,(-4.58,2.63,1.93),(-.53,-.03,1.013),75),
    'Side':(1,(-8,0,1.068),(0,0,.93),2.68),
    'Whole':(1,(-6.37,5.73,1.88),(0,.09,.66),59),
    'Frame':(44,(-4.72,1.56,1.645),(-.37,0,1.086),46),
    'Hinge':(44,(-2.57,.82,1.57),(-.494,-.207,1.35),62),
    'Reader':(6,(-1.591,-.671,1.146),(-1.012,-.929,.922),76),
    'Latch':(44,(-1.362,-.175,.935),(-.866,-.685,.746),77),
    'Scan':(9,(-2.07,-.198,1.39),(-.966,-.812,.942),67),
    'Tread':(44,(-3.615,1.4,1.126),(-.874,-.06,.277),60),
    'Entry':(44,(-5.47,1.96,1.761),(-.39,.13,.803),38),
    'Plan':(1,(-2.58,2.22,4.16),(0,0,1),56),
    'Quarter':(1,(-4.87,-4.14,1.92),(-.31,-.21,.93),64),
    'Rise':(25,(-5.52,4.68,1.52),(0,.08,1.04),50),
}
for shot in os.getenv('STUDIO','Glass Whole Frame').split():
    f, eye, target, lens = shots[shot]
    cam = b.data.cameras.new(shot)
    if lens<10:
        cam.type,cam.ortho_scale = 'ORTHO',lens
    else:
        cam.lens = lens
    o = b.data.objects.new(shot,cam)
    scene.collection.objects.link(o)
    o.location = eye
    o.rotation_euler = (Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
    scene.camera = o
    scene.frame_set(f)
    scene.render.filepath = str(out/(tag+'-'+shot+'.png'))
    b.ops.render.render(write_still=True)
