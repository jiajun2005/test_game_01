import bpy as b, math, os
from mathutils import Vector
from math import sin,cos,pi
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene;b.context.preferences.filepaths.save_version=0
folder=os.path.dirname(os.path.abspath(__file__))
path=lambda s:os.path.join(folder,s)
ink='101427'; navy='243451'; dark='18243e'; brass='af6130'; gold='f6b64c'; hi='fff0ab'; jade='23c6bb'; red='f4644e'
mat=b.data.materials.new('Cel | baked bands')
mat.use_nodes=True
n=mat.node_tree.nodes;n.clear()
out=n.new('ShaderNodeOutputMaterial'); em=n.new('ShaderNodeEmission');vc=n.new('ShaderNodeVertexColor');vc.layer_name='Cel'
vc.location=(-400,0);em.location=(-170,0)
link=mat.node_tree.links.new
link(vc.outputs[0],em.inputs[0]);link(em.outputs[0],out.inputs[0])
def rgb(c):
 return [((x/255+.055)/1.055)**2.4 for x in bytes.fromhex(c)]
def begin(name,p,par=None):
 global V,F,C,origin,group
 V=[];F=[];C=[];origin=Vector(p)
 group=b.data.objects.new(name,b.data.meshes.new(name));sc.collection.objects.link(group)
 group.parent=par;group.location=origin-(par.matrix_world.translation if par else Vector())
 group.data.materials.append(mat)
 b.context.view_layer.update()
 return group
def finish():
 m=group.data;m.from_pydata(V,[],F);m.update()
 a=m.color_attributes.new(name='Cel',type='BYTE_COLOR',domain='CORNER')
 for f,c in zip(m.polygons,C):
  d=f.normal.dot(Vector((-.47,-.44,.77)))
  k=1 if d>.69 else .78 if d>.26 else .46 if d>-.23 else .24
  col=[min(1,x*k) for x in rgb(c)]+[1]
  for j in f.loop_indices:a.data[j].color=col
def solid(rings,colors):
 start=len(V);l=len(rings[0])
 for ring in rings: V.extend([Vector(p)-origin for p in ring])
 def face(ids,c):F.append(ids);C.append(c)
 face(list(range(start,start+l))[::-1],colors[0])
 for r in range(len(rings)-1):
  for i in range(l):
   u=start+r*l+i;v=start+r*l+(i+1)%l
   face([u,v,v+l,u+l],colors[r])
 start+=(len(rings)-1)*l
 face(list(range(start,start+l)),colors[-1])
def box(x,y,z,w,h,t,c,cut=.04,bev=0):
 a=w/2;g=h/2;k=min(cut,a*.85,g*.85)
 def ring(d,Z):
  A=a-d;H=g-d;K=k*.8 if d else k
  return [(x+i,y+j,Z) for i,j in [(-A+K,-H),(A-K,-H),(A,-H+K),(A,H-K),(A-K,H),(-A+K,H),(-A,H-K),(-A,-H+K)]]
 rings=[ring(0,z-t/2),ring(0,z+t/2-bev)]
 if bev:rings.append(ring(bev,z+t/2))
 solid(rings,[c]*len(rings))
def disk(x,y,z,r,t,c,N=24,front=False,tip=1):
 def ring(s,d):
  return [(x+s*cos(i*2*pi/N),y-d if front else y+s*sin(i*2*pi/N),z+s*sin(i*2*pi/N) if front else z+d) for i in range(N)]
 solid([ring(r,-t/2),ring(r*tip,t/2)],[c,c])
def plate(poly,y,t,c):
 if sum(a*d-bb*cc for (a,bb),(cc,d) in zip(poly,poly[1:]+poly[:1]))<0:poly=poly[::-1]
 solid([[(x,Y,z) for x,z in poly] for Y in [y+t/2,y-t/2]],[c,c])
def star(x,y,z,r,c,front=False):
 pts=[(r*(.32 if i%2 else 1)*cos(i*pi/4),r*(.32 if i%2 else 1)*sin(i*pi/4)) for i in range(8)]
 if front:plate([(x+a,z+d) for a,d in pts],y,.014,c)
 else:solid([[(x+a,y+d,Z) for a,d in pts] for Z in [z-.01,z]],[c,c])
