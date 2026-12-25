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
base=begin('Fulcrum',(0,0,0))
for z,w,h,t,c in [(.13,3.96,2.64,.26,ink),(.28,3.85,2.53,.1,gold),(.46,3.57,2.39,.3,wood),(.66,3.28,2.19,.14,brass),(.82,3.14,2.1,.2,plum),(.94,3.26,2.16,.09,gold)]:
 box(0,0,z,w,h,t,c,.48,.04)
for q in [-1,1]:
 for s in [-1,1]:
  plate([(s*x,z) for x,z in [(0,.96),(1.43,.96),(1.1,1.14),(.63,2.26),(.57,2.67),(0,2.71)]],q*.58,.32,wood)
  plate([(s*x,z) for x,z in [(.83,1.04),(1.18,1.04),(.47,2.41),(.35,2.41)]],q*.76,.08,gold)
  for u,z,r in [(1.21,1.23,.43),(.85,1.5,.28),(1.62,1.12,.21)]:
   for off,k,c in [(0,1,ink),(.06,.88,gold),(.12,.68,'28605b'),(.16,.33,brass)]:
    disk(s*u,q*(.84+off),z,r*k,.09,c,12,True)
for s in [-1,1]:
 for u,z,r in [(1.21,1.23,.43),(.85,1.5,.28),(1.62,1.12,.21)]:
  disc(s*u,z,r*.82,.785,brass,12,True)
  disc(s*u,z,r*.58,.78,plum,12,True)
disc(0,2.52,.98,.837,brass,8,True)
disc(0,2.52,.86,.832,wood,8,True)
disk(0,0,2.52,.28,2.13,brass,16,True)
for q in [-1,1]:
 for r,y,c,n in [(1.05,.9,ink,8),(.99,1,gold,8),(.91,1.07,plum,8),(.68,1.12,gold,32),(.61,1.16,ink,40)]:
  disk(0,q*y,2.52,r,.11,c,n,True)
 # twin fish and eight trigrams
 vi=len(V);fi=len(F)
 for j,bits in enumerate([7,3,5,1,0,4,2,6]):
  a=j*pi/4
  for k in range(3):
   for t,w in ([(0,.32)] if bits&(1<<k) else [(-.1,.12),(.1,.12)]):
    r=.72+.062*k
    bar(r*cos(a)-t*sin(a),2.52+r*sin(a)+t*cos(a),w,.036,-1.134,ivory,True,a+pi/2)
 relief(arc(0,2.52,.595,0,pi,22)+arc(-.2975,2.52,.2975,pi,2*pi,12)[1:]+arc(.2975,2.52,.2975,pi,0,12)[1:-1],-1.22,ivory,True)
 disc(-.2975,2.52,.092,-1.227,ink,16,True)
 disc(.2975,2.52,.092,-1.227,ivory,16,True)
 if q==1:
  for v in V[vi:]:v.y*=-1
  for face in F[fi:]:face.reverse()
finish()
arm=2.68
beam=begin('BalanceBeam',(0,0,2.52),base)
for z,w,h,t,c in [(2.52,14.24,.78,.62,ink),(2.54,14.19,.82,.47,gold),(2.56,14.12,.86,.36,wood),(2.87,14.28,.94,.13,brass),(2.97,14.16,.83,.09,plum),(3.025,14,.19,.045,gold)]:
 box(0,0,z,w+4*(arm-3.4),h,t,c,.12)
for i in range(-25,26):
 bar(i*.0256,0,.018 if i%5==0 else .01,.74 if i%5==0 else .4,3.058,ivory if i%5==0 else gold)
for s,col in [(-1,jade),(1,red)]:
 for a in (1.24,1.62,2.0,3.33,3.7,4.07,4.44,4.81):
  for q in [-1,1]:
   plate([(s*(a+u),2.55+v) for u,v in [(-.18,-.138),(.16,-.138),(.16,.13),(-.085,.13),(-.085,.064),(.09,.064),(.09,-.068),(-.18,-.068)]],q*.44,.035,gold)
 for mult in (1,2):
  x=s*arm*mult
  for r,y,c in [(.44,0,ink),(.385,-.53,gold),(.3,-.59,plum),(.195,-.65,col)]:
   disk(x,y,2.52,r,1 if not y else .1,c,12,True)
  box(x,0,3.28,.46,.52,.68,brass,.08)
  disk(x,0,3.58,.39,.18,gold,12)
finish()
slide=begin('Slider',(0,0,3.08),beam)
box(0,0,3.16,.76,1.05,.16,ink,.1)
box(0,0,3.26,.7,.99,.09,red,.1)
# pierced square cash coin
for r,z,c in [(.646,3.31,ink),(.6,3.37,gold),(.514,3.42,brass)]:
 def sq(t):
  return (.18*cos(t)/max(abs(cos(t)),abs(sin(t))),.18*sin(t)/max(abs(cos(t)),abs(sin(t))))
 for j in range(32):
  a=j*pi/16;d=a+pi/16
  pts=[sq(a),(r*cos(a),r*sin(a)),(r*cos(d),r*sin(d)),sq(d)]
  relief(pts,z,c)
  if c==gold:
   solid([[(u,v,Z) for u,v in pts[1:3]+[(u*.9,v*.9) for u,v in pts[1:3][::-1]]] for Z in (3.30,z)],[c,c])
for s in [-1,1]:
 bar(.19*s,0,.065,.44,3.433,light)
 bar(0,.19*s,.44,.065,3.433,light)
 for j in [0,1]:disc(.38*s*j,.38*s*(1-j),.097,3.433,light,4)
plate([(-.2,3.28),(.2,3.28),(0,3.01)],-.56,.06,light)
for v in V:
 v.x*=.77;v.y*=.77
