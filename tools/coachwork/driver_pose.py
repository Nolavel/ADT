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
 (40,-1.922,-.329,.565,-77,-72,-5,-61,-12),
 (50,-1.620,-.218,.530,-71,-66,-13,-58,-22),
 (61,-1.375,-.16,.55,-64,-61,-22,-53,-26),
 (72,-1.215,-.18,.578,-35,-63,-35,-44,-36),
 (81,-1.062,-.196,.559,-15,-66,-50,-45,-47),
 (90,-.864,-.199,.551,-6,-63,-52,-36,-41),
 (99,-.652,-.164,.530,2,-48,-47,-28,-36),
 (108,-.491,-.128,.442,10,-34,-38,-14,-31),
 (116,-.381,-.101,.362,7,-15,-24,-8,-26),
 (123,-.365,-.117,.324,0,-4,-5,-6,-27),
 (138,-.365,-.117,.333,0,0,17,0,-6),
 (150,-.365,-.117,.337,0,0,20,0,-3),
]
# Ankle position, boot yaw, toe pitch and knee yaw.
SOLE_L = [
 (1,-2.113,-.267,-.197,-79,0,-75),
 (30,-2.113,-.267,-.197,-79,0,-75),
 (35,-1.93,-.181,-.138,-75,6,-62),
 (40,-1.761,-.124,-.197,-62,0,-57),
 (48,-1.761,-.124,-.197,-62,0,-57),
 (55,-1.513,-.052,.156,-50,3,-50),
 (61,-1.210,.012,.103,-24,0,-34),
 (92,-1.210,.012,.103,-24,0,-33),
 (98,-1.199,.088,.316,-15,0,-18),
 (102,-1.027,.135,.525,-10,0,3),
 (109,-.782,.142,.52,-3,0,11),
 (116,-.535,.238,.443,1,4,11),
 (122,-.471,.394,.334,0,10,11),
 (139,-.490,.514,.286,0,14,8),
]
SOLE_R = [
 (1,-2.089,-.530,-.197,-94,0,-98),
 (21,-2.089,-.530,-.197,-94,0,-98),
 (28,-1.936,-.498,-.142,-90,6,-91),
 (34,-1.777,-.406,-.197,-84,0,-82),
 (43,-1.777,-.406,-.197,-84,0,-82),
 (47,-1.647,-.354,-.149,-78,6,-80),
 (51,-1.520,-.280,-.197,-76,0,-78),
 (61,-1.520,-.280,-.197,-76,0,-78),
 (67,-1.444,-.482,.238,-63,-5,-76),
 (72,-1.148,-.511,.553,-65,2,-62),
 (77,-.777,-.344,.565,-50,4,-54),
 (82,-.572,-.082,.514,-12,1,-42),
 (87,-.473,.212,.385,0,4,-28),
 (92,-.381,.289,.263,0,6,-25),
 (106,-.381,.289,.263,0,6,-21),
 (114,-.248,.390,.302,0,8,-14),
 (121,-.240,.514,.286,0,14,-8),
]

# Free wrist paths. The right hand goes in first. Blend to each moving grip.
LEFT = [
 (1,-2.090,-.121,.590), (31,-1.902,-.079,.596),
 (49,-1.323,.102,.755), (62,-.859,.275,.899),
 (83,-.87,.292,.931), (96,-.918,.298,1.07),
 (108,-.872,.273,1.04), (119,-.777,.188,.936),
 (129,-.640,.056,.818), (138,-.565,.025,.778)]
