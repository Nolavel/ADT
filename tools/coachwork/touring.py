"""Two-seat trim and the backs of the vector bays. Invoked by flight.py."""

deck = surface('Load deck',(.058,.074,.076),.77,grain=384)
olive = surface('Waxed canvas',(.188,.145,.081),.72,grain=244)
strap = surface('Herringbone',(.099,.087,.056),.69,grain=525)
piping = surface('Binding',(.222,.202,.151),.5)
twill = surface('Woven seat panel',(.069,.078,.091),.68,grain=471)
# The floor pan drops between the sills. Fade the recess out before
# the engine carriers, keeping the outer shut lines and skirt untouched.
shell = b.data.objects['Pressing Fixed'].data
for vert in shell.vertices:
    x,y,z = map(abs,vert.co)
    if z < .27:
        a = min(1,max(0,(.702-x)/.167),max(0,(1.2-y)/.34))
        vert.co.z -= a*a*(3-2*a)*max(0,z-.112)
shell.update()
box('Tunnel floor',(0,-.01,.137),(1.103,1.89,.034),ink,.016)
for x in (-.49,-.24):
    box('Heel rest',(x,.511,.1645),(.122,.157,.021),grip,.01)
box('Aft stop', (0,-1.04,.568), (1.296,.197,.777), crash,.06)
box('Toe box', (0,.96,.55), (1.298,.184,.83), crash,.032)
box('Upper beam', (0,.861,.856), (1.369,.254,.171), crash,.058)
box('Lower beam', (0,.796,.673), (1.423,.232,.239), vinyl,.045)
box('Parcel shelf', (0,-1.197,.915), (1.51,.45,.082), vinyl,.035)
for side in (-1,1):
    box('Threshold', (side*.703,0,.228), (.133,1.803,.182),steel,.021)
    box('Step', (side*.728,0,.326), (.08,1.73,.015), black,.005)
    for j in range(3):
        box('Step groove', (side*(.706+j*.02),0,.335), (.004,1.55,.002),chrome,.0008)
    for sy in (-1,1):
        box('Jamb', (side*.716,sy*.923,.638), (.131,.014,.576),crash,.031)
    root = pivot('Seat '+('L' if side<0 else 'R'),(side*.365,-.082,.188))
    for j in (-1,1):
        box('Slide',(j*.161,0,-.029),(.057,.528,.036),black,.009,root)
        box('Shoe',(j*.161,-.028,-.023),(.034,.459,.024),steel,.008,root)
    box('Squab',(0,0,.012),(.518,.476,.119),vinyl,.046,root)
    back = pivot('Back',(0,-.228,.02),root,(rad(20),0,0))
    box('Pan',(0,0,.342),(.478,.083,.678),crash,.04,back)
    for j in (-1,1):
        box('Bolster',(j*.207,.057,.31),(.093,.124,.55),vinyl,.045,back)
        box('Side roll',(j*.219,0,.039),(.078,.431,.067),vinyl,.032,root)
        pipe('Welt',[[(j*.168,.089,.091),(j*.168,.089,.536)]],.002,strap,back)
        drum('Seat hinge',(j*.234,.012,.069),.066,.027,black,back,X,.005)
        drum('Seat adjuster',(j*.251,.012,.069),.032,.009,steel,back,X,.003)
        box('Neck post',(j*.091,0,.708),(.022,.024,.143),chrome,.006,back)
    for i in range(9):
        box('Flute',(0,.074,.097+i*.062),(.337,.081,.062),twill,.017,back)
    box('Restraint',(0,.06,.794),(.291,.157,.187),vinyl,.044,back)
    box('Buckle',(-side*.263,-.089,.094),(.03,.065,.073),black,.008,root)
    box('Eject',(-side*.263,-.089,.131),(.023,.044,.006),red,.002,root)
box('Spine',(0,.12,.262),(.15,1.21,.259),crash,.033)
box('Armrest',(0,-.116,.426),(.151,.398,.078),vinyl,.032)

