"""Night dock, lens kit and matched Cycles proofs for flight.py."""


def lamp(name, p, target, color, watts, w, h):
    data = b.data.lights.new(name, 'AREA')
    data.shape = 'RECTANGLE'
    data.energy, data.size, data.size_y, data.color = watts, w, h, color
    o = make(name,data,p)
    o.rotation_euler = (V(target)-V(p)).to_track_quat('-Z','Y').to_euler()
    o.visible_camera = False
    return o


current = group('Dock 20 | stage')
navy = surface('Slipway', (.021,.036,.058), .303, .43, grain=55)
if driver_take:
    # DRY DOCK section. Hold the car on the original 4.40 m berth centre.
    # Leave the outboard edge of the step visibly separated from the pier.
    box('Wet concrete',(0,0,-1.58),(95,95,.12),navy)
    box('Quay slab',(-3.15,0,deck_z-.265),(3.3,12.8,.53),navy,.009)
    for i in range(16):
        y = (i-7.5)*.8
        box('Quay nosing',(-1.527,y,deck_z-.028),(.054,.795,.056),steel,.004)
        box('Quay stripe',(-1.604,y,deck_z),(.058,.797,.001),copper,.0003)
        box('Quay strip',(-1.497,y,deck_z-.088),(.008,.603,.022),amber,.003)
        for sign in (-1,1):
            drum('Quay socket',(-1.533,y+sign*.333,deck_z-.001),.009,.003,black,None,zero,.001,6)
else:
    box('Wet concrete',(0,0,deck_z-.06),(95,95,.12),navy)
wall = surface('Corrugated concrete', (.053,.077,.086), .68, .1, grain=19)
mist = surface('Falloff', (.042,.081,.121), .54, glow=.82)
rust = surface('Sodium', (1,.165,.034), .3, glow=4.8)
tube = surface('Argon', (.375,.643,.87), .33, glow=3.1)
sulfur = surface('Station', (.567,.934,.483), .35, glow=2.4)
for i in range(13):
    x = -19+i*3.2
    y = 14+rng.random()*13
    box('Facade',(x,y,4),(3.1,3,19),mist)
    for j in range(17):
        box('Lintel',(x,y-1.503,.68*j),(3.1,.12,.18),wall)
        for k in range(4):
            if rng.random() < .24:
                box('Window',(x-1.05+.71*k,y-1.56,.68*j+.28),
                    (.58,.04,.229),rng.choice([tube,warm,amber,ice]))
for side in (-1,1):
    for i in range(4):
        x,y = side*(4.54+i*.36),8.8+i*1.58
        box('Guide',(x,y,3),(.87,.91,9),wall,.09)
        box('Brake strip',(x-side*.343,y-.47,2),(.112,.091,6),rust if side<0 else sulfur,.011)
        box('Sign',(x+.11,y-.47,1.47),(.33,.091,1.81),rust if side<0 else sulfur,.014)
        label(str(400+i),(x+.11,y-.517,1.636),.115,ink,None)
        for j in range(5):
            box('Cable',(x-.24+.127*j,y-.517,4),(.071,.061,2.91),black,.016)
    for i in range(6):
        box('Underside rail',(side*4.5,i*3-8,-.340),(.18,2.91,.032),steel,.006)
        box('Threshold light',(side*3.16,i*2-7,-.417),(.021,1.6,.014),rust if side<0 else tube)
    for i in range(15):
        box('Recess',(side*8,-17+i*1.54,2.86),(1.9,1.44,8),wall,.1)
        if i%3==0:
            box('Bay strip',(side*7.01,-17+i*1.54,2.9),(.12,.08,6),tube if side<0 else rust)
    for j in range(6):
        box('Ceiling',(side*2.31,j*3-8,5.45),(4.85,.14,.14),steel,.021)
        box('Light strip',(side*2.46,j*3-8,5.35),(2.65,.116,.07),tube,.012)
for i in range(7):
    x = -10+i*3.06
    box('Apron bulkhead',(x,-11,3.6),(2.96,2,9),wall,.08)
    for j in range(12):
        box('Vent',(x,-9.96,1+j*.115),(2.94,.11,.056),black,.013)
    box('Tube',(x,-9.76,2.79),(2.85,.05,.047),tube)
    box('Tube',(x+.921,-9.87,1.33),(.06,.05,2.41),rust)

