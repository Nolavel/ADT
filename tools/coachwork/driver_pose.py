"""A contact-driven blocking pass on the ADT skin. Coordinates in metres, +Y forward."""
from math import radians, sqrt
from mathutils import Vector as V, Quaternion, Matrix

X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))


def turn(axis, angle):
    return Quaternion(axis, radians(angle))


def frame(a, b):
    a = a.normalized()
    c = a.cross(b).normalized()
    return Matrix((a,c.cross(a),c)).transposed().to_quaternion()


def swing(direction, pole, target, guide):
    return frame(target,guide) @ frame(direction,pole).inverted()


def track(t, rows):
    """Monotone cubic between the keys. Flat intervals pin a sole to its support."""
    if t <= rows[0][0]:
        return rows[0][1:]
    if t >= rows[-1][0]:
        return rows[-1][1:]
    j = next(i for i,k in enumerate(rows) if k[0] > t)
    a, b = rows[j-1:j+1]
    width = b[0]-a[0]
    u = (t-a[0])/width

    def tangent(i,k):
        if not 0 < i < len(rows)-1:
            return 0
        x,y,z = rows[i-1:i+2]
        l = (y[k]-x[k])/(y[0]-x[0])
        r = (z[k]-y[k])/(z[0]-y[0])
        return 2*l*r/(l+r) if l*r > 0 else 0

    return [a[k]+u*u*(3-2*u)*(b[k]-a[k])+width*u*(1-u)*
            ((1-u)*tangent(j-1,k)-u*tangent(j,k)) for k in range(1,len(a))]


# Hip translation, pelvic yaw, upper-body yaw, inclination, gaze yaw and nod.
BODY = [
 (1,-2.110,-.408,.594,-83,-95,-2,-118,-22),
 (12,-2.110,-.408,.594,-83,-95,-2,-118,-22),
 (27,-2.036,-.369,.576,-82,-81,-3,-66,4),
 (34,-1.990,-.353,.558,-80,-75,-4,-62,-4),
 (40,-1.922,-.329,.565,-77,-72,-5,-61,-12),
 (50,-1.620,-.218,.530,-71,-66,-13,-58,-22),
 (57,-1.445,-.166,.525,-66,-62,-17,-55,-24),
 (61,-1.358,-.130,.522,-62,-62,-23,-52,-27),
 (68,-1.248,-.107,.610,-43,-54,-29,-40,-33),
 (74,-1.200,-.150,.625,-25,-39,-27,-34,-34),
 (81,-1.062,-.235,.577,-12,-25,-35,-27,-37),
 (88,-.918,-.251,.531,-6,-40,-52,-31,-49),
 (94,-.765,-.224,.525,3,-36,-52,-32,-48),
 (100,-.615,-.205,.487,9,-28,-49,-31,-46),
 (108,-.476,-.147,.422,11,-22,-39,-19,-38),
 (115,-.391,-.113,.364,8,-16,-27,-9,-32),
 (120,-.367,-.112,.329,5,-12,-21,-5,-28),
 (125,-.365,-.119,.321,0,-4,2,-6,-21),
 (131,-.365,-.119,.336,0,-2,12,-4,-13),
 (138,-.365,-.117,.333,0,0,17,0,-6),
 (150,-.365,-.117,.337,0,0,20,0,-3),
]
# Ankle position, boot yaw, toe pitch and knee yaw.
SOLE_L = [
 (1,-2.113,-.267,-.197,-79,0,-75),
 (34,-2.113,-.267,-.197,-79,0,-75),
 (38,-1.93,-.181,-.138,-75,6,-62),
 (42,-1.761,-.124,-.197,-62,0,-57),
 (48,-1.761,-.124,-.197,-62,0,-57),
 (55,-1.513,-.052,.156,-50,3,-50),
 (61,-1.210,.012,.103,-24,0,-34),
 (92,-1.210,.012,.103,-24,0,-33),
 (98,-1.199,.088,.316,-7,0,-18),
 (102,-1.027,.135,.525,11,0,3),
 (109,-.782,.142,.536,20,0,11),
 (116,-.535,.238,.454,17,4,11),
 (122,-.471,.394,.334,12,10,11),
 (139,-.490,.514,.286,0,14,8),
]
SOLE_R = [
 (1,-2.089,-.530,-.197,-94,0,-98),
 (21,-2.089,-.530,-.197,-94,0,-98),
 (28,-1.936,-.498,-.142,-90,6,-91),
 (34,-1.770,-.388,-.197,-76,0,-88),
 (47,-1.770,-.388,-.197,-76,0,-79),
 (51,-1.759,-.385,-.1825,-76,-6,-78),
 (56,-1.731,-.378,-.145,-76,-18,-78),
 (61,-1.703,-.371,-.1169,-76,-28,-78),
 (66,-1.466,-.466,.116,-66,4,-78),
 (70,-1.237,-.572,.343,-66,5,-77),
 (74,-.932,-.405,.554,-53,4,-70),
 (78,-.683,-.174,.550,-34,1,-65),
 (82,-.521,.014,.458,-12,1,-60),
 (87,-.468,.219,.373,0,4,-55),
 (92,-.381,.289,.263,0,6,-25),
 (106,-.381,.289,.263,0,6,-21),
 (114,-.248,.390,.302,0,8,-14),
 (121,-.240,.514,.286,0,14,-8),
]

