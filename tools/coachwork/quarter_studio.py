"""Soft daylight for the editable Ordinata study. Open a generated clay file.
See README for matched rear views. No image textures or external environment.
"""
import os
from pathlib import Path
import bpy as b
from mathutils import Vector as V

out=Path(os.environ['OUT'])
out.mkdir(exist_ok=True,parents=True)
sc=b.context.scene
cam=sc.camera
shell=next(o for o in sc.objects if o.name.startswith('pipilazio ordinata  |  PO-'))
studies={
    # Estimate from rear glass corners, arch crowns and the tail light.
    'Studio':((-4.58,-12.96,3.33),141,.045,-.045),
    'Crown':((-3.53,-4.37,2.43),90,0,0,(-.65,-.87,1.09)),
    'Panel':((-.48,-4.65,3.47),66,0,0,(-.015,-1.47,.917)),
    'Roof':((0,-5.9169,9.06),108,0,-.337),
}


def pose(p,lens,cx,cy,target=(0,0,.679)):
    cam.location=p
    cam.rotation_euler=(V(target)-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
    cam.data.shift_x=cx
    cam.data.shift_y=cy


def surface(name,color,rough,metal=0,coat=0):
    n=b.data.materials[name].node_tree.nodes.get('Principled BSDF')
    for k,v in [('Base Color',(*color,1)),('Roughness',rough),('Metallic',metal),('Coat Weight',coat),('Coat Roughness',.125)]:
        n.inputs[k].default_value=v
    return n


surface('Porcelain',(.046,.078,.136),.218,.74,.51)
surface('Glazing study',(.003,.009,.017),.096,.3,.4)
surface('Panel guide',(.008,.012,.016),.41)
badge=surface('Brushed silver',(.81,.85,.88),.46,.36)
badge.inputs['Emission Color'].default_value=(.45,.62,.9,1)
badge.inputs['Emission Strength'].default_value=.45
surface('Pocket',(.007,.012,.02),.41)
tail=surface('Rear light',(.32,.045,.035),.24)
tail.inputs['Emission Color'].default_value=(1,.32,.29,1)
tail.inputs['Emission Strength'].default_value=1.60
for o in sc.objects:
    if o.type=='LIGHT':
        o.hide_render=True
        o.hide_set(True)
for group in sc.collection.children:
    if group.name.startswith('Optical study'):
        group.hide_render=False
        group.hide_viewport=False
sc.world.use_nodes=True
nt=sc.world.node_tree


def vecop(vec,axis):
    dot=nt.nodes.new('ShaderNodeVectorMath')
    dot.operation='DOT_PRODUCT'
    dot.inputs[1].default_value=axis
    nt.links.new(vec,dot.inputs[0])
    return dot.outputs['Value']


def ramp(f,stops):
    r=nt.nodes.new('ShaderNodeValToRGB')
    rr=r.color_ramp
    rr.interpolation='EASE'
    rr.elements.remove(rr.elements[1])
    for i,(t,c) in enumerate(stops):
        e=rr.elements.new(t) if i else rr.elements[0]
        e.position=t
        e.color=(*c,1)
    nt.links.new(f,r.inputs[0])
    return r.outputs[0]


def add(a,b):
    m=nt.nodes.new('ShaderNodeMixRGB')
    m.blend_type='ADD'
    m.inputs[0].default_value=1
    nt.links.new(a,m.inputs[1])
    nt.links.new(b,m.inputs[2])
    return m.outputs[0]


# Elevation and broad soft sources in world space.
v=nt.nodes.new('ShaderNodeNewGeometry').outputs['Incoming']
dark=(0,0,0)
sky=ramp(vecop(v,(0,0,-1)),[(0,(.028,.046,.076)),(.13,(.072,.101,.156)),(.62,(.16,.236,.375)),(1,(.12,.17,.26))])
west=ramp(vecop(v,(.17,-.79,-.58)),[(.888,dark),(.995,(.49,.68,.95))])
north=ramp(vecop(v,(-.37,-.842,-.39)),[(.878,dark),(.999,(1.21,1.7,2.23))])
east=ramp(vecop(v,(-.956,-.253,-.15)),[(.81,dark),(.998,(2.23,1.99,1.75))])
strip=ramp(vecop(v,(-.641,-.512,-.57)),[(.904,dark),(.997,(.44,.5,.59))])
fill=ramp(vecop(v,(.19,.89,-.42)),[(.83,dark),(.997,(.43,.48,.58))])
bg=nt.nodes['Background']
nt.links.new(add(add(add(sky,west),north),add(add(east,strip),fill)),bg.inputs['Color'])
bg.inputs['Strength'].default_value=.89
sc.render.film_transparent=False

sc.render.resolution_x=1730
sc.render.resolution_y=1100
sc.render.resolution_percentage=int(os.getenv('PCT','100'))
sc.cycles.samples=int(os.getenv('SAMPLES','64'))
sc.cycles.use_denoising=False
sc.cycles.max_bounces=2
sc.world.cycles.sampling_method='NONE'
sc.cycles.use_adaptive_sampling=True
sc.cycles.adaptive_threshold=.03
sc.cycles.sample_clamp_indirect=1.5


def floor():
    b.ops.mesh.primitive_plane_add(size=140,location=(0,0,0))
    mat=b.data.materials.new('Slate')
    mat.use_nodes=True
    n=mat.node_tree.nodes.get('Principled BSDF')
    n.inputs[0].default_value=(.009,.018,.03,1)
    n.inputs['Roughness'].default_value=.70
    n.inputs['Specular IOR Level'].default_value=.03
    # Occlusion follows the mesh, including the empty module wells.
    ao=mat.node_tree.nodes.new('ShaderNodeAmbientOcclusion')
    ao.samples=5
    ao.inputs['Distance'].default_value=2.8
    ao.inputs['Color'].default_value=(.055,.090,.14,1)
    mat.node_tree.links.new(ao.outputs['Color'],n.inputs['Emission Color'])
    n.inputs['Emission Strength'].default_value=.58
    b.context.object.data.materials.append(mat)
    b.context.object.name='Studio floor'
    b.context.object.visible_shadow=False
    # Keep the floor out of the modelling viewport.
    b.context.object.hide_set(True)


def bands():
    # Inspect the transverse roll on the same camera as the painted crown.
    # Only use this override on the last frame, after saving the studio.
    pose(*studies['Crown'])
    for group in sc.collection.children:
        if group.name.startswith('Surface guides'):
            group.hide_render=True
    shader=b.data.materials['Porcelain'].node_tree
    coord=shader.nodes.new('ShaderNodeTexCoord')
    axes=shader.nodes.new('ShaderNodeSeparateXYZ')
    shader.links.new(coord.outputs['Reflection'],axes.inputs[0])
    value=axes.outputs['X']
    for operation,weight in [('MULTIPLY',24),('SINE',0),('MULTIPLY',.5),
                             ('ADD',.5),('POWER',2),('ADD',.017)]:
        node=shader.nodes.new('ShaderNodeMath')
        node.operation=operation
        node.inputs[1].default_value=weight
        shader.links.new(value,node.inputs[0])
        value=node.outputs[0]
    emit=shader.nodes.new('ShaderNodeEmission')
    shader.links.new(value,emit.inputs[0])
    shader.links.new(emit.outputs[0],shader.nodes['Material Output'].inputs[0])
    sc.cycles.samples=6


floor()
b.ops.object.select_all(action='DESELECT')
shell.select_set(True)
b.context.view_layer.objects.active=shell
pose(*studies['Studio'])
b.context.view_layer.update()
if os.environ.get('SAVE_STUDIO')=='1':
    path=out/Path(b.data.filepath).name
    if path.resolve()==Path(b.data.filepath).resolve():
        raise ValueError('Use a different output directory for the studio file')
    b.ops.wm.save_as_mainfile(filepath=str(path),compress=True)
views=os.getenv('STUDIO_VIEWS','Studio').split()
if 'Bands' in views:
    views.remove('Bands')
    views.append('Bands')
for name in views:
    if name=='Bands':
        bands()
    else:
        pose(*studies[name])
    sc.render.filepath=str(out/(name+'.png'))
    b.ops.render.render(write_still=True)