# Open, carpeted transverse well. The bag is a removable size reference.
current = group('Luggage')
box('Boot tray',(0,-.676,.223),(1.276,.52,.075),deck,.028)
box('Luggage lip',(0,-.424,.301),(1.286,.046,.166),crash,.019)
box('Lip cap',(0,-.424,.384),(1.253,.051,.013),steel,.005)
for side in (-1,1):
    box('Boot lining',(side*.631,-.675,.428),(.052,.508,.485),crash,.022)
    for i in range(4):
        box('Scuff runner',(side*(.07+i*.142),-.68,.263),(.042,.421,.011),grip,.005)
    for y in (-.502,-.865):
        drum('Tie down socket',(side*.551,y,.261),.038,.011,steel,None,zero,.003)
        pipe('Tie down',[[(side*.57,y,.267),(side*.57,y,.3),
                         (side*.53,y,.3),(side*.53,y,.267)]],.004,copper)
    box('Boot lamp',(side*.48,-.934,.665),(.118,.024,.037),black,.009)
    box('Boot diffuser',(side*.48,-.918,.665),(.092,.009,.018),amber,.003)
for i in range(12):
    box('Bulkhead rib',((i-5.5)*.094,-.942,.56),(.022,.013,.437),black,.006)
bag = pivot('Reference holdall',(.255,-.683,.384),None,(0,0,.032))
box('Weekend bag',zero,(.488,.281,.238),olive,.075,bag)
box('Zip flap',(0,.006,.103),(.423,.163,.044),olive,.02,bag)
pipe('Zipper',[[(-.198,.039,.126),(.186,.039,.126)]],.003,black,bag)
for j in (-1,1):
    box('Patch pocket',(j*.244,0,-.016),(.041,.205,.118),strap,.018,bag)
    for side in (-1,1):
        box('Carry web',(j*.146,.14*side,-.012),(.039,.009,.091),strap,.004,bag)
        pipe('Handle',[[(j*.146,side*.139,.031),(j*.146,side*.119,.095),
                        (j*.13,side*.062,.146),(j*.063,side*.017,.183)]],.011,strap,bag)
    box('Belt',(j*.15,0,.125),(.047,.205,.011),strap,.004,bag)
    box('Belt clamp',(j*.15,-.054,.134),(.054,.025,.009),steel,.003,bag)
    box('Belt tongue',(j*.15,-.055,.139),(.032,.013,.006),black,.002,bag)
box('Grip sleeve',(0,0,.182),(.156,.056,.034),grip,.015,bag)
box('Luggage tag',(-.041,-.143,-.016),(.086,.008,.044),piping,.004,bag)
label('PO  21',(-.041,-.148,-.016),.018,ink,bag)


def wheelhouse(key, side, y):
    # Build out from the actual blind wall (|X|=.662). The well axis is
    # 34 mm below the trunnion. Keep the liner concentric with the bore.
    root = pivot('Arch shield '+key,(side*.662,y,.375))
    bore = pivot('Duct liner',(0,0,-.034),root)
    for j in range(-6,7):
        panel = pivot('Heat sector',(0,0,0),bore,(-j*.229,0,0))
        box('Heat guard',(side*.081,0,.432),(.158,.095,.015),crash,.006,panel)
        box('Guard lip',(side*.154,0,.422),(.015,.093,.011),steel,.003,panel)
        for k in (-1,1):
            drum('Liner fastener',(side*.143,k*.031,.422),.005,.01,chrome,panel,zero,.001,6)
    for j in range(-3,4):
        arm = pivot('Recess rib',(0,0,0),root,(-j*.53,0,0))
        box('Cradle rib',(side*.014,0,.268),(.026,.038,.263),steel,.007,arm)
        box('Rib facing',(side*.028,0,.229),(.008,.027,.156),black,.003,arm)
        for z in (.173,.265):
            drum('Keeper',(side*.034,0,z),.008,.009,chrome,arm,X,.0015,6)
        box('Cable clip',(side*.048,0,.352),(.048,.02,.068),black,.004,arm)
        box('Clip band',(side*.073,0,.352),(.005,.022,.070),steel,.002,arm)
    for radius,m in [(.368,copper),(.336,black)]:
        line = [(side*.053,radius*sin(j*.032),radius*cos(j*.032)) for j in range(-58,59)]
        pipe('Return manifold',[line],.009,m,root)
        for i in (-1,1):
            a = i*1.856
            plug = pivot('Connector',(side*.053,radius*sin(a),radius*cos(a)),root,(-a,0,0))
            drum('Ferrule',zero,.014,.033,steel,plug,Y,.002,8)
            drum('Witness ring',(0,.008,0),.0145,.005,warm,plug,Y,.001)
            box('Line block',(-side*.019,i*.018,0),(.059,.023,.024),black,.004,plug)