# Mid-distance beacons give the driver a height cue in front of the facade.
for side in (-1,1):
    x = side*2.57
    box('Marker tower',(x,7.64,3.47),(.365,.562,8.4),steel,.048)
    box('Approach lamp',(x,7.325,2.16),(.168,.12,2.7),rust if side<0 else sulfur,.013)
    for j in range(3):
        box('Louvre',(x,7.211,.993+.251*j),(.31,.21,.045),black,.01)
    for j in range(5):
        drum('Utility pipe',(side*(3.42+j*.13),7.781,3.58),.054,8.1,steel)
for k in range(4):
    x = -.51+k*.567
    box('Transit frame',(x,10.5,2.227),(.396,.095,.44),black,.04)
    box('Beacon',(x,10.417,2.227),(.26,.084,.08),rust,.028)

current = group('Exposure')
lamp('Sky',(-1,1.56,4.94),(0,0,0),(.54,.737,1),345,5.4,1.62)
lamp('Edge', (3.6,-2.67,2.38),(0,0,.84),(.47,.655,1),316,2.94,2.4)
lamp('Mercury',(-3,1.4,2.72),(0,0,.6),(.45,.655,1),120,1.34,3.9)
lamp('Sodium',(-2.81,-2.62,1.46),(-.8,.41,.69),(1,.279,.085),117,.36,3.28)
lamp('Gantry',(3.58,3.36,1.76),(1.5,1.25,.61),(1,.517,.23),156,.71,3.84)
lamp('Floor spill',(-2.64,.76,.137),(-.71,0,.48),(.381,.55,.87),22,.19,3.11)
lamp('Roof',(.09,-.24,1.234),(-.32,.29,.753),(.796,.755,.588),4.14,.7,.29)
lamp('Harness',(.069,.172,1.06),(.126,.502,.922),(1,.401,.152),1.22,.07,.263)
lamp('Keys',(-.62,.04,1.06),(-.466,.306,.709),(.675,.856,.751),1.32,.165,.16)
lamp('Well',(-1.067,1.422,.77),(-.937,1.406,.392),(.682,.811,1),3.2,.342,.203)
lamp('Footwell',(-.144,.312,.486),(-.564,.22,.292),(1,.448,.15),1,.374,.14)
lamp('Blue screen',(-.353,.526,.901),(-.352,.172,.734),(.279,.653,1),.57,.296,.126)
lamp('Amber tube',(-.052,.469,.874),(-.046,.236,.658),(1,.472,.125),.61,.14,.153)
lamp('Oscilloscope',(-.625,.305,.904),(-.532,.25,.81),(.217,1,.473),.095,.112,.102)

sc.render.film_transparent = False
sc.render.resolution_percentage = int(os.getenv('PCT','100'))
sc.render.resolution_x, sc.render.resolution_y = 1600, 960
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGB'
sc.cycles.max_bounces = 2
sc.cycles.diffuse_bounces = 1
sc.cycles.use_light_tree = True
sc.cycles.transparent_max_bounces = 10
sc.cycles.samples = int(os.getenv('SAMPLES','48'))
sc.cycles.use_denoising = False
sc.cycles.use_adaptive_sampling = True
sc.cycles.adaptive_threshold = .039
sc.cycles.sample_clamp_indirect = 1.8
sc.world.cycles.sampling_method = 'NONE'
bg = sc.world.node_tree.nodes['Background']
bg.inputs[0].default_value = (.142,.221,.318,1)
bg.inputs[1].default_value = .83
sc.view_settings.look = 'AgX - Medium High Contrast'
sc.view_settings.exposure = .04

