"""Shared Blender mesh brushes for the storm chapter. Local fronts are Godot +Z."""
from pathlib import Path
from math import pi, tau, cos, sin, sqrt, radians, atan2
from mathutils import Vector
import random
import math
import bpy
import bmesh
import numpy as np

HERE = Path(__file__).resolve().parent
ART = HERE.parent
ROOT = ART.parent
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
bpy.context.preferences.filepaths.save_version=0
rng=random.Random(8671)
def vector(p):
    return Vector((p[0],-p[2],p[1]))
def c(code):
    return tuple((int(code[i:i+2],16)/255)**2.2 for i in (0,2,4))
def light(color,f):
    return tuple(min(1,x*f) for x in color)
def group(name):
    global collection
    collection=bpy.data.collections.new(name)
    scene.collection.children.link(collection)

red=c('d44532')
brick=c('983939')
navy=c('203e50')
teal=c('287579')
green=c('65964e')
green2=c('a3c149')
gold=c('f2b444')
brass=c('be7630')
cream=c('fff0c1')
paper=c('ffe6a2')
oak=c('ac6840')
cedar=c('643b32')
walnut=c('452b2d')
stone=c('bcab8a')
sky=c('6cd0da')
aqua=c('9cecdf')
rose=c('ea8976')
lilac=c('9f87df')
indigo=c('354c78')

def make_material(name,glow):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    bs=nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.74
    col=nodes.new('ShaderNodeVertexColor')
    col.layer_name='Paint'
    mat.node_tree.links.new(col.outputs['Color'],bs.inputs['Base Color'])
    if glow:
        mat.node_tree.links.new(col.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=1.2
    return mat
paint=make_material('Gouache • painted timber',False)
glow=make_material('Vellum • lanterns',True)

class Model:
    def __init__(self,name,xyz=(0,0,0),yaw=0,lit=False):
        self.name,self.loc,self.yaw,self.lit=name,xyz,yaw,lit
        self.verts=[]
        self.faces=[]
        self.colors=[]
    def part(self,points,faces,color):
        n=len(self.verts)
        self.verts.extend(vector(p) for p in points)
        for i,f in enumerate(faces):
            self.faces.append([n+j for j in f])
            self.colors.append(light(color if not callable(color) else color(i),rng.uniform(.955,1.035)))
    def beam(self,a,b,w,h,paint,bevel=0):
        p,q=Vector(a),Vector(b)
        d=(q-p).normalized()
        u=Vector((0,1,0)).cross(d)
        if u.length_squared<.00001:u=Vector((1,0,0))
        u.normalize()
        v=d.cross(u)
        w,h=w/2,h/2
        r=min(w*.9,h*.9,bevel)
        ring=[(-w,-h),(w,-h),(w,h),(-w,h)] if not r else [(-w+r,-h),(w-r,-h),(w,-h+r),(w,h-r),(w-r,h),(-w+r,h),(-w,h-r),(-w,-h+r)]
        m=len(ring)
        points=[end+u*i+v*j for end in (p,q) for i,j in ring]
        fs=[list(reversed(range(m))),list(range(m,m*2))]
        fs.extend((i,(i+1)%m,(i+1)%m+m,i+m) for i in range(m))
        self.part(points,fs,paint)
    def box(self,x,y,z,w,h,d,col,bev=0):
        self.beam((x,y-h/2,z),(x,y+h/2,z),w,d,col,bev)
    def turn(self,x,y,z,profile,col,n=16,angle=0,axis=(0,1,0),oval=1):
        origin=Vector((x,y,z))
        d=Vector(axis).normalized()
        u=Vector((1,0,0))
        if abs(d.dot(u))>.99:u=Vector((0,0,1))
        u=(u-d*u.dot(d)).normalized()
        v=d.cross(u)
        ring=[u*cos(angle+tau*i/n)+v*oval*sin(angle+tau*i/n) for i in range(n)]
        points=[origin+d*t+vec*r for t,r in profile for vec in ring]
        fs=[list(reversed(range(n)))]
        for j in range(len(profile)-1):
            k=n*j
            for i in range(n):
                nxt=(i+1)%n
                fs.append((k+i,k+nxt,k+n+nxt,k+n+i))
        fs.append(list(range(len(points)-n,len(points))))
        self.part(points,fs,col)
    def ball(self,x,y,z,rx,ry,rz,col,n=12):
        self.turn(x,y,z,[(ry*sin(t*pi/8),max(.0005,rx*cos(t*pi/8))) for t in range(-4,5)],col,n,oval=rz/rx)
    def wire(self,pts,r,col,n=7):
        for a,b in zip(pts,pts[1:]):
            axis=Vector(b)-Vector(a)
            self.turn(*a,[(0,r),(axis.length,r)],col,n,axis=axis)
    def plate(self,pts,z,t,col):
        n=len(pts)
        fs=[list(range(n)),list(reversed(range(n,2*n)))]
        fs.extend((j,i,n+i,n+j) for i in range(n) for j in [(i+1)%n])
        self.part([(x,y,zz) for zz in (z+t*.5,z-t*.5) for x,y in pts],fs,col)
    def lens(self,x,y,z,r,col):
        self.turn(x,y,z,[(0,r*.96),(.014,r),(.032,r*.91)],col,20,axis=(0,0,1))
    def star(self,x,y,z,r,col):
        points=[(x+cos(i*pi/4)*r*(.42 if i%2 else 1),y+sin(i*pi/4)*r*(.42 if i%2 else 1)) for i in range(8)]
        self.plate(points,z,.028,col)
    def finish(self):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts,[],self.faces)
        mesh.update()
        layer=mesh.color_attributes.new(name='Paint',domain='CORNER',type='FLOAT_COLOR')
        data=np.array([(*color,1) for color,f in zip(self.colors,self.faces) for i in f],dtype=np.float32)
        layer.data.foreach_set('color',data.ravel())
        mesh.color_attributes.active_color=layer
        mesh.materials.append(glow if self.lit else paint)
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        obj=bpy.data.objects.new(self.name,mesh)
        collection.objects.link(obj)
        obj.location=vector(self.loc)
        obj.rotation_euler.z=self.yaw
        return obj