# Free wrist paths. The right hand goes in first. Blend to each moving grip.
LEFT = [
 (1,-2.090,-.121,.590), (31,-1.902,-.079,.596),
 (49,-1.323,.102,.755),(57,-1.106,.340,.948),
 (61,-.995,.445,.939),(67,-.965,.477,.898),
 (97,-.965,.477,.898),(105,-.925,.310,1.041),
 (110,-.869,.221,1.018), (119,-.720,.188,.936),
 (129,-.640,.056,.818), (138,-.565,.025,.778)]
RIGHT = [
 (1,-2.051,-.675,.608),(31,-1.705,-.565,.632),
 (49,-1.295,-.396,.635),(62,-.818,-.33,.727),
 (72,-.593,-.181,.972),(79,-.368,-.079,.948),(89,-.142,-.070,.748),
 (104,-.052,.068,.664),(113,-.097,.049,.644),
 (128,-.126,.073,.723),(135,-.112,-.006,.805)]


# The transverse slide locks to the fascia before the first foot leaves the dock.
# Local grip axes point down, inboard and aft respectively.
RAIL = Matrix(((0,.66,0,-.866),(0,0,-.90,.548),(-.68,0,0,.80),(0,0,0,1)))


class Driver:
    def __init__(self, rig, parents):
        self.rig, self.parents = rig, parents
        self.rest = {b.name:b.head_local.copy() for b in rig.data.bones}
        self.basis = {b.name:b.matrix_local.to_quaternion() for b in rig.data.bones}
        self.previous = {}
        self.samples = {}
        self.errors = {}

    def chain(self, names, start, goal, pole, ref, lateral, tag):
        a,b,c = names
        u,v = self.rest[b]-self.rest[a], self.rest[c]-self.rest[b]
        delta = goal-start
        d = min(delta.length, u.length+v.length-.00001)
        n = delta.normalized()
        self.errors[tag] = max(self.errors.get(tag,0),delta.length-d)
        along = (d*d+u.length_squared-v.length_squared)/(2*d)
        across = sqrt(max(0,u.length_squared-along*along))
        bend = (pole-n*pole.dot(n)).normalized()
        mid = along*n+across*bend
        self.q[a] = swing(u,ref,mid,lateral)
        self.q[b] = swing(v,ref,n*d-mid,lateral)
        return start+n*d

    def pose(self, t, f, grips):
        rest = self.rest
        q = self.q = {'Root':Quaternion()}
        x,y,z,hips,body,lean,yaw,nod = track(t,BODY)
        if f>150:
            yaw += track(f,[(150,0),(175,-3),(197,-11),(211,7),(225,3),(248,0),(267,0)])[0]
        if f>260:
            # Look towards the deck before stepping out and clear the
            # scanner at the end of the exit, without requesting access.
            yaw += track(f,[(260,0),(294,24),(322,7),(339,0),(372,19),(401,13),(425,38)])[0]
            nod += track(f,[(260,0),(285,-8),(311,0),(380,0),(403,3),(425,22)])[0]
        roll = track(t,[(36,0),(48,-3),(56,-5),(62,2),(69,6),(81,1),
                        (91,-3),(97,-5),(111,3),(123,1),(134,0)])[0]
        if f>280:
            # Lean out to find the support before lifting off the squab.
            x += track(t,[(69,0),(92,-.012),(109,-.017),(120,0)])[0]
            lean += track(t,[(50,0),(71,3),(86,0),(113,-4),(120,0),(138,0)])[0]
        pos = V((x,y,z))
        q['Hips'] = turn(Z,hips) @ turn(Y,roll) @ turn(X,lean*.37)
        q['Spine'] = turn(Z,(hips+body)/2) @ turn(X,lean*.90)
        q['Chest'] = q['UpperChest'] = turn(Z,body) @ turn(Y,-roll*.82) @ turn(X,lean*1.09)
        q['Neck'] = turn(Z,(yaw+body)/2) @ turn(X,(lean+nod)*.5)
        q['Head'] = turn(Z,yaw) @ turn(X,nod)
        chest = pos.copy()
        for a,b in [('Hips','Spine'),('Spine','Chest'),('Chest','UpperChest')]:
            chest += q[a] @ (rest[b]-rest[a])
        self.mount = Matrix.Translation(chest) @ q['UpperChest'].to_matrix().to_4x4()
        for sign,prefix,feet,wrist in [(-1,'Left',SOLE_L,LEFT),(1,'Right',SOLE_R,RIGHT)]:
            foot = list(track(t,feet))
            if sign>0 and 47<t<=61:
                # Roll about the ball, then the toe. The lowest point changes
                # as the rigid sole tips, even with the tip held still in XY.
                rocking = turn(X,foot[4])
                contacts = [V((0,-.0214,-.1024)), V((0,.1643,-.100)), V((0,.2098,-.0943))]
                foot[2] = -.29855 - min((rocking @ v).z for v in contacts)
                shift = turn(Z,foot[3]) @ (contacts[-1] - rocking @ contacts[-1])
                foot[0],foot[1] = -1.770+shift.x, -.388+shift.y
            origin = pos+q['Hips'] @ (rest[prefix+'UpperLeg']-rest['Hips'])
            spread = (track(t,[(91,0),(99,17),(109,29),(118,21),(133,0)])[0] if sign<0
                      else track(t,[(87,0),(95,-18),(106,-10),(118,0)])[0])
            knee = turn(Z,foot[5]+spread)
            pole = knee@Y + Z*track(t,[(55,.05),(72,.47),(96,.93),(109,1.8),(126,3)])[0]
            # Turn the knee about the hip-to-ankle line. Preserve the limb
            # lengths while clearing the other leg and the chest pouch.
            if sign<0:
                bend = track(t, [(89,0),(96,-10),(102,-29),(110,-34),(117,-32),
                                 (121,-30),(124,-20),(130,0)])[0]
            else:
                bend = track(t, [(64,0),(71,25),(75,47),(81,27),(85,23),(91,21),
                                 (98,26),(106,30),(112,35),(118,30),(126,0)])[0]
            pole = turn((V(foot[:3])-origin).normalized(),bend) @ pole
            self.chain([prefix+k for k in ('UpperLeg','LowerLeg','Foot')],
                       origin,V(foot[:3]),pole,X,knee@X,prefix+' ankle')
            q[prefix+'Foot'] = turn(Z,foot[3]) @ turn(X,foot[4]) @ turn(Z,14*sign)

            # Shoulder girdle, elbow pole and palm. Use the original phalanges.
            reach = track(t,[(1,0),(50,1),(94,1),(117,.4),(141,1)])[0]
            clavicle = q['UpperChest'] @ turn(Z,sign*reach*12)
            q[prefix+'Shoulder'] = clavicle
            start = chest+q['UpperChest']@(rest[prefix+'Shoulder']-rest['UpperChest'])
            start += clavicle@(rest[prefix+'UpperArm']-rest[prefix+'Shoulder'])
            support = sign<0 and t<119
            if support:
                g = RAIL
                grip = track(t,[(55,0),(61,1),(98,1),(108,0)])[0]
                align = track(t,[(46,0),(58,1),(101,1),(114,0)])[0]
                curl = track(t,[(56,0),(61,1),(98,1),(103,0)])[0]
            else:
                g = grips[sign]
                delay = 0 if sign>0 else 2
                grip = track(t-delay,[(127,0),(140,1)])[0]
                align = track(t-delay,[(118,0),(131,1)])[0]
                curl = track(t-delay,[(135,0),(140,1)])[0]
            wrist_pos = V(track(t,wrist)).lerp(g @ V((sign*.089,-.116,.065)),grip)
            if support:
                # Clear the near side of the sleeve with the little finger
                # between the sampled poses. Settle before the push-off.
                wrist_pos.z += track(t,[(55,0),(58,.015),(59,.017),(60,.010),(61,0)])[0]
            limb = [prefix+k for k in ('UpperArm','LowerArm','Hand')]
            rotor = turn(Z,body)
            pole = rotor @ V((sign*.52,-.72,-1.02))
            if sign == 1:
                lift = V(track(t, [(54,.05,-.78,-1),(63,.44,-1,-.39),(70,.45,-1,.20),
                                   (77,.56,-.72,.65),(86,.39,-.85,-.59),(98,.66,-.62,-.94)]))
                pole = pole.lerp(lift,track(t,[(50,0),(60,1),(90,1),(99,0)])[0])
            self.chain(limb,start,wrist_pos,pole,X,rotor@X,prefix+' wrist')
            hand = prefix+'Hand'
            axis = rest[prefix+'MiddleProximal']-rest[hand]
            upper = rest[prefix+'IndexProximal']-rest[prefix+'LittleProximal']
            free = swing(axis,upper,rotor@V((sign*.015,.33,-1)),rotor@Y)
            hold = g.to_quaternion() @ swing(axis,upper,Y,Z)
            q[hand] = free.slerp(hold,align)
            # Each fingertip closes at a different radius. Oppose the thumb
            # across the pad instead of driving it through the switch casing.
            world = g.to_quaternion()
            for name,angles in [('Thumb',(55,53,64)),('Index',(24,76,124)),
                                ('Middle',(22,74,121)),('Ring',(18,65,112)),('Little',(9,53,95))]:
                segments = ['Metacarpal','Proximal','Distal'] if name=='Thumb' else [
                    'Proximal','Intermediate','Distal']
                for suffix,angle in zip(segments,angles):
                    amount = align if name == 'Thumb' else curl
                    close = world @ turn(Z,sign*angle*amount) @ world.inverted()
                    q[prefix+name+suffix] = close @ q[hand]
        return pos-rest['Hips']

    def bake(self, frame_no, offset):
        self.samples.setdefault(('Root','location'),[]).append(tuple(offset))
        for name, delta in self.q.items():
            if name == 'Root':
                continue
            parent = self.parents[name]
            base = self.basis[name]
            q = base.inverted() @ self.q[parent].inverted() @ delta @ base
            if name in self.previous and q.dot(self.previous[name]) < 0:
                q.negate()
            self.previous[name] = q
            self.samples.setdefault((name,'rotation_quaternion'),[]).append(tuple(q))

    def finish(self):
        import bpy
        self.rig.animation_data_create()
        action = bpy.data.actions.new('PO22 | Board, steer and disembark')
        self.rig.animation_data.action = action
        for (name,attr), keys in self.samples.items():
            path = self.rig.pose.bones[name].path_from_id(attr)
            for axis, channel in enumerate(zip(*keys)):
                curve = action.fcurves.new(path,index=axis,action_group=name)
                curve.keyframe_points.add(len(channel))
                data = [v for f, val in enumerate(channel,1) for v in (f,val)]
                curve.keyframe_points.foreach_set('co',data)
                for p in curve.keyframe_points:
                    p.interpolation = 'LINEAR'
                curve.update()