# Mild optical halation only on highlight peaks.
sc.use_nodes = True
tree = sc.node_tree
tree.nodes.clear()
raw = tree.nodes.new('CompositorNodeRLayers')
glow = tree.nodes.new('CompositorNodeGlare')
glow.glare_type = 'FOG_GLOW'
glow.quality = 'HIGH'
glow.threshold = .99
glow.size = 7
glow.mix = -.56
comp = tree.nodes.new('CompositorNodeComposite')
# Preserve CRT strokes and enamel edges on CPU builds without OIDN.
def operator(kind, *inputs):
    node = tree.nodes.new('CompositorNode'+kind)
    for i,v in enumerate(inputs):
        if isinstance(v,float):
            node.inputs[i].default_value = v
        else:
            tree.links.new(v,node.inputs[i])
    return node


source = raw.outputs['Image']
compressed = operator('Gamma',source,.53).outputs[0]
edge = operator('Blur',compressed)
edge.filter_type = 'GAUSS'
edge.size_x = edge.size_y = 1
result = operator('Bilateralblur',compressed,edge.outputs[0])
result.sigma_space, result.sigma_color, result.iterations = 1.92,.206,2
smooth = operator('Gamma',result.outputs[0],1/.53).outputs[0]
image = operator('MixRGB',.078,smooth,source).outputs[0]
tree.links.new(image,glow.inputs['Image'])
tree.links.new(glow.outputs[0],comp.inputs[0])

current = group('Cameras')
cameras = {}


def camera(name, frame, pos, target, lens, roll=0, aperture=0):
    d = b.data.cameras.new(name)
    d.lens, d.clip_start = lens,.015
    o = make(name,d,pos)
    o.rotation_euler = (V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
    o.rotation_euler.rotate_axis('Z',rad(roll))
    if aperture:
        d.dof.use_dof = True
        d.dof.aperture_fstop = aperture
        d.dof.focus_distance = (V(target)-V(pos)).length
    cameras[name] = (o,frame)


camera('Reader',6,(-1.78,-.484,1.226),(-.994,-.902,.926),76)
camera('Catch',44,(-1.469,-.113,.922),(-.881,-.676,.737),82)
camera('Pilot',158,(-.36,-.177,1.135),(-.295,.525,.849),18.8,-8,4)
camera('Cabin',1,(.209,-.174,1.139),(-.246,.425,.761),23,0,4)
camera('Departure',120,(-4.27,6.916,1.469),(0,.19,.67),58,0,2.8)
camera('Boarding',44,(-5.5,4.885,2.32),(0,0,1.006),46,0,3.4)
camera('Tail',158,(-4.575,-7.22,2.431),(0,-.22,.699),62,0,3.2)
camera('Vector',120,(-2.761,2.695,-.105),(-1.027,1.393,.41),52,0,4)
camera('Flank',44,(-5.43,.061,1.585),(0,0,.98),37)
camera('Crown',1,(-3.1,2.4,3.06),(-.255,-.086,1.17),60)
camera('Profile',1,(-6.2,.125,1.337),(0,0,.746),39)
camera('Rise',28,(-4.67,-3.14,2.03),(0,-.19,1.06),43)
camera('Joint',44,(-2.436,-1.213,1.191),(-.458,-.153,1.389),54)
camera('Cradle',120,(-1.636,2.463,-.022),(-.99,1.68,.302),54)
camera('Proof',1,(-4.691,3.786,.916),(0,0,1.06),37)
for ob in b.data.collections['20 | Dock 20 | stage'].objects:
    ob.hide_set(True)
if driver_take:
    exec(compile(Path(__file__).with_name('boarding.py').read_text(), 'boarding.py', 'exec'))
sc.camera = cameras['Walkup' if driver_take else 'Departure'][0]
sc.frame_set(1)
b.context.view_layer.update()
b.ops.object.select_all(action='DESELECT')
b.context.view_layer.objects.active = b.data.objects['Leaf L']
b.data.objects['Leaf L'].select_set(True)
if os.getenv('SAVE','1') == '1':
    tag = 'PO22' if driver_take else 'PO20'
    sc.render.filepath = '//'+tag+'_'
    b.ops.wm.save_as_mainfile(filepath=str(out/(tag+'.blend')),compress=True)
for view in os.getenv('PROOFS','').split():
    sc.camera, frame = cameras[view]
    sc.frame_set(frame)
    sc.render.filepath = str(out/(view+'.png'))
    b.ops.render.render(write_still=True)
