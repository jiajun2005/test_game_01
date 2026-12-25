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
base=begin('Fulcrum',(0,0,0))
for z,w,h,t,c in [(.14,3.6,2.25,.28,ink),(.31,3.48,2.15,.12,gold),(.49,3.28,2.03,.25,navy),(.66,2.8,1.78,.1,brass),(.79,2.68,1.68,.19,ink)]:
 box(0,0,z,w,h,t,c,.52,.05)
for q in [-1,1]:
 for s in [-1,1]:
  plate([(s*x,z) for x,z in [(.33,.8),(1.25,.8),(.48,2.6),(0,2.6)]],q*.55,.34,navy)
  plate([(s*x,z) for x,z in [(.87,.9),(1.04,.9),(.37,2.38),(.26,2.38)]],q*.55-.18,.04,gold)
disk(0,0,2.52,.29,2.1,brass,24,True)
for r,y,c in [(.84,-.81,ink),(.78,-.9,gold),(.68,-.955,brass),(.62,-1,navy),(.51,-1.04,ink),(.47,-1.08,dark)]:
 disk(0,y,2.52,r,.08,c,40,True)
for i in range(16):
 a=i*pi/8
 disk(.57*cos(a),-1.073,2.52+.57*sin(a),.046 if i%4==0 else .023,.028,hi,8,True)
star(0,-1.14,2.52,.45,gold,True)
disk(0,-1.18,2.52,.16,.09,jade,8,True,.64)
finish()
arm=3.4
beam=begin('BalanceBeam',(0,0,2.52),base)
for z,w,h,t,c in [(2.52,11.2,.78,.62,ink),(2.54,11.16,.82,.43,brass),(2.56,11,.86,.3,navy),(2.87,11.2,.94,.13,gold),(2.97,11.1,.83,.09,dark),(3.025,10.95,.19,.045,brass)]:
 box(0,0,z,w+2*(2*arm-5.32),h,t,c,.12)
for i in range(-12,13):
 x=i*.18
 box(x,0,3.063,.075 if i%3==0 else .04,.69 if i%3==0 else .37,.034,hi if i%3==0 else gold,.008)
for s,col in [(-1,jade),(1,red)]:
 for a in (1.27,1.73,2.19,2.65,4.1,4.56,5.02,5.48,5.94):
  x=s*a
  plate([(x+s*u,z) for u,z in [(-.16,2.45),(.06,2.45),(.18,2.56),(.06,2.67),(-.16,2.67),(-.05,2.56)]],-.45,.03,col)
 for mult in (1,2):
  x=s*arm*mult
  for r,y,c in [(.46,0,ink),(.39,-.53,gold),(.29,-.59,dark),(.21,-.65,col)]:
   disk(x,y,2.52,r,1 if not y else .1,c,16,True)
  box(x,0,3.28,.46,.52,.68,brass,.08)
  disk(x,0,3.58,.39,.18,gold,12)
finish()
slide=begin('Slider',(0,0,3.08),beam)
for z,w,h,t,c in [(3.15,.9,1.08,.15,ink),(3.26,.82,1,.12,gold),(3.36,.68,.79,.1,brass)]:
 box(0,0,z,w,h,t,c,.15)
for r,Z,t,c,tip in [(.43,3.55,.28,gold,1.18),(.51,3.78,.18,hi,.84),(.43,4.04,.34,'ffae23',.04)]:
 disk(0,0,Z,r,t,c,8,False,tip)
