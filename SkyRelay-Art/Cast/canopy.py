"""Rebuild the fitted ram-air canopy. Run with Blender in background mode."""
from math import cos, pi, sin, sqrt
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'SkyRelay-Art'
GAME = ROOT / 'SkyRelay' / 'assets'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.view_settings.view_transform = 'Standard'

# The courier faces Blender +Y. Coordinates below use Godot metres, -Z forward.
def convert(p):
    return Vector((p[0], -p[2], p[1]))


def ink(label):
    rgb = np.array([int(label[i:i+2], 16) for i in (0, 2, 4)], dtype='f') / 255
    return np.where(rgb < .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)


def paint_silk():
    w, h = 1536, 640
    t, u = np.meshgrid(np.linspace(1, 0, h), np.linspace(-1, 1, w), indexing='ij')
    v = abs(u)
    cell = np.clip((u+1)*5.5, 0, 10.99999)
    fraction = cell % 1
    crease = np.minimum(fraction, 1-fraction)
    n = abs(cell.astype('i') - 5)
    colors = ['df4328', 'f7592c', 'f5832e', 'ffd489', '17867f', '0c555f']
    pixels = np.stack([ink(c) for c in colors])[n]

    def brush(mask, color):
        pixels[mask] = ink(color)

    def poly(points, color):
        inside = np.zeros_like(t, dtype=bool)
        a,b = points[-1]
        for x,y in points:
            if y != b:
                inside ^= ((t > y) != (t > b)) & (v < x + (a-x)*(t-y)/(b-y))
            a,b = x,y
        brush(inside, color)

    # The cream band sweeps out into the peacock tips like an open envelope.
    line = t + (.43*v**1.35 + .06*v**4)
    brush((line > .94) & (line < 1.06) & (v>.19), 'ffe2a3')
    brush((line > 1.047) & (line < 1.068) & (v>.19), 'ffb839')
    brush((line > 1.07) & (n>=3), '104651')
    brush((v>.94) & (v<.956), 'ffca66')
    brush(v>.989,'e65e2b')
    brush((t < .076) | (t>.933), '932c26')
    brush((t < .058) | (t>.95), 'ffc15a')
    brush((t < .032) | (t>.972), 'b93923')
    brush((t < .012) | (t>.99), '702a27')
    # The medallion has two feathered wings and an eight-point navigation star.
    for i in range(3):
        stem = .319 + i*.145
        reach = .592-i*.095
        poly([(.125,stem),(.307,stem), (reach,stem-.131),
              (reach-.048,stem+.018),(.32,stem+.121),(.126,stem+.129)], 'a23521')
        poly([(.122,stem),(.31,stem), (reach,stem-.139),
              (reach-.053,stem-.003),(.30,stem+.096),(.122,stem+.109)], 'fff0bf')
        poly([(.123,stem+.076),(.31,stem+.066),(reach-.07,stem-.002),
              (.31,stem+.091),(.125,stem+.108)], 'ffc34f')
    z = t-.507
    r = np.hypot(v*2.22,z)
    theta = np.arctan2(z,2.22*u)
    brush(r<.385,'9e3724')
    brush(r<.365,'ffc34f')
    brush(r<.343,'ffedbc')
    brush(r<.308,'144857')
    brush(r<.281,'1f787a')
    brush((r>=.247) & (r<=.265) & (np.cos(theta*32)>.45),'ffd562')
    brush((v*2.22+abs(z))<.295,'ffc251')
    brush((np.maximum(v*2.22,abs(z))+2.02*np.minimum(v*2.22,abs(z)))<.427,'fff0b9')
    brush(r < .086,'d45223')
    brush(r < .065,'ffe485')
    for x,y,size in [(.76,.366,.099),(.887,.662,.076),(.891,.225,.048),(.68,.543,.044),(.656,.805,.069)]:
        brush(2.65*abs(v-x)+abs(t-y)<size,'ffe6a7')
    shade = .89 + .133*np.sin(pi*fraction)**.55 + .016*np.sin(t*39+3*u)
    shade -= .16*np.exp(-crease*26) + .16*np.exp(-np.abs(.027-t)*35)
    shade += .014*np.sin(290*t+2*np.sin(31*u))
    seam = (crease<.013) | ((crease>.032) & (crease<.049) & ((t*68)%1<.6))
    shade[seam] *= .72
    shade *= 1+np.random.default_rng(7).normal(0,.016,shade.shape)
    pixels *= shade[:,:,None]
    rgba = np.dstack([np.clip(pixels,0,1),np.ones_like(t)]).astype('f')
    image = bpy.data.images.new('Air mail | sun-bleached damask',width=w,height=h,alpha=False)
    image.colorspace_settings.name='Non-Color'
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = 'PNG'
    image.pack()
    mat = bpy.data.materials.new("Vermilion and kingfisher silk")
    mat.use_nodes = True
    shade = mat.node_tree.nodes.get('Principled BSDF')
    image_node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    image_node.location=(-360,330)
    image_node.image=image
    mat.node_tree.links.new(image_node.outputs[0],shade.inputs['Base Color'])
    shade.inputs['Roughness'].default_value=.79
    return mat