RIGHT = [
 (1,-2.051,-.675,.608),(31,-1.705,-.565,.632),
 (49,-1.295,-.396,.635),(62,-.818,-.33,.727),
 (72,-.73,-.23,.986),(79,-.504,-.186,.982),(89,-.176,-.149,.722),
 (104,-.079,-.072,.651),(113,-.097,.049,.644),
 (128,-.126,.073,.723),(135,-.112,-.006,.805)]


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
        pos = V((x,y,z))
        q['Hips'] = turn(Z,hips) @ turn(X,lean*.37)
        q['Spine'] = turn(Z,(hips+body)/2) @ turn(X,lean*.90)
        q['Chest'] = q['UpperChest'] = turn(Z,body) @ turn(X,lean*1.09)
        q['Neck'] = turn(Z,(yaw+body)/2) @ turn(X,(lean+nod)*.5)
        q['Head'] = turn(Z,yaw) @ turn(X,nod)
        chest = pos.copy()
        for a,b in [('Hips','Spine'),('Spine','Chest'),('Chest','UpperChest')]:
            chest += q[a] @ (rest[b]-rest[a])
        for sign,prefix,feet,wrist in [(-1,'Left',SOLE_L,LEFT),(1,'Right',SOLE_R,RIGHT)]:
            foot = track(t,feet)
            origin = pos+q['Hips'] @ (rest[prefix+'UpperLeg']-rest['Hips'])
            knee = turn(Z,foot[5])
            self.chain([prefix+k for k in ('UpperLeg','LowerLeg','Foot')],
                       origin,V(foot[:3]),knee@Y + Z*track(t,[(55,.05),(72,.47),(96,.93),(109,1.8),(126,3)])[0],X,knee@X,prefix+' ankle')
            q[prefix+'Foot'] = turn(Z,foot[3]) @ turn(X,foot[4]) @ turn(Z,14*sign)

            # Shoulder girdle, elbow pole and palm. Use the original phalanges.
            reach = track(t,[(1,0),(50,1),(94,1),(117,.4),(141,1)])[0]
            clavicle = q['UpperChest'] @ turn(Z,sign*reach*12)
            q[prefix+'Shoulder'] = clavicle
            start = chest+q['UpperChest']@(rest[prefix+'Shoulder']-rest['UpperChest'])
            start += clavicle@(rest[prefix+'UpperArm']-rest[prefix+'Shoulder'])
            g = grips[sign]
            grip = track(t,[(126 if sign==1 else 129,0),(142,1)])[0]
            wrist_pos = V(track(t,wrist)).lerp(g @ V((sign*.089,-.116,.065)),grip)
            limb = [prefix+k for k in ('UpperArm','LowerArm','Hand')]
            rotor = turn(Z,body)
            pole = rotor @ V((sign*.52,-.72,-1.02))
            if sign == 1:
                pole = pole.lerp(V((.48,-.26,.85)),track(t,[(60,0),(69,1),(79,1),(90,0)])[0])
            self.chain(limb,start,wrist_pos,pole,X,rotor@X,prefix+' wrist')
            hand = prefix+'Hand'
            axis = rest[prefix+'MiddleProximal']-rest[hand]
            upper = rest[prefix+'IndexProximal']-rest[prefix+'LittleProximal']
            free = swing(axis,upper,rotor@V((sign*.015,.33,-1)),rotor@Y)
            hold = g.to_quaternion() @ swing(axis,upper,Y,Z)
            q[hand] = free.slerp(hold,grip)
            # Each fingertip closes at a different radius. Oppose the thumb
            # across the pad instead of driving it through the switch casing.
            world = g.to_quaternion()
            for name,angles in [('Thumb',(55,53,64)),('Index',(24,76,124)),
                                ('Middle',(22,74,121)),('Ring',(18,65,112)),('Little',(9,53,95))]:
                segments = ['Metacarpal','Proximal','Distal'] if name=='Thumb' else [
                    'Proximal','Intermediate','Distal']
                for suffix,angle in zip(segments,angles):
                    closed = world @ turn(Z,sign*angle) @ world.inverted() @ hold
                    q[prefix+name+suffix] = free.slerp(closed,grip)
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
        action = bpy.data.actions.new('PO21 | Board, steer and disembark')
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
