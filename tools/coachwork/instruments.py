"""Analogue pilot station. Dimensions in metres. XZ is the face of each unit."""

current = group('Flight instruments')
aqua = surface('Cobalt glass', (.03,.092,.143), .33, .09, .58)
honey = surface('Ochre glass', (.182,.085,.027), .36, .1, .59)
green = surface('Oscilloscope', (.008,.041,.029), .44,0,.49)
green.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .046
raster = surface('Raster', (.111,.284,.344), .3, glow=.83)
shade = surface('Amber shadow', (.52,.24,.052), .33, glow=.8)
greentext = surface('Reference grid', (.046,.436,.178), .29, glow=1.13)
rustprint = surface('Old brass', (.89,.578,.29), .39,.36,.21)


def weather(name, base, worn, metallic, grain, polish):
    # Fine enamel loss follows the convex lips of the casting. Deposits and
    # polishing have a separate, broader scale and affect the specular lobe.
    mat = surface(name,base,.48,metallic,grain=grain)
    nt = mat.node_tree
    bs = nt.nodes['Principled BSDF']
    add, wire = nt.nodes.new, nt.links.new
    position = add('ShaderNodeTexCoord').outputs['Object']
    def mottling(scale):
        noise = add('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = scale
        noise.inputs['Detail'].default_value = 4
        noise.inputs['Roughness'].default_value = .71
        wire(position,noise.inputs['Vector'])
        return noise.outputs['Fac']
    def remap(source, lo, hi, first, last):
        ramp = add('ShaderNodeMapRange')
        wire(source,ramp.inputs[0])
        for i,v in enumerate([lo,hi,first,last],1):
            ramp.inputs[i].default_value = v
        return ramp.outputs[0]
    patina = mottling(32)
    pits = mottling(328)
    mask = add('ShaderNodeMath')
    mask.operation = 'ADD'
    wire(add('ShaderNodeNewGeometry').outputs['Pointiness'],mask.inputs[0])
    wire(remap(pits,.28,.72,-.047,.044),mask.inputs[1])
    for slot,start,end in [('Base Color',(*base,1),(*worn,1)),
                           ('Roughness',(.68,)*4,(polish,)*4)]:
        mix = add('ShaderNodeMixRGB')
        mix.inputs[1].default_value, mix.inputs[2].default_value = start,end
        wire(remap(mask.outputs[0],.536,.592,0,.82) if slot=='Base Color'
             else remap(patina,.315,.685,0,1),mix.inputs[0])
        wire(mix.outputs[0],bs.inputs[slot])
    return mat


enamel = weather('Worn gunmetal',(.039,.051,.047),(.326,.247,.158),.58,325,.23)
bakelite = weather('Phenolic resin',(.035,.031,.026),(.151,.099,.057),.26,621,.16)
rubber = weather('Grip leather',(.064,.061,.05),(.232,.16,.087),.11,652,.19)
yellow = weather('Aged keyset',(.419,.328,.16),(.661,.509,.268),.17,376,.25)



def rail(parent,x,y,z,w,h,mat,thick=.002):
    box('Silk', (x,y,z),(w,thick,h),mat,0,parent)


def trace(parent, paths, color=ice, r=.00049, y=-.002):
    pipe('Trace', [[(x,y,z) for x,z in path] for path in paths], r, color, parent)


def dial(parent, loc, r, mat=black):
    drum('Dial',loc,r,.018,mat,parent,Y,.0026)
    x,y,z = loc
    drum('Knob',(x,y-.01,z),r*.78,.006,steel,parent,Y,.0012,20)
    box('Witness',(x-r*.245,y-.0135,z+r*.315),(.0015,.001,r*.59),paper,0,parent,(0,-.61,0))


def screws(unit,w,h,y):
    for side in (-1,1):
        for top in (-1,1):
            x,z = side*w/2,top*h/2
            drum('Quarter turn',(x,y,z),.0036,.0027,steel,unit,Y,.0005,12)
            box('Slot',(x,y-.0015,z),(.0046,.00055,.0009),ink,0,unit,(0,rng.uniform(-1.4,1.4),0))


def monitor(name, loc, rot, w, h, phosphor, frame):
    panel = pivot(name,loc,None,rot)
    box('Cartridge', (0,.077,0),(w+.062,.173,h+.067),crash,.026,panel)
    box('Frame', (0,.017,0),(w+.045,.065,h+.043),frame,.018,panel)
    box('Seating', (0,.007,0),(w+.029,.053,h+.031),steel,.012,panel)
    box('Bellows', (0,-.006,0),(w+.023,.037,h+.026),grip,.013,panel)
    box('CRT', (0,-.012,0),(w,.028,h),phosphor,.012,panel)
    for j in range(8):
        box('Cooler',(w/2+.031,.031+.012*j,0),(.004,.006,h*.74),ink,.002,panel)
    for side in (-1,1):
        box('Latch',(side*(w/2+.019),-.016,0),(.008,.013,h*.4),black,.002,panel)
    screws(panel,w+.024,h+.026,-.0177)
    return pivot('Graticule',(0,-.02642,0),panel)


# The flight display deliberately sits above the yoke's bridge.
primary = monitor('01 | Horizon',(-.352,.583,.915),(-.329,0,0),.327,.143,aqua,black)
# Low contrast scanlines with a few blank lines at the top of the tube.
trace(primary, [[(-.155,i*.00132),(.155,i*.00132)] for i in range(-47,47)],
      raster,.000116,-.00018)
for side in (-1,1):
    x = side*.12
    for j in range(-3,4):
        z = j*.015
        rail(primary,x,-.001,z,.01 if j%2==0 else .006,.001,raster)
        if j%2 == 0:
            label(str((118 if side==1 else 64)+j*2),(x+side*.019,-.001,z),
                  .0087,ice,primary)
    trace(primary,[[(x-.009,-.048),(x-.009,.049)],[(x+.009,-.048),(x+.009,.049)]],raster)
    trace(primary,[[(side*.104,0),(side*.11,.004),(side*.11,-.004),(side*.104,0)]],ice,.0008)
for i in range(-4,5):
    trace(primary,[[(i*.004,.009),(i*.025,-.05)]],raster,.00041)
for z in [-.047,-.024,-.008,.001,.006,.009]:
    rail(primary,0,-.001,z,.192,.00083,raster)
for j in range(2):
    trace(primary,[[(-.105,.055-j*.107),(.105,.055-j*.107)]],ice,.00042)
trace(primary, [[(-.104,.015),(-.028,.015),(-.022,.003),(.022,.003),
                 (.028,.015),(.104,.015)],
                [(-.049,-.003),(-.018,-.003),(-.011,-.011),(0,-.002),
                 (.011,-.011),(.018,-.003),(.049,-.003)]], ice,.00093)
for i in range(-7,8):
    rail(primary,i*.011,-.002,.045,.00096,.008 if i%3==0 else .003,ice)
for i in range(-2,3):
    if i:
        trace(primary, [[(-.018,i*.016),(-.006,i*.016)],[(.006,i*.016),(.018,i*.016)]],ice,.00051)
label('M  2      /      WEST  FOOT           0 1 7        //        APPROACH',
      (0,-.002,.061),.0084,ice,primary)
label('SPD    064',(-.069,-.002,-.059),.009,ice,primary)
label('ALT    118',(.069,-.002,-.059),.009,ice,primary)
label('VEC   + 12',(0,-.002,-.059),.009,ice,primary)
for i in [-1,1]:
    rail(primary,i*.153,-.0013,0,.0023,.106,ice)
    dial(primary,(i*.140,-.0034,-.088),.0104)
box('Brow', (0,.013,.091),(.366,.081,.009),black,.004,primary)
box('Matte rim', (0,-.027,.091),(.349,.005,.005),steel,.002,primary)

# A separate direct-view amber service tube. Elliptical sections of a generic
# face, plotted in three-quarter view for the local access / identity scan.
aux = monitor('02 | Identity',(-.019,.533,.894),(-.326,0,-.354),.174,.193,honey,steel)
for j in range(-7,8):
    trace(aux,[[(-.079,.011*j),(.079,.011*j)]],shade,.00026,-.00032)
for j in range(-7,8):
    trace(aux,[[(.010*j,-.066),(.010*j,.077)]],shade,.00028,-.00032)
sections = [
    (65,13,20),(61,27,32),(51,38,43),(39,43,48),(24,45,49),(16,45,47),
    (10,44,42),(3,44,45),(-4,43,47),(-11,39,45),(-16,35,42),(-21,34,42),
    (-25,32,41),(-33,28,40),(-42,20,36),(-46,12,30)]
rows = []
for z,w,d in sections:
    row = []
    for i in range(-9,10):
        a = i*.181
        x,y = sin(a)*w,cos(a)*d
        if abs(x)<10 and -12<=z<=10:
            y += (14-abs(x))*(11-z)*.052
        if 12<abs(x)<33 and 3<=z<=10:
            y -= 6
        row.append(((8+.944*x-.329*y)*.00107,(z+5-.051*y)*.00107))
    rows.append(row)
trace(aux,rows[::2]+[list(column) for column in zip(*rows)][::2],shade,.000414)
trace(aux,[rows[0],rows[5],rows[11],rows[-1],list(zip(*rows))[9]],amber,.000463)
trace(aux,[[(-.072,.018),(.065,.018)],[(0,.074),(0,-.057)]],amber,.00051)
# Contours at the brow, orbits, tip of the nose and lower lip.
trace(aux, [[(x*.001,z*.001) for x,z in line] for line in [
    [(-41,18),(-30,23),(-18,21),(-10,17),(-5,19),(13,23),(29,18)],
    [(-39,13),(-28,17),(-16,13),(-22,8),(-34,7),(-39,13)],
    [(-4,12),(12,17),(24,13),(16,8),(4,7),(-4,12)],
    [(-10,14),(-16,0),(-18,-6),(-12,-9),(-5,-7),(1,-7),(-5,-2)],
    [(-27,-18),(-18,-16),(-10,-17),(-5,-16),(8,-19),(-10,-22),(-19,-22),(-27,-18)],
    [(-32,-3),(-27,-10),(-33,-21),(-21,-36),(-10,-43),(1,-43),(20,-31),(32,-6)],
    [(-40,26),(-28,50),(-6,58),(19,55),(36,39),(39,19),(33,4)],
]],amber,.000797,-.0027)
for x in [-.064,.059]:
    trace(aux,[[(x,-.049),(x,-.04)],[(x,.061),(x,.052)]],amber,.00113)
label('CIVIL    INDEX       /   02',(0,-.002,.082),.0096,amber,aux)
label('IRIS    ACCESS',(-.015,-.002,-.062),.0114,amber,aux)
label('ID    7019    452    -    19',(-.003,-.002,-.079),.0088,amber,aux)
for j in range(9):
    rail(aux,.046+j*.003,-.002,-.062,.0011,.011 if j%3 else .007,amber)
for i in (-1,1):
    dial(aux,(i*.049,.003,-.121),.0127)
box('On lamp',(0,-.002,-.122),(.009,.004,.009),amber,.001,aux)
pipe('Monitor loom', [[(.074,.55,.836),(.134,.545,.87),(.171,.619,.881),(.158,.74,.773)],
                       [(.074,.572,.837),(.14,.571,.843),(.167,.647,.846),(.174,.74,.747)]],
     .009,grip)
# Left cluster leans toward the pilot.
left_origin = (-.639,.424,.895) if driver_take else (-.632,.311,.863)
left = pivot('03 | Flight distribution',left_origin,None,(-.349,.166,.741))
left.scale = (.82,.85,.92)
box('Breaker panel',(0,.021,-.021),(.185,.058,.332),enamel,.028,left)
box('Breaker plate',(0,-.006,-.019),(.179,.016,.304),bakelite,.006,left)
screws(left,.16,.282,-.015)
drum('Gauge rim',(0,-.02,.056),.065,.036,steel,left,Y,.006,64)
drum('Gauge seal',(0,-.03,.056),.06,.027,ink,left,Y,.004,64)
drum('Gauge face',(0,-.043,.056),.053,.008,green,left,Y,.003,64)
spider = pivot('Approach',(0,-.048,.056),left,Y)
for r in [.016,.029,.043,.05]:
    pipe('Range',[arc(r)],.00049,greentext,spider)
for i in range(36):
    a = i*tau/36
    box('Scale', (.046*sin(a),.046*cos(a),.00076),(.00085,.008 if i%3==0 else .003,.0009),
        mint,0,spider,(0,0,-a))
for a in (0,pi/2,.986):
    box('Radar return',(0,0,.0004),(.089,.00077,.00085),greentext,0,spider,(0,0,a))
for x,y in [(.02,.008),(-.013,.023),(-.007,-.023),(.012,.016)]:
    box('Echo',(x,y,.001),(.004,.002,.001),mint,0,spider)
label('PROX     40 M',(0,-.051,.042),.0066,mint,left)
for j,mode in enumerate(['LINK','TRIM','MAIN','LIFT']):
    z = -.029-j*.028
    label(mode,(-.052,-.018,z),.0106,paper,left)
    for i in range(8):
        box('Readout',(-.02+.0124*i,-.016,z),(.01,.005,.012),
            (mint if i<(5,3,7,6)[j] else green),.0014,left)
box('Standby', (0,-.018,-.146),(.125,.011,.028),green,.005,left)
label('MAIN    BUS     ON',(0,-.024,-.146),.0119,mint,left)

# Raised key banks with physically separated keys and switch guards.

# Small, unequally worn service parts. Each wear mark belongs to the moving
# part it is on, and follows its local contact edge, never the camera.
def rubs(unit,x,y,z,span,count,material):
    lines = []
    for _ in range(count):
        a = x+rng.uniform(-.45,.45)*span
        h = z+rng.uniform(-.0018,.0018)
        lines.append([(a,h),(a+rng.uniform(.002,.009),h+rng.uniform(-.001,.001))])
    trace(unit,lines,material,.00023,y)



def keyset(deck):
    box('Key frame',(0,.028,0),(.278,.078,.252),bakelite,.016,deck)
    box('Service plate',(0,-.009,0),(.257,.012,.232),enamel,.006,deck)
    screws(deck,.239,.217,-.016)
    for j,mode in enumerate(['DATUM    /    VELOCITY','PORT     SELECT','FEED     /     LOCAL','PRESSURE     LOCK']):
        z = .072-j*.05
        label(mode,(0,-.0159,z+.018),.0077,paper,deck)
        for i in range(6):
            x = (i-2.5)*.038
            box('Key seat',(x,-.016,z-.005),(.036,.008,.029),ink,.003,deck)
            m = [amber,yellow,bakelite,black,yellow,enamel][(i+2*j)%6]
            if j==3 and i==5:
                m = red
            box('Keycap',(x,-.024,z-.005),(.032,.014,.024),m,.0036,deck)
            letter = ('A B C D E F','1 2 3 4 5 6','7 8 9 0 - +','OFF SET GO CLR ALT CUT')[j].split()[i]
            label(letter,(x,-.0317,z-.005),.009,ink if m in (amber,yellow) else paper,deck)
            if (i,j) in [(1,0),(2,3),(4,1),(0,3),(4,3),(2,2)]:
                rubs(deck,x,-.0312,z-.012,.015,6,copper)
    for side in (-1,1):
        pipe('Bail',[[(side*.131,.004,-.097),(side*.131,-.035,-.079),
                      (side*.131,-.035,.073),(side*.131,.015,.092)]],.0035,chrome,deck)


keyset(pivot('04 | Select',(-.008,.335,.681),None,(-.979,0,-.284)))
console = pivot('05 | Comms',(.344,.607,.789),None,(-.275,0,-.126))
box('Receiver',(0,.054,0),(.412,.139,.194),vinyl,.025,console)
box('Deck',(0,-.011,.006),(.378,.032,.152),enamel,.012,console)
screws(console,.359,.134,-.028)
box('Slot',(0,-.027,.026),(.288,.019,.063),ink,.007,console)
box('Insert',(-.015,-.036,.025),(.233,.015,.048),steel,.005,console)
label('PIPILAZIO     /     ORDINATA',(-.018,-.045,.025),.0124,paper,console)
for side in [-1,1]:
    dial(console,(side*.159,-.037,.029),.016)
for i in range(12):
    box('Dash vent',(.596+.0085*i,.685,.866),(.004,.064,.099),ink,.002,None,(-.289,0,0))


# The column carries the rolling crossbar. At full travel the grips still
# leave a clear slot to the horizon bar.
column = pivot('Pedestal',(-.352,.551,.647),None,(-.193,0,0))
# Keep the lower knee pockets clear on both sides of the steering bearing.
box('Casting',(0,.053,.025),(.141,.383,.12),crash,.032,column)
for j in range(14):
    box('Accordion',(0,.134-j*.016,.035),(.137,.011,.138),black,.005,column)
for side in [-1,1]:
    box('Carrier',(side*.062,.035,.075),(.038,.279,.061),steel,.014,column)
    for i in range(16):
        box('Return',(side*.063,.157-i*.014,.104),(.031,.006,.009),grip,.002,column)
drum('Bearing',(0,-.16,.002),.065,.165,black,column,Y,.008)
drum('Marker',(0,-.229,.002),.066,.008,copper,column,Y,.003)
drum("Control shaft",(0,-.249,.002),.025,.044,steel,column,Y,.005)
yoke = pivot('Yoke | roll',(-.352,.268 if driver_take else .282,.692))
pitch_axis = pivot('Yoke | pitch',zero,yoke)
if driver_take:
    # Leave the lower fingers a return path behind the grips.
    box('Moulded bridge',(0,0,-.012),(.238,.073,.05),grip,.022,pitch_axis)
else:
    box('Moulded bridge',(0,0,0),(.256,.081,.069),grip,.029,pitch_axis)
box('Crash bar',(0,-.037,.002),(.167,.047,.078),enamel,.018,pitch_axis)
for i in range(8):
    box('Cross rib',(0,-.061,.032-i*.008),(.141,.004,.0035),steel,.0016,pitch_axis)
box('Centre latch',(0,-.065,.004),(.043,.006,.039),crash,.002,pitch_axis)
label('P / O',(0,-.069,.005),.0094,paper,pitch_axis)

def contoured_grip(hand, sign, rail=False):
    """Profile in physical mm, measured across the driver's curled digits."""
    hand.scale = (.68,.66,.9)
    core = pivot('Grip core', (sign*.004/.68,-.003/.66,0),hand)
    core.scale = (1/.68,1/.66,1/.9)
    profile = [(9,-7),(16,-7),(16.5,0),(16.5,16),(19.5,25),(23.1,36),
               (24.8,49),(24.8,57),(22.8,67),(21.7,77),(21.7,84),(23,91)]
    if rail:
        profile += [(21,97),(15,105),(9,106)]
    else:
        profile += [(25,103),(25,114),(9,114)]
    turn('Palm sleeve', [(r*.001,z*.001) for r,z in profile], rubber,core,n=40)
    drum('Grip spindle',(0,0,.041),.011,.132 if rail else .165,steel,core,edge=.001)
    drum('Ferrule',(0,0,-.009),.016,.008,copper,core,edge=.001)
    if rail:
        drum('End stop',(0,0,.104),.015,.008,steel,core,edge=.003)
        return
    drum('Switch bezel',(0,0,.114),.026,.008,steel,core,edge=.002)
    box('Thumb guard',(0,.004,.127),(.058,.048,.033),enamel,.012,core)
    box('Rocker',(sign*.010,.004,.144),(.025,.034,.009),grip,.004,core)
    for j in range(5):
        box('Knurl',(sign*.010,-.009+j*.006,.149),(.021,.0018,.0014),steel,.0006,core)
    drum('Thumb',(sign*-.014,-.003,.145),.009,.009,red if sign==1 else warm,core,zero,.002)
    label('TRIM' if sign<0 else 'VECT',(0,-.0204,.129),.0066,paper,core)
    box('LED',(0,-.0205,.122),(.012,.001,.002),amber if sign==1 else mint,.0004,core)


for sign in [-1,1]:
    hand = pivot('Grip',(.109*sign,0,.024),pitch_axis,(-.409,sign*.164,0))
    if driver_take:
        contoured_grip(hand,sign)
        continue
    box('Heel',(0,0,.023),(.079,.078,.123),bakelite,.027,hand)
    box('Palm',(0,.007,.073),(.071,.071,.149),grip,.029,hand)
    box('Thumb guard',(0,-.014,.127),(.096,.082,.067),enamel,.022,hand)
    box('Escutcheon',(0,-.012,.115),(.097,.083,.011),steel,.005,hand)
    box('Pad',(0,-.042,.053),(.073,.036,.105),rubber,.017,hand)
    for j in range(7):
        for i in range(5-(j%2)):
            x = (i-2+(j%2)*.5)*.0102
            drum('Dimple',(x,-.0601,.021+.0105*j),.00358,.0011,ink,hand,Y,.00044,12)
    box('Rocker',(sign*.015,-.011,.162),(.041,.058,.018),grip,.007,hand)
    for j in range(6):
        box('Knurl',(sign*.015,-.031+j*.008,.171),(.034,.0022,.0025),steel,.001,hand)
    drum('Thumb',(sign*-.024,-.025,.162),.013,.013,red if sign==1 else warm,hand,zero,.003)
    label('TRIM' if sign<0 else 'VECT',(0,-.056,.134),.0081,paper,hand)
    box('LED',(sign*-.016,-.056,.124),(.009,.003,.002),amber if sign==1 else mint,.0008,hand)
    for side in (-1,1):
        drum('Cover bolt',(side*.03,-.053,.134),.0036,.007,steel,hand,Y,.001,6)
        pipe('Piping',[[(side*.031,-.058,.09),(side*.032,-.053,.1),
                        (side*.041,-.047,.112),(side*.042,-.048,.14),
                        (side*.035,-.05,.148)]],.0022,copper,hand)
    rubs(hand,sign*-.011,-.0552,.144,.034,19,copper)
    rubs(hand,.001,-.0603,.093,.034,8,warm)
    box('Trigger',(0,.048,.101),(.039,.027,.05),steel,.008,hand,(.215,0,0))
motion(yoke,1,[(1,0),(120,0),(158,11),(198,0),(240,0)])
motion(pitch_axis,0,[(f,deg*.29) for f,deg in pitch])

if driver_take:
    # The control slides into the dash before either knee crosses the sill.
    for f, y in ((1,.447),(112,.447),(138,.268),(288,.268),(314,.447),(425,.447)):
        yoke.location.y = y
        yoke.keyframe_insert('location',index=1,frame=f)
    # The steering shaft nests inside its outer bearing.
    for name in ('Bearing','Marker','Control shaft'):
        ob = next(o for o in column.children if o.name.split('.')[0]==name)
        for f, v in ((1,.128),(112,.128),(138,0),(288,0),(314,.128),(425,.128)):
            ob.location.y += v
            ob.keyframe_insert('location',index=1,frame=f)
            ob.location.y -= v

# Forward facing guarded switches, left wrist rest and emergency release.
bank = pivot('06 | Service',(-.658,.39 if driver_take else .23,.626),None,(-1,.02,.16))
bank.scale = (.8,.87,.82)
# A cantilever joins the switch pack and the breaker panel to the dash beam.
box('Console spine',(-.662,.47,.565),(.052,.45,.044),black,.008)
box('Console shoe',(-.659,.266,.585),(.085,.074,.047),steel,.009)
box('Breaker foot',(-.662,.336,.661),(.045,.046,.173),black,.007)
for y in (.266,.336):
    drum('Console nut',(-.696,y,.57),.009,.028,copper,None,X,.001,6)
box('Wrist panel',(0,0,0),(.161,.051,.211),black,.015,bank)
screws(bank,.135,.186,-.027)
for row in range(3):
    for i in range(4):
        x, z = -.046+i*.03,.059-.053*row
        drum('Bush',(x,-.028,z),.0097,.013,steel,bank,Y,.001)
        drum('Toggle',(x,-.046,z),.0038,.032,chrome,bank,(pi/2+(.36 if i!=row else -.36),0,0),.0013)
        box('Legend',(x,-.026,z-.018),(.018,.002,.005),mint if row==1 else paper,.0005,bank)
for j in [-1,1]:
    if driver_take:
        pedal = pivot('Foot control',(-.365+j*.125,.775,.268),None,(-.44,0,0))
        box('Pedal lever',(0,.096,.042),(.031,.18,.029),black,.005,pedal)
        box('Foot plate',zero,(.114,.035,.159),steel,.013,pedal)
        for i in range(6):
            box('Pedal grip',(0,-.019,.025*i-.062),(.104,.005,.011),grip,.002,pedal)
    else:
        box('Foot plate',(-.352+j*.092,.899,.368),(.104,.063,.152),steel,.016,None,(-.565,0,0))
        for i in range(5):
            box('Pedal grip',(-.352+j*.092,.841+i*.013,.346+i*.019),(.094,.007,.008),ink,.002)

# The right-hand data tube sits in a bolted U-cradle. Cloth-covered leads
# turn back to the lower comms rack through a rubber gland.
for side in (-1,1):
    x = side*.115
    box('Tube saddle',(x,.036,-.017),(.012,.088,.211),enamel,.006,aux)
    box('Retainer',(x,-.009,-.017),(.012,.011,.181),bakelite,.003,aux)
    for z in [-.086,.056]:
        drum('Tube hex',(x,-.017,z),.0049,.009,steel,aux,Y,.001,6)
    box('Protector',(side*.094,-.005,.018),(.003,.006,.116),copper,.001,aux)
rubs(aux,-.019,-.0009,-.106,.126,26,steel)
box('Loom socket',(.126,.547,.879),(.107,.086,.071),enamel,.011)
for i in range(4):
    x = .088+i*.021
    y = .53+i*.003
    z = .906+i*.009
    drum('Plug',(x,y,z-.01),.014,.03,bakelite,None,zero,.002)
    drum('Cable nut',(x,y,z+.003),.012,.012,copper,None,zero,.002,8)
    cable = [(x,y,z+.015),(x+.001,y,z+.045)]
    for j in range(1,13):
        a = j*pi/24
        cable.append((x+.001+.059*(1-cos(a)),y+.017*(1-cos(a)),z+.045+.059*sin(a)))
    cable += [(x+.102,y+.029,z+.1),(x+.148,y+.047,z+.079),
              (x+.175,y+.069,z+.039),(x+.184,y+.088,z-.043)]
    pipe('Braided harness',[cable],.0083,grip if i!=2 else bakelite)
    for j in range(4):
        drum('Strain relief',(x+.001,y,z+.01+j*.006),.0098,.003,black,None,zero,.001,16)
    for j in range(4,12,3):
        p = cable[j]
        drum('Insulator',p,.009,.006,copper if i==1 else black,None,(0,(j-1)*pi/24,0),.001,16)
box('Loom anchor',(.255,.601,.916),(.159,.094,.077),enamel,.012)
for j in range(13):
    box('Sink fin',(.194+j*.0104,.588,.953),(.006,.08,.027),black,.002)
for i in range(5):
    x = -.133+i*.057
    box('Tuner bed',(x,-.042,-.035),(.052,.012,.033),ink,.004,console)
    for j in range(3):
        box('Tuner reed',(x-.016+j*.016,-.052,-.035),(.013,.015,.023),
            yellow if (j+i)%5==1 else enamel,.002,console)
        box('Tuner tick',(x-.016+j*.016,-.061,-.036),(.008,.002,.003),
            mint if i==1 and j==0 else paper,.0005,console)
label('UHF    03    /    119.7',(-.018,-.048,.012),.008,amber,console)
rubs(console,-.015,-.044,.044,.203,19,copper)

# Detented recorder below the flight display and a folded heat shield.
box('Flight recorder',(0,.012,-.128),(.333,.09,.057),enamel,.006,primary)
box('Recorder bezel',(-.012,-.035,-.127),(.222,.011,.039),bakelite,.004,primary)
for j in range(26):
    box('Cassette vent',(-.109+.005*j,-.042,-.127),
        (.0031,.005,.027),ink,.001,primary)
for side in (-1,1):
    dial(primary,(side*.141,-.038,-.128),.0164,bakelite)
for j in range(5):
    box('Relay glass',(.034+.012*j,-.043,-.126),(.008,.004,.013),
        [amber,yellow,mint,green,green][j],.001,primary)
for j in range(7):
    box('Casing fin',(-.189,.018+.0074*j,-.005),(.011,.004,.126),enamel,.001,primary)
rubs(primary,.005,-.0297,.091,.331,36,warm)
for sign in [-1,1]:
    box('Bus handle',(sign*.165,-.016,-.038),(.006,.012,.072),enamel,.003,primary)
    for z in [.004,-.078]:
        drum('Stud',(sign*.165,-.018,z),.0048,.008,chrome,primary,Y,.001,6)

# Guarded supply cut-out, a replaceable inspection tag and heavy conduit.
for sign in [-1,1]:
    x = sign*.082
    pipe('Switch fence',[[(x,-.013,-.147),(x,-.036,-.129),(x,-.036,-.026),
                           (x,-.024,-.012),(x,-.013,-.012)]],.0035,steel,left)
    for z in [-.145,-.018]:
        drum('Fence nut',(x,-.017,z),.006,.008,copper,left,Y,.001,6)
    for i in range(8):
        box('Rheostat slot',(sign*.074,-.016,.011+.011*i),(.012,.004,.004),ink,.001,left)
box('Mains strip',(0,-.019,.123),(.104,.009,.016),bakelite,.002,left)
label('PROXIMITY    /   01',(0,-.024,.123),.0088,mint,left)
for j in range(4):
    x = -.052+j*.031
    box('Status flag',(x,-.028,-.167),(.024,.008,.005),
        [copper,amber,green,mint][j],.001,left)
box('Relay block',(.105,.015,-.093),(.043,.063,.159),enamel,.006,left)
for z in [-.15,-.015]:
    drum('Relay tie',(.105,-.018,z),.0049,.01,steel,left,Y,.0008,6)
for j in range(3):
    z = -.045-.035*j
    drum('Breaker',(.105,-.025,z),.011,.018,bakelite,left,Y,.003)
    drum('Fuse cap',(.105,-.037,z),.009,.014,red if j==2 else yellow,left,Y,.0015,12)
    rail(left,.105,-.045,z,.009,.002,ink)
rubs(left,-.02,-.0144,-.13,.104,24,copper)
for i in range(3):
    pipe('Bus line',[[(-.032+.022*i,.013,.115),(-.032+.022*i,.013,.154),
                     (-.021+.022*i,.027,.174),(.005+.022*i,.062,.16),
                     (.065+.023*i,.124,.142),(.102+.023*i,.188,.079),
                     (.162+.023*i,.271,.001)]],.009,grip,left)
    drum('Boot',(-.032+.022*i,.013,.144),.011,.023,steel,left,zero,.002,8)

# Protect the two channels most likely to be bumped by the operator's cuff.
for x in (-.061,-.03):
    pipe('Safety cover',[[(x,-.023,.035),(x,-.066,.037),(x,-.071,.079),(x,-.025,.086)]],
         .0025,red,bank)
box('Service tag',(0,-.027,-.084),(.077,.004,.022),yellow,.002,bank)
label('MX  28   /   09  76',(0,-.03,-.084),.0095,ink,bank)
for side in [-1,1]:
    x = side*.074
    pipe('Bail handle',[[(x,0,-.09),(x,-.048,-.076),(x,-.048,.071),
                          (x,-.003,.084)]],.0042,steel,bank)
    rubs(pitch_axis,side*.044,-.0632,.023,.036,6,steel)