def fabric(label, color, metal=0.):
    mat=bpy.data.materials.new(label)
    mat.diffuse_color=(*ink(color),1)
    mat.use_nodes=True
    p=mat.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=mat.diffuse_color
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=.56 if metal else .77
    return mat


class Part:
    def __init__(self,name):
        self.name=name
        self.vertices=[]
        self.faces=[]
        self.ids=[]
        self.uv=[]
        self.materials=[]

    def v(self,xyz,uv=(0,0)):
        self.vertices.append(convert(xyz))
        self.uv.append(uv)
        return len(self.vertices)-1

    def f(self,verts,mat):
        if mat not in self.materials:self.materials.append(mat)
        self.ids.append(self.materials.index(mat))
        self.faces.append(verts)

    def build(self, smooth=True):
        data=bpy.data.meshes.new(self.name)
        data.from_pydata(self.vertices,[],self.faces)
        for material in self.materials:data.materials.append(material)
        layer=data.uv_layers.new(name='Weave')
        for i,p in enumerate(data.polygons):
            p.use_smooth=smooth
            p.material_index=self.ids[i]
            for loop in p.loop_indices:
                layer.data[loop].uv=self.uv[data.loops[loop].vertex_index]
        data.update()
        obj=bpy.data.objects.new(self.name,data)
        scene.collection.objects.link(obj)
        return obj

    def tube(self,path,w,mat,steps=8):
        last=None
        for i,p in enumerate(path):
            along=(Vector(path[min(len(path)-1,i+1)])-Vector(path[max(0,i-1)])).normalized()
            offset=along.orthogonal().normalized() if not i else (tangent-along*along.dot(tangent)).normalized()
            tangent=offset
            normal=along.cross(tangent)
            row=[]
            for j in range(steps):
                a=2*pi*j/steps
                row.append(self.v(Vector(p)+w*(cos(a)*offset+sin(a)*normal)))
            if last:
                for j in range(steps):
                    self.f((last[j-1],last[j],row[j],row[j-1]),mat)
            else:self.f(row[::-1],mat)
            last=row
        self.f(last,mat)


def section(u,t,top=True):
    wing=abs(u)
    x=2.908*u*(1-.057*u*u*t)
    z=-1.41+.65*u*u+(2.54-.61*u*u)*t
    dome=max(0.,sin(pi*(((u+1)*5.5) % 1)))**.7
    radius=(.324+.245*sin(pi*sqrt(t)))*(1-t)**.62*(1-.15*u*u)
    y=.015-.58*wing**2-.25*wing**4+.117*t-.026*cos(t*pi*2)
    if top:y+=radius*(.66+.286*dome)+.009
    else:y-=radius*(.37+.1*dome)+.009
    z-=(.04+.07*dome)*max(0,1-3*t)
    z+=.035*dome*max(0,3*t-2)
    return (x,y,z)