plate([(-.24,3.28),(.24,3.28),(0,3.01)],-.56,.06,hi)
finish()
for s,col,pad in [(-1,jade,'20515e'),(1,red,'623344')]:
 for mult,row in [(1,'Front'),(2,'Rear')]:
  x=s*arm*mult
  begin(('Player' if s<0 else 'Enemy')+row+'Tray',(x,0,3.65),beam)
  for z,w,h,t,c in [(3.64,1.15,2.08,.18,ink),(3.77,1.65,3.19,.13,brass),(3.94,2.29,4.28,.24,ink),(4.1,2.26,4.26,.11,gold),(4.21,2.13,4.13,.14,navy)]:
   box(x,0,z,w,h,t,c,.29,.04)
  for dy in [-1,1]:
   X=x;Y=dy*.94
   for z,w,c in [(4.3,1.8,ink),(4.35,1.71,col if mult==2 else gold),(4.386,1.615,pad)]:
    box(X,Y,z,w,w,.055,c,.22)
   disk(X,Y,4.423,.55,.017,ink,20)
   disk(X,Y,4.436,.507,.015,pad,20)
   star(X,Y,4.452,.38,col)
   for off in ([-.11,.11] if mult==2 else [0]):
    disk(X+off,Y-.66,4.431,.082,.02,hi,4)
  for k in [-1,1]:
   box(x+k,0,4.34,.14,3.45,.18,gold,.05)
   box(x,k*2,4.34,1.61,.14,.18,gold,.05)
   for l in [-1,1]:
    disk(x+k*.92,l*1.89,4.37,.156,.22,ink,6)
    disk(x+k*.92,l*1.89,4.52,.149,.12,gold,6,False,.6)
  for q in [-1,1]:
   for k in [-1,1]:
    plate([(x+k*a,z) for a,z in [(.12,4.08),(.8,4.08),(.46,3.84),(.24,3.64)]],q*2.14,.05,brass)
   disk(x,q*2.2,3.99,.32,.11,ink,4,True)
   disk(x,q*2.26,3.99,.26,.07,gold,4,True)
   disk(x,q*2.31,3.99,.18,.06,col,4,True,.72)
  finish()
sc.view_settings.view_transform='Standard'
sc.world=b.data.worlds.new('Backdrop');sc.world.color=rgb('bac8d5')
sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=False
sc.render.resolution_x=1600;sc.render.resolution_y=940;sc.render.resolution_percentage=100
b.ops.object.camera_add(location=(1.8,-25,15))
cam=sc.camera=b.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=18.1
cam.rotation_euler=(Vector((0,0,3.25))-cam.location).to_track_quat('-Z','Y').to_euler()
for ar in b.context.screen.areas:
 if ar.type=='VIEW_3D':
  ar.spaces.active.region_3d.view_perspective='CAMERA'
  ar.spaces.active.shading.color_type='VERTEX'
  ar.spaces.active.shading.light='FLAT'
  ar.spaces.active.overlay.show_overlays=False
b.ops.object.select_all(action='DESELECT')
for o in sc.objects:
 if o.type=='MESH':o.select_set(True)
b.context.view_layer.objects.active=beam
b.ops.export_scene.gltf(filepath=path('../../game/models/balance/Balance.glb'),use_selection=True,export_vertex_color='ACTIVE',export_yup=True)
print('TRIS',sum(len(p.vertices)-2 for o in sc.objects if o.type=='MESH' for p in o.data.polygons))
b.ops.wm.save_as_mainfile(filepath=path('Balance.blend'))
import json,struct
file=path('../../game/models/balance/Balance.glb')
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
doc['images']=[dict(name='BalancePalette',bufferView=len(doc['bufferViews']),mimeType='image/png')]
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
sc.world.use_nodes=True
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=rgb('c2d1dc')+[1]
for i in range(5):
 b.ops.mesh.primitive_circle_add(vertices=64,radius=1,fill_type='NGON',location=(0,.04*i,-.04+.005*i))
 o=b.context.object;o.scale=(2.95-.23*i,1.36-.1*i,1)
 m=mat.copy()
 e=next(v for v in m.node_tree.nodes if v.type=='EMISSION')
 m.node_tree.links.remove(e.inputs[0].links[0])
 e.inputs[0].default_value=rgb(['b6c7d5','aabccc','99abbe','8a9db3','778ba4'][i])+[1]
 o.data.materials.append(m)
sc.render.filepath=path('Preview.png');b.ops.render.render(write_still=True)

