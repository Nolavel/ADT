"""Read ADT's actual dressed player and named skin into Blender, without running Godot.

Deliberately narrow reader for the existing man_hood ArrayMesh. Fail on a format
change rather than guessing the layout of an arbitrary imported resource.
"""
from pathlib import Path
import re
import struct

import bpy
from mathutils import Matrix, Vector
import numpy as np

PROJECT = Path(__file__).resolve().parents[2]


def unpack(path):
    src = path.read_bytes()
    signature, mode, block, size = struct.unpack_from('<4sIII', src)
    assert (signature, mode) == (b'RSCC', 2) and 0 < size < 2000000
    sizes = struct.unpack_from(f'<{1+size//block}I', src, 16)
    cursor = 16 + len(sizes)*4
    try:
        from zstandard import ZstdDecompressor
        decode = ZstdDecompressor().decompress
    except ImportError:
        import ctypes as c
        from ctypes.util import find_library
        lib = c.CDLL(find_library('zstd') or 'libzstd.dll')
        read = lib.ZSTD_decompress
        read.argtypes = (c.c_void_p, c.c_size_t, c.c_void_p, c.c_size_t)
        read.restype = c.c_size_t

        def decode(chunk):
            out = c.create_string_buffer(block)
            n = read(out, block, chunk, len(chunk))
            if n > block:
                raise ValueError('Invalid resource block')
            return out.raw[:n]
    data = bytearray()
    for n in sizes:
        data.extend(decode(src[cursor:cursor+n]))
        cursor += n
    assert len(data) == size and data[-4:] == b'RSRC'
    return data


def player_source():
    tscn = (PROJECT/'core/people/person_rig.tscn').read_text(encoding='utf-8')
    scene = (PROJECT/'player/player.tscn').read_text(encoding='utf-8')
    look = PROJECT/'assets/people/looks/man_hood'
    assert 'res://data/people/man_hood.tres' in scene
    skin = unpack(PROJECT/'assets/people/man_skin.res')
    mesh = unpack(look.with_suffix('.res'))
    assert b'ArrayMesh\0' in mesh[:48] and b'Skin\0' in skin[:48]

    def field(key, dtype=None):
        k = key.encode() + b'\0'
        pos = mesh.index(k) + len(k)
        kind, n = struct.unpack_from('<II', mesh, pos)
        if not dtype:
            assert kind == 3
            return n
        assert kind == 31 and n % np.dtype(dtype).itemsize == 0
        return np.frombuffer(mesh, dtype, n//np.dtype(dtype).itemsize, pos+8)

    joints = re.findall(r'bones/(\d+)/name = "([^"]+)"\s+bones/\1/parent = (-?\d+)', tscn)
    assert len(joints) == 56
    # +Z forward, +Y up, character's right -X in this skin.
    basis = Matrix(((-1,0,0),(0,0,1),(0,1,0)))
    rest, parents = {}, {}
    for i, name, up in joints:
        packed = name.encode() + b'\0'
        pos = skin.index(packed) + len(packed)
        assert struct.unpack_from('<I', skin, pos+16)[0] == 17
        v = struct.unpack_from('<12f', skin, pos+20)
        inv = Matrix((v[0:3],v[3:6],v[6:9])).to_4x4()
        inv.translation = v[9:]
        rest[name] = basis.to_4x4() @ inv.inverted() @ basis.transposed().to_4x4()
        parents[name] = joints[int(up)][1] if int(up) >= 0 else None
    n = field('vertex_count')
    uv = field('attribute_data','<f4').reshape(n,2).copy()
    uv[:,1] = 1-uv[:,1]
    raw = field('vertex_data','<f4')
    assert len(raw) == n*5
    xyz = raw[:n*3].reshape(n,3) @ np.asarray(basis).T
    faces = field('index_data','<u2').reshape(-1,3)[:,::-1]
    binds = field('skin_data','<u2').reshape(n,8)
    assert faces.size == field('index_count') and faces.max() < n
    assert binds[:,:4].max() < len(rest) and np.all(binds[:,4:].sum(1) >= 65530)
    return rest, parents, xyz, faces, uv, binds, look


def cloth(look):
    mat = bpy.data.materials.new('ADT | man_hood')
    mat.use_nodes = True
    mat.diffuse_color = (.085,.096,.111,1)
    nt = mat.node_tree
    bs = nt.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = .81
    node = nt.nodes.new('ShaderNodeTexImage')
    node.image = bpy.data.images.load(str(look.with_suffix('.webp')))
    node.image.pack()
    node.location = (-1060,300)
    mask = nt.nodes.new('ShaderNodeTexImage')
    mask.image = bpy.data.images.load(str(look.with_name('man_hood_worn.png')))
    mask.image.colorspace_settings.name = 'Non-Color'
    mask.image.pack()
    mask.location = (-1060,-20)
    separate = nt.nodes.new('ShaderNodeSeparateColor')
    separate.location = (-720,-100)
    nt.links.new(mask.outputs[0],separate.inputs[0])
    # Keep the authored skin and boot colours. Dye just the clothing,
    # using the masks from the near mesh and the player's three swatches.
    colour = node.outputs[0]
    for i, rgb in enumerate(((.1098,.1176,.1333),(.1647,.1686,.1882),(.6078,.5804,.5176))):
        mix = nt.nodes.new('ShaderNodeMixRGB')
        mix.blend_type = 'MULTIPLY'
        mix.location = (-580+180*i,240)
        nt.links.new(separate.outputs[i],mix.inputs[0])
        nt.links.new(colour,mix.inputs[1])
        mix.inputs[2].default_value = (*(2*k for k in rgb),1)
        colour = mix.outputs[0]
    nt.links.new(colour,bs.inputs['Base Color'])
    return mat


def build_driver(collection):
    rest, parents, xyz, faces, uv, binds, look = player_source()
    mesh = bpy.data.meshes.new('man_hood | Near')
    mesh.from_pydata(xyz.tolist(), [], faces.tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth', [True]*len(faces))
    mesh.uv_layers.new().data.foreach_set('uv', uv[faces].ravel())
    mesh.materials.append(cloth(look))
    coat = bpy.data.objects.new('Driver | man_hood', mesh)
    collection.objects.link(coat)
    rig = bpy.data.objects.new('PersonRig | ADT', bpy.data.armatures.new('GeneralSkeleton'))
    collection.objects.link(rig)
    rig.data.display_type = 'STICK'
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, mat in rest.items():
        parent = parents[name]
        bone = rig.data.edit_bones.new(name)
        bone.head = mat.translation
        bone.tail = mat @ Vector((0,.065,0))
        bone.align_roll(mat.col[2].xyz)
        if parent:
            bone.parent = rig.data.edit_bones[parent]
            p = bone.parent
            if parent not in ('Root','Hips','Head','UpperChest') and not parent.endswith('Hand'):
                p.length = (bone.head-p.head).length
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    groups = [coat.vertex_groups.new(name=k) for k in rest]
    for i, row in enumerate(binds.tolist()):
        total = sum(row[4:])
        for bone, w in zip(row[:4],row[4:]):
            if w:
                groups[bone].add([i], w/total, 'REPLACE')
    coat.modifiers.new('GeneralSkeleton','ARMATURE').object = rig
    credits = (PROJECT/'docs/CREDITS.md').read_text(encoding='utf-8')
    notice = credits.split('**Microsoft Rocketbox Avatar Library**')[1].split('Its authors')[0]
    bpy.data.texts.new('Credits | man_hood').write('Microsoft Rocketbox Avatar Library'+notice)
    return rig, coat, parents