silk=paint_silk()
copper=fabric('Polished brass','ffc469',.42)
gore=fabric('Gore tapes','d2502d')
pocket=fabric('Deep intake shadow','5d2529')
trim=fabric('Padded welts','ffc46a')
body=Part('SunWing')
# Separate cross-sections keep the rib lines sharp within a smooth cellular sail.
for cell in range(11):
    upper=[]
    lower=[]
    count=12
    table=[0,.014,.035,.07,.114,.172,.238,.31,.39,.48,.57,.65,.72,.79,.85,.90,.94,.976,1.]
    for i in range(count+1):
        u=(cell+i/count)/5.5-1
        for top,deck in ((True,upper),(False,lower)):
            deck.append([body.v(section(u,t,top),((u+1)/2,1-t)) for t in table])
            if i:
                for j in range(1,len(table)):
                    face=(deck[i-1][j],deck[i][j],deck[i][j-1],deck[i-1][j-1])
                    body.f(face if top else face[::-1],silk)
        if i:
            body.f((lower[i-1][-1],lower[i][-1],upper[i][-1],upper[i-1][-1]),trim)
    for i in [0,count]:
        for j in range(1,len(table)):
            edge=(upper[i][j-1],upper[i][j],lower[i][j],lower[i][j-1])
            body.f(edge if i==count else edge[::-1],gore)
    # Front air intakes are hollow with contrasting inner walls.
    throat=[]
    for i in range(count+1):
        u=(cell+i/count)/5.5-1
        throat.append([])
        for top in (True,False):
            x,y,z=section(u,0,top)
            throat[i].append(body.v((x,.82*y+.18*section(u,.1,not top)[1],z+.188)))
        if i:
            body.f((throat[i-1][0],throat[i][0],throat[i][1],throat[i-1][1]),pocket)
            for k,deck in enumerate([upper,lower]):
                body.f((deck[i-1][0],deck[i][0],throat[i][k],throat[i-1][k]),gore)
    for i in (0,count):
        body.f((throat[i][0],throat[i][1],lower[i][0],upper[i][0]),trim)
    for top in (True,False):
        pts=[section((cell+i/count)/5.5-1,0,top) for i in range(count+1)]
        body.tube(pts,.011,trim,6)

wing=body.build()
wing.location.z=4.365
wing.shape_key_add(name="Basis")
for key,side in [('ReefLeft',-1),('ReefRight',1)]:
    crease=wing.shape_key_add(name=key)
    for point in crease.data:
        x,y,z=point.co
        fraction=max(0,min(1,(-y-.16)/.98))
        bias=max(0,min(1,.5+side*x*.63))
        point.co.z-=.36*fraction*fraction*bias
        point.co.y+=.105*fraction*fraction*bias
    crease.slider_max=1.

# Named riser positions follow the wing transformation in the engine.
exports=[wing]
for side,suffix in [(-1,'L'),(1,'R')]:
    for row,t in enumerate([.115,.53,.968]):
        for k,x in enumerate([1/11,5/11,9/11,1.]):
            point=bpy.data.objects.new('Tie%s%d%d'%(suffix,row,k),None)
            scene.collection.objects.link(point)
            point.parent=wing
            point.location=convert(section(x*side,t,False))
            point.empty_display_type='SPHERE'
            point.empty_display_size=.022
            exports.append(point)

# Brass brake toggles and a leather loop fit over the courier's existing gloves.
handle=Part('Toggle')
leather=fabric('Brake toggle leather','692e1b')
handle.tube([(-.087,0,0),(.087,0,0)],.019,leather,10)
for side in [-1,1]:
    handle.tube([(.063*side,0,0),(.08*side,0,0)],.022,copper)
    handle.tube([(.077*side,0,0),(.062*side,.054,0),(0,.097,0)],.009,gore)
handle.tube([(-.014,.091,0),(.014,.091,0)],.012,copper)
toggle=handle.build()
toggle.location=convert((-.285,1.51,-.1))
exports.append(toggle)

