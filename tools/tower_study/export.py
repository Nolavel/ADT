"""Extract the first three collections from ADT_Towers.blend, in Godot metres."""
import bpy, json, pathlib

finish = {
    'Tenant floors':1,'Housing bank':1,'Plug-in unit':1,'Bay':10,'Permanent spine':1,
    'Deep recess':1,'Guard hall':1,'Concourse':1,'Banking hall':1,'Entrance':10,
    'Observation wedge':9,'Transfer truss':8,'Battered pylon':7,'Giant order':8,
    'Ice footing':3,'Collar':3,'Transfer slab':11,'Express shaft':9,
    'Coupling':2,'Cross passage':10,'Underslung services':2,'Cap':11,'Station module':10,
    'Arcade':9,'Lift':9,'Beacon':10,'Entrance blade':8,'Beacon fin':8,'Service mast':8,
    'Limestone mullion':7,'End wall':9,'Slit':10,'Floor line':7,'Balcony':9,
}
# Trim disappears by projected size. All volumes defining a gap stay in every level.
trim = {'Bay','Floor line','Balcony','Entrance blade','Limestone mullion','Slit','Frame'}
middle = {'Coupling','Parapet','Pier rib','Express shaft','Cornice','Belt','Sun blade'}
sites = [('relay',-308,.84,608,600),('gate',0,.76,599,600),('meridian',308,.78,610,500)]
out={}
for i,(key,offset,scale,top,height) in enumerate(sites):
    rows=[]
    for ob in bpy.context.scene.collection.children[i].objects:
        tag=ob.name.split('.')[0]
        verts=[]
        for v in ob.data.vertices:
            x,y,z=ob.matrix_world @ v.co
            h=z if z<=35 else 35+(z-35)*(height-35)/(top-35)
            if tag=='Ice footing' and h==0: h=-20
            verts.append([round((x-offset)*scale,4),round(h,4),round(-y*scale,4)])
        faces=[list(f.vertices) for f in ob.data.polygons]
        rows.append([tag,finish.get(tag,7),0 if tag in trim else 1 if tag in middle else 2,verts,faces])
    out[key]=rows
pathlib.Path('.godot/tower_faces.tmp').write_text(json.dumps(out,separators=(',',':')))