def local(anchor,yaw,p):
    x,y,z=p
    return (anchor[0]+x*cos(yaw)+z*sin(yaw),anchor[1]+y,anchor[2]+z*cos(yaw)-x*sin(yaw))
def flower(m,x,y,z,r,color):
    for i in range(5):
        a=tau*i/5
        m.ball(x+cos(a)*r*.65,y+sin(a)*r*.54,z+sin(a)*r*.36,r*.45,r*.48,r*.34,color,6)
    m.ball(x,y,z+r*.27,r*.39,r*.36,r*.23,gold,7)
def pot(m,x,y,z,r):
    m.turn(x,y,z,[(0,r*.64),(.11*r,r*.69),(.93*r,r*.91),(r,r),(1.19*r,r),(1.25*r,r*.85)],brick,12)
    m.turn(x,y,z,[(.86*r,.93*r),(.98*r,.95*r)],gold,12)
    m.turn(x,y,z,[(1.25*r,r*.82),(1.26*r,r*.8)],walnut,12)
    for i in range(8):
        a=i*tau/8
        xx,zz=x+r*.68*cos(a),z+r*.66*sin(a)
        yy=y+r*rng.uniform(1.48,1.94)
        m.beam((x,y+r,z),(xx,yy,zz),r*.34,r*.14,rng.choice([green,green2]))
        if i%2==0:flower(m,xx,yy,zz,r*.36,rng.choice((rose,cream,lilac)))
def letter(m,x,y,z,w,h,col=paper):
    m.box(x,y,z,w,h,.035,col,.009)
    m.wire([(x-w*.48,y+h*.43,z+.021),(x,y-h*.14,z+.021),(x+w*.48,y+h*.43,z+.021)],.008,brass,6)
    m.lens(x,y-h*.06,z+.017,w*.093,red)
    m.star(x,y-h*.06,z+.056,w*.063,cream)


def photo_view(target,eye,distance):
    for area in bpy.context.screen.areas if bpy.context.screen else []:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.shading.color_type='VERTEX'
            sp.region_3d.view_distance=distance
            sp.region_3d.view_location=vector(target)
            sp.region_3d.view_rotation=(vector(target)-vector(eye)).to_track_quat('-Z','Y')
            sp.overlay.show_overlays=False

def publish(name,asset):
    print("MODELS",len(scene.objects),"FACES",sum(len(o.data.polygons) for o in scene.objects if o.type=='MESH'),flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ART/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'SkyRelay'/'assets'/(asset+'.glb')),export_animations=False)