def lift_sleeves():
    # In the walking rig the cuff shares hip weights. Identify the arm shell
    # below the armpit, then diffuse the shoulder transition along the cloth.
    with bpy.data.libraries.load(str(ART/'Cast'/'Courier.blend')) as (src,dest):
        dest.objects=['Adventurer','AdventurerRig']
    hero,rig=dest.objects
    for obj in [rig,hero]:
        scene.collection.objects.link(obj)
        obj.animation_data_clear()
    hero.name='HangingCourier'
    hero.data.name='Suspended courier'
    paint=hero.data.materials[0]
    hero.data.materials.clear()
    hero.data.materials.append(fabric('Shared courier paint','ffffff'))
    bm=bmesh.new()
    bm.from_mesh(hero.data)
    bm.verts.ensure_lookup_table()
    vertices=np.array([v.co[:] for v in bm.verts])
    x,y,z=vertices.T
    p=abs(x)
    w=np.zeros((len(x),len(hero.vertex_groups)),float)
    for v in hero.data.vertices:
        for g in v.groups:
            w[v.index,g.group]=g.weight
    def ease(a,b,val):
        k=np.clip((val-a)/(b-a),0.,1.)
        return k*k*(3.-2.*k)
    neighbors=[np.array([e.other_vert(v).index for e in v.link_edges],int) for v in bm.verts]
    for side,suf in [(1,'.L'),(-1,'.R')]:
        arm=np.zeros(len(x),bool)
        seed=np.argmin((x-side*.32)**2+(z-.931)**2+y*y)
        todo=[seed]
        arm[seed]=True
        while todo:
            for j in neighbors[todo.pop()]:
                if not arm[j] and z[j]<1.128:
                    todo.append(j)
                    arm[j]=True
        count=arm.sum()
        assert 500<count<3000, (suf,count)
        # Proximity to the rounded shoulder in the upper part of the sleeve.
        up=(side*x>.05)&(z>=1.128)&(z<1.35)
        fraction=np.zeros(len(x))
        fraction[arm]=1.
        fraction[up]=ease(.118,.18,p[up])*ease(.113,.046,abs(y[up]+.018))*ease(1.343,1.25,z[up])
        blend=np.flatnonzero(up & (p>.082) & (p<.23))
        for _ in range(8):
            mean=[fraction[neighbors[j]].mean() if len(neighbors[j]) else fraction[j] for j in blend]
            fraction[blend]=.14*fraction[blend]+.86*np.array(mean)
        upper,lower,hand=[hero.vertex_groups[n+suf].index for n in ('upper_arm','forearm','hand')]
        affected=(side*x>.03)&(z>.70)&(z<1.36)
        for k in [upper,lower,hand]:
            w[affected,k]=0.
        # Do not bind the hem of a raised jacket to the courier's moving heels.
        chest=hero.vertex_groups['chest'].index
        spine=hero.vertex_groups['spine'].index
        fallback=affected&(w.sum(axis=1)<.001)
        w[fallback & (z<1.17),spine]=1
        w[fallback & (z>=1.17),chest]=1
        w[affected]*=((1.-fraction[affected])/w[affected].sum(axis=1))[:,None]
        elbow=ease(1.151,1.048,z-.35*(p-.218))
        wrist=ease(.949,.889,z-.28*(p-.302))
        w[:,upper]+=fraction*(1.-elbow)
        w[:,lower]+=fraction*elbow*(1.-wrist)
        w[:,hand]+=fraction*elbow*wrist
    bm.free()
    ids=np.flatnonzero((p>.03)&(z>.70)&(z<1.36)).tolist()
    for g in hero.vertex_groups:
        g.remove(ids)
    for i in ids:
        for k in np.flatnonzero(w[i]>.0001):
            hero.vertex_groups[int(k)].add([i],float(w[i,k]),'REPLACE')
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    return hero,rig,paint