ink='201522'; wood='6b3028'; plum='48202a'; gold='daa04f'; light='ffe39c'; brass='97552e'; jade='48c7ad'; red='ed5840'; ivory='f3cc82'
def relief(pts,h,c,front=False):
 if sum(a*d-bb*cc for (a,bb),(cc,d) in zip(pts,pts[1:]+pts[:1]))<0:pts=pts[::-1]
 start=len(V)
 V.extend([Vector((u,h,v) if front else (u,v,h))-origin for u,v in pts])
 F.append(list(range(start,len(V))));C.append(c)
def arc(x,y,r,a=0,e=2*pi,n=24):
 return [(x+r*cos(a+(e-a)*j/n),y+r*sin(a+(e-a)*j/n)) for j in range(n+1)]
def disc(x,y,r,h,c,N=16,front=False):
 relief(arc(x,y,r,n=N)[:-1],h,c,front)
def bar(x,y,w,d,z,c,front=False,a=0):
 relief([(x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a)) for u,v in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]],z,c,front)

# Local origin is the pivot of CompactBalance. Blender -Y is Godot +Z.
Y=-3.72
pitch=.27
rail=begin('LacquerRail',(0,0,0))
# Carved cross-arm and central pivot cap.
for z,w,c in [(.70,.69,ink),(.79,.60,gold),(.85,.48,wood)]:
 box(0,-1.93,z,w,3.94,.16,c,.12)
for k in (-1,1):
 bar(k*.145,-1.96,.038,2.68,.947,gold)
for y,r in [(0,.62),(-2.98,.31)]:
 for h,scale,c in [(.94,1,ink),(1,.91,gold),(1.05,.74,plum),(1.10,.53,brass)]:
  disk(0,y,h,r*scale,.08,c,8)
 disc(0,y,r*.32,1.145,light,4)
 disc(0,y,r*.18,1.15,ink,4)
# Two-color graduated rail with 40 uniform intervals.
for h,w,t,c in [(1.05,.91,.30,ink),(1.17,.85,.18,brass),(1.25,.82,.09,gold),(1.292,.70,.075,plum)]:
 box(-2*pitch,Y,h,40*pitch+.98,w,t,c,.135)
for side,ticks,pad,col in [(-1,22,'154849',jade),(1,18,'76252b',red)]:
 length=ticks*pitch
 bar(side*length/2,Y,length,.57,1.335,pad)
 bar(side*length/2,Y,length,.075,1.34,col)
 for i in range(1,ticks+1):
  major=i%5==0 or i==ticks
  bar(side*i*pitch,Y,.075 if major else .042,.65 if major else .35,1.35,light if major else gold)
 x=side*(length+.52)
 for h,r,c in [(1.22,.55,ink),(1.32,.49,gold),(1.39,.39,plum),(1.45,.31,col)]:
  disk(x,Y,h,r,.13,c,8)
 for d,c in [(.21,ink),(.122,light)]:
  disc(x,Y,d,1.52 if c==ink else 1.53,c,4)
bar(0,Y,.125,.78,1.36,hi)
finish()
# Sliding jade seal, stepped gold bezel, lotus petals, opposed index tips.
seal=begin('JadeSeal',(0,Y,1.36))
box(0,Y,1.41,.68,1.19,.09,ink,.12)
for side in [-1,1]:
 box(0,Y+side*.51,1.31,.65,.15,.27,brass,.04)
 for width,end,h,c in [(.31,.90,1.47,ink),(.24,.81,1.48,light),(.13,.71,1.49,red)]:
  relief([(-width,Y+side*.39),(width,Y+side*.39),(0,Y+side*end)],h,c)
for h,r,c,n in [(1.48,.64,ink,8),(1.54,.596,gold,8),(1.605,.526,'a63626',8),(1.65,.447,light,16),(1.70,.385,'10363c',16)]:
 disk(0,Y,h,r,.084,c,n)