finish()
for s,col,pad in [(-1,jade,'1b504c'),(1,red,'6d272e')]:
 for mult,row in [(1,'Front'),(2,'Rear')]:
  x=s*arm*mult
  begin(('Player' if s<0 else 'Enemy')+row+'Tray',(x,0,3.65),beam)
  for z,w,h,t,c in [(3.66,1.15,2.08,.18,plum),(3.77,1.65,3.19,.13,brass),(3.94,2.29,4.28,.24,ink),(4.1,2.26,4.26,.11,gold),(4.21,2.13,4.13,.14,wood)]:
   box(x,0,z,w,h,t,c,.29,.04)
  for dy in [-1,1]:
   y=dy*(1.08/1.15)
   for z,w,c in [(4.3,2.12,ink),(4.35,2.04,col),(4.386,1.95,pad)]:
    box(x,y,z,w/1.12,w/1.15,.055,c,.22)
   for r,h,c in [(.58,4.42,ink),(.54,4.425,brass),(.51,4.43,pad)]:disc(x,y,r,h,c,8)
   # lotus seal oriented toward the player
   for j in range(8):
    a=j*pi/4
    relief([(x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a)) for u,v in [(.09,0),(.26,-.085),(.445,0),(.26,.085)]],4.435,col)
   disc(x,y,.115,4.44,gold,8)
   for off in ([-.115,.115] if mult==2 else [0]):
    bar(x-.79,y+off,.062,.52,4.432,ivory)
  for k in [-1,1]:
   box(x+k,0,4.34,.14,3.45,.18,brass,.05)
   box(x,k*2,4.34,1.62,.14,.18,gold,.05)
   for l in [-1,1]:
    box(x+k*.925,l*1.88,4.4,.38,.4,.19,plum,.07)
    disk(x+k*.925,l*1.88,4.51,.19,.065,gold,4,False,.8)
    disc(x+k*.925,l*1.88,.094,4.55,col,4)
  for q in [-1,1]:
   for k in [-1,1]:
    plate([(x+k*a,z) for a,z in [(.1,4.12),(.94,4.12),(.66,3.83),(.5,3.81),(.28,3.57),(.1,3.53)]],q*2.14,.07,wood)
    disk(x+k*.49,q*2.22,3.98,.184,.09,gold,10,True)
    disk(x+k*.49,q*2.28,3.98,.115,.055,pad,10,True)
   X=x;Y=q*2.21
   for r,d,c in [(.4,.04,ink),(.33,.11,gold),(.22,.18,col)]:
    disk(x,q*(2.18+d),3.99,r,.08,c,4,True)
   box(X,Y,3.42,.075,.075,.55,red)
   for z,r,t,c in [(3.41,.15,.2,gold),(3.21,.119,.2,col),(3.05,.17,.165,'b83922'),(2.935,.17,.07,gold)]:
    disk(X,Y,z,r,t,c,8)
   for j in range(-2,3):
    disk(X+j*.078,Y,2.55+.026*abs(j),.061,.72,'ba2b20' if j%2 else 'e14c2c',5,False,.54)
  for v in V:
   v.x*=1.12;v.y*=1.15
  finish()

assert abs(max(v.y for v in V))>2.5
sc.view_settings.view_transform='Standard'
sc.world=b.data.worlds.new('Backdrop');sc.world.color=rgb('bac8d5')
sc.render.engine='CYCLES';sc.cycles.samples=12;sc.cycles.use_denoising=False
sc.render.resolution_x=1600;sc.render.resolution_y=940;sc.render.resolution_percentage=100
b.ops.object.camera_add(location=(2.3,-25,16))
cam=sc.camera=b.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=15.4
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
b.ops.export_scene.gltf(filepath=path('../../game/models/compact/CompactBalance.glb') if os.path.isdir(path('../../game/models/compact')) else path('CompactBalance.glb'),use_selection=True,export_vertex_color='ACTIVE',export_yup=True)
print('TRIS',sum(len(p.vertices)-2 for o in sc.objects if o.type=='MESH' for p in o.data.polygons))
b.ops.wm.save_as_mainfile(filepath=path('CompactBalance.blend'))
import json,struct
file=path('../../game/models/compact/CompactBalance.glb') if os.path.isdir(path('../../game/models/compact')) else path('CompactBalance.glb')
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
doc['images']=[dict(name='CompactPalette',bufferView=len(doc['bufferViews']),mimeType='image/png')]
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
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=rgb('d1c4b4')+[1]
for i in range(5):
 b.ops.mesh.primitive_circle_add(vertices=64,radius=1,fill_type='NGON',location=(0,.04*i,-.04+.005*i))
 o=b.context.object;o.scale=(2.95-.23*i,1.36-.1*i,1)
 m=mat.copy()
 e=next(v for v in m.node_tree.nodes if v.type=='EMISSION')
 m.node_tree.links.remove(e.inputs[0].links[0])
 e.inputs[0].default_value=rgb(['c6b9ad','bbaea4','b2a39c','a9948a','97827c'][i])+[1]
 o.data.materials.append(m)
sc.render.filepath=path('Preview.png');b.ops.render.render(write_still=True)

for ob in list(sc.objects):
 if ob.name.startswith('Circle'):b.data.objects.remove(ob,do_unlink=True)
with b.data.libraries.load(path('Table.blend') if os.path.exists(path('Table.blend')) else path('../table/Table.blend')) as (src,dst):
 dst.objects=[name for name in src.objects if name!='Camera']
for ob in dst.objects:
 if ob:sc.collection.objects.link(ob)
cam.location=(-22,-30,27);cam.data.ortho_scale=34
cam.rotation_euler=(Vector((0,0,-1.7))-cam.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_y=1300
sc.render.filepath=path('WithTable.png')
b.ops.render.render(write_still=True)