hero,rig,paint=lift_sleeves()
exports.extend([hero,rig])
bpy.ops.object.select_all(action='DESELECT')
for obj in exports:obj.select_set(True)
bpy.context.view_layer.objects.active=wing
bpy.ops.export_scene.gltf(filepath=str(GAME/'canopy.glb'),export_format='GLB',
    use_selection=True,export_animations=False,export_morph=True,export_materials='EXPORT',
    export_rest_position_armature=True,
    export_image_format='AUTO',export_yup=True,export_extras=False)

# Create an editable rigging reference in the .blend. Live lines follow the hand bones in Godot.
hero.data.materials[0]=paint
rig.rotation_euler.z=pi
rig.location.z=.005
rig.pose.bones['hips'].rotation_mode='QUATERNION'
rig.pose.bones['hips'].rotation_quaternion=Vector((0,0,1)).rotation_difference(Vector((0,-.10,1)).normalized())
def orient(name,direction):
    pb=rig.pose.bones[name]
    rest=pb.bone.matrix_local.to_quaternion()
    default=(pb.bone.tail_local-pb.bone.head_local).normalized()
    q=default.rotation_difference(Vector(direction).normalized()) @ rest
    local=pb.parent.bone.matrix_local.to_quaternion().inverted() @ rest
    pb.rotation_mode='QUATERNION'
    pb.rotation_quaternion=(pb.parent.matrix.to_quaternion()@local).inverted()@q
    bpy.context.view_layer.update()

bpy.context.view_layer.update()
for side,suffix in [(-1,'.L'),(1,'.R')]:
    orient('upper_arm'+suffix,(-side*.84,.54,.37))
    orient('forearm'+suffix,(side*.14,.11,.98))
    orient('hand'+suffix,(side*.14,.11,.98))
    orient('thigh'+suffix,(-side*.16,.58,-.79))
    orient('shin'+suffix,(-side*.07,-.26,-.95))
    orient('foot'+suffix,(-side*.12,.82,-.67))

rope=fabric('Protective webbing','4c2a1d')
cord=fabric('Woven bridle','ffe2a2')
lines=Part('BridleGuide')
right=toggle.copy()
scene.collection.objects.link(right)
for side,suffix in [(-1,'L'),(1,'R')]:
    joint=rig.pose.bones['hand.'+suffix]
    palm=rig.matrix_world@joint.matrix@joint.bone.matrix_local.inverted()@Vector((-.327*side,.072,.884))
    grip=toggle if side==-1 else right
    grip.location=palm
    grip.rotation_euler.y=side*.05
    for row in range(3):
        origin=(palm.x,palm.z+.09,-palm.y) if row==2 else (.31*side,1.94,-.09+.18*row)
        if row!=2:lines.tube([(.142*side,1.26,.02),origin],.013,rope)
        for k in range(4):
            tie=bpy.data.objects['Tie%s%d%d'%(suffix,row,k)].location
            pos=(tie.x,tie.z+wing.location.z,-tie.y)
            lines.tube([origin,pos],.006,cord,5)
lines.build()
bpy.ops.file.pack_all()
scene['Dimensions']='Physical span 5.82 m. +Y forward. Hanging origin at courier feet.'
scene['Rigging']='BridleGuide is a preview. The game derives live cord positions from Tie* and the courier hand bones.'
scene['Brake controls']='SunWing shape keys control the left and right trailing edges independently.'
for s in bpy.data.screens:
    for area in s.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.overlay.show_overlays=False
            space.shading.type='MATERIAL'
            space.region_3d.view_location=(0,0,3.4)
            space.region_3d.view_distance=7.8
            space.region_3d.view_rotation=Vector((.4,1,-.53)).to_track_quat('-Z','Y')
            space.region_3d.view_perspective='ORTHO'
bpy.ops.object.select_all(action='DESELECT')
wing.select_set(True)
bpy.context.view_layer.objects.active=wing
bpy.ops.wm.save_as_mainfile(filepath=str(ART/'Canopy.blend'),compress=True)
print("SunWing", len(wing.data.vertices),"vertices",len(wing.data.polygons),"faces",len(exports),"parts")