for i in range(8):
 a=i*pi/4
 relief([(u*cos(a)-v*sin(a),Y+u*sin(a)+v*cos(a)) for u,v in [(.105,0),(.23,-.078),(.36,0),(.23,.078)]],1.747,jade if i%2 else 'b1ffdf')
disk(0,Y,1.76,.141,.048,gold,8)
disc(0,Y,.088,1.79,hi,4)
finish()
sc.view_settings.view_transform='Standard'
for ar in b.context.screen.areas:
 if ar.type=='VIEW_3D':
  ar.spaces.active.shading.color_type='VERTEX'
  ar.spaces.active.shading.light='FLAT'
  ar.spaces.active.overlay.show_overlays=False
b.ops.object.select_all(action='DESELECT')
for o in sc.objects:
 if o.type=='MESH':o.select_set(True)
b.context.view_layer.objects.active=rail
b.ops.export_scene.gltf(filepath=path('../../game/models/compact/JadeRail.glb') if os.path.isdir(path('../../game/models/compact')) else path('JadeRail.glb'),use_selection=True,export_vertex_color='ACTIVE',export_yup=True)
print('TRIS',sum(len(p.vertices)-2 for o in sc.objects if o.type=='MESH' for p in o.data.polygons))
b.ops.wm.save_as_mainfile(filepath=path('JadeRail.blend'))
import json,struct
file=path('../../game/models/compact/JadeRail.glb') if os.path.isdir(path('../../game/models/compact')) else path('JadeRail.glb')
raw=open(file,'rb').read()
end=20+int.from_bytes(raw[12:16],'little')
doc=json.loads(raw[20:end])
doc['extensionsUsed']=sorted(set(doc.get('extensionsUsed',[])+['KHR_materials_unlit']))
# Bake the flat per-face colors into an embedded palette for Godot's unlit importer.
import zlib
buf=bytearray(raw[end+8:end+8+doc['buffers'][0]['byteLength']])
palette={}
def srgb(v):
 x=v/65535
 return round(255*(12.92*x if x<=.0031308 else 1.055*x**(1/2.4)-.055))
for mesh in doc['meshes']:
 for prim in mesh['primitives']:
  attrs=prim['attributes']
  idx=attrs.pop('COLOR_0')
  a=doc['accessors'][idx]
  view=doc['bufferViews'][a['bufferView']]
  assert a['componentType']==5123 and a['type']=='VEC4' and view.get('byteStride',8)==8
  start=view.get('byteOffset',0)+a.get('byteOffset',0)
  for offset in range(start,start+8*a['count'],8):
   rgb8=bytes(map(srgb,struct.unpack_from('<3H',buf,offset)))
   i=palette.setdefault(rgb8,len(palette))
   assert i<256
   struct.pack_into('<2f',buf,offset,(i%16+.5)/16,(i//16+.5)/16)
  a.update(componentType=5126,type='VEC2')
  for key in ['normalized','min','max']:a.pop(key,None)
  attrs['TEXCOORD_0']=idx
def chunk(tag,data):
 return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data))
cells=list(palette)+[bytes(3)]*(256-len(palette))
pixels=b''.join((b'\0'+b''.join(c*8 for c in cells[i:i+16]))*8 for i in range(0,256,16))
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',128,128,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(pixels,9))+chunk(b'IEND',b'')
doc['images']=[dict(name='RailPalette',bufferView=len(doc['bufferViews']),mimeType='image/png')]
doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(png)))
buf+=png
doc['buffers'][0]['byteLength']=len(buf)
doc['samplers']=[dict(magFilter=9728,minFilter=9728)]
doc['textures']=[dict(source=0,sampler=0)]
doc['materials']=[dict(name='Cel',extensions={'KHR_materials_unlit':{}},pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=0))]
data=json.dumps(doc,separators=(',',':')).encode()
data+=b' '*(-len(data)%4)
buf+=bytes(-len(buf)%4)
open(file,'wb').write(raw[:8]+struct.pack('<II',28+len(data)+len(buf),len(data))+b'JSON'+data+struct.pack('<I',len(buf))+b'BIN\0'+buf)

