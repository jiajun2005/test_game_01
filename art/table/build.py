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
import random
random.seed(92)
gold='d69a4b';lit='ffcf79';bronze='96522b';red='be3e27';ruby='812622'
wood='713728';walnut='48212a';edge='281927';deep='181527';teal='237372';mint='68beb0'
def flat(pts,z,c):
 start=len(V)
 if sum(a*d-bb*cc for (a,bb),(cc,d) in zip(pts,pts[1:]+pts[:1]))<0:pts=pts[::-1]
 V.extend([Vector((x,y,z))-origin for x,y in pts])
 F.append(list(range(start,len(V))));C.append(c)
def polar(x,y,r,a):return x+r*cos(a),y+r*sin(a)
def arc(x,y,r,a=0,e=2*pi,n=48):return [polar(x,y,r,a+(e-a)*j/n) for j in range(n+1)]
def line(p,q,w,z,c):
 x,y=p;u,v=q;L=math.hypot(u-x,v-y)
 a=(v-y)*w/(2*L);d=(x-u)*w/(2*L)
 flat([(x+a,y+d),(u+a,v+d),(u-a,v-d),(x-a,y-d)],z,c)
def stroke(path,w,z,c):
 for a,d in zip(path,path[1:]):line(a,d,w,z,c)
def circle(x,y,r,z,c,n=48,angle=0):
 flat(arc(x,y,r,angle,angle+2*pi,n)[:-1],z,c)
def trim(w,h,t,z,c):
 for s in [-1,1]:
  line((-w,s*h),(w,s*h),t,z,c);line((s*w,-h),(s*w,h),t,z,c)
root=begin('LacquerTable',(0,0,0))
for z,w,h,t,c in [(-1.18,23.3,19.3,.31,edge),(-1.02,23.54,19.54,.09,bronze),(-.85,23,19,.29,ruby),(-.62,24,20,.22,edge),(-.48,24.1,20.1,.11,gold),(-.25,24,20,.39,wood),(-.05,23.7,19.7,.07,walnut)]:
 box(0,0,z,w,h,t,c,.53,.035)
# Hand-cut walnut grain, running along each plank
for i in range(11):
 y=1.56*(i-5)
 box(0,y,-.06,20.96,1.544,.12,['69332b','71392e','773e2e','60302a'][i%4],.025,.022)
 for j in range(11):
  x=random.uniform(-10.2,5.6);length=random.uniform(1,min(10,10.35-x))
  mid=y+random.uniform(-.61,.61)
  linepts=[(x+length*l/9,mid+sin(l*.78+i)*.047+random.uniform(-.02,.02)) for l in range(10)]
  flat(linepts+[(u,v-.018-.026*sin((u-x)/length*pi)) for u,v in linepts[-2:0:-1]],.003,random.choice(['562629','894535','5e312e']))
for s in [-1,1]:
 box(0,s*9.18,-.04,21.12,1.14,.105,'482331',.14,.035)
 box(s*11.1,0,-.04,1.17,19.5,.105,'482331',.14,.035)
finish()
begin('BrassKeyFret',(0,0,0),root)
trim(10.62,8.69,.055,.02,gold);trim(11.56,9.59,.06,.021,gold)
for s in [-1,1]:
 for vertical in [False,True]:
  count=14 if vertical else 18
  for i in range(count):
   x=(i-(count-1)/2)*1.09
   steps=[(-.55,-.29),(.32,-.29),(.32,.1),(-.14,.1),(-.14,-.06),(.09,-.06)]
   steps2=[(-.55,-.29),(-.55,.3),(.55,.3),(.55,-.29)]
   for pts in [steps,steps2]:
    stroke([((11.1+v)*s,x+u) if vertical else (x+u,(9.14+v)*s) for u,v in pts],.078,.025,bronze)
 for q in [-1,1]:
  box(10.92*s,8.91*q,-.19,2.22,2.25,.52,bronze,.45,.07)
  box(10.92*s,8.91*q,.064,1.93,1.96,.07,gold,.4,.03)
  for r,z,c in [(.82,.105,walnut),(.66,.11,teal),(.49,.115,gold),(.27,.12,edge)]:
   circle(10.92*s,8.91*q,r,z,c,4)
  disk(10.92*s,8.91*q,.15,.185,.1,mint,8,False,.6)
  for u,v in [(9.6,7.8),(8.5,7.8),(9.6,6.7)]:
   circle(u*s,v*q,.116,.018,gold,4)
  stroke([(s*u,q*v) for u,v in [(7,8.12),(9.95,8.12),(9.95,5.1)]],.056,.018,gold)
finish()
begin('BaguaInlay',(0,0,0),root)
for j,(r,c) in enumerate([(4.9,'522829'),(4.73,bronze),(4.64,walnut),(4.43,'67302a'),(3.3,bronze),(3.22,walnut)]):
 circle(0,0,r,.007+j*.002,c,8,pi/8)
for j,(r,c) in enumerate([(2.92,gold),(2.84,teal),(2.62,edge),(2.45,gold),(2.36,deep)]):
 circle(0,0,r,.019+j*.002,c,64)
flat(arc(0,0,2.36,0,pi,32)+arc(-1.18,0,1.18,pi,2*pi,16)[1:]+arc(1.18,0,1.18,pi,0,16)[1:-1],.029,'dba857')
circle(-1.18,0,.27,.031,deep,20);circle(1.18,0,.27,.031,'dba857',20)
for j,bits in enumerate([7,3,5,1,0,4,2,6]):
 a=j*pi/4
 for h in range(3):
  r=3.32+h*.28
  for u,v in ([(-.77,.77)] if bits&(1<<h) else [(-.77,-.12),(.12,.77)]):
   line(polar(*polar(0,0,r,a),u,a+pi/2),polar(*polar(0,0,r,a),v,a+pi/2),.145,.022,gold)
 circle(*polar(0,0,4.05,a+pi/8),.118,.022,gold,4)
finish()
# Tapered legs with flared horse-hoof feet
for sx in [-1,1]:
 for sy in [-1,1]:
  x=sx*10.53;y=sy*8.53
  begin('HoofLeg',(x,y,-1),root)
  def leg(z,r,offset=0):
   k=r*.73
   return [(x+u-sx*offset,y+v-sy*offset,z) for u,v in [(-k,-r),(k,-r),(r,-k),(r,k),(k,r),(-k,r),(-r,k),(-r,-k)]]
  solid([leg(-10.8,.63,.11),leg(-10.55,.79,.14),leg(-10,.76,.15),leg(-9.57,.54),leg(-8.9,.5),leg(-3.6,.67),leg(-1.1,.72)],[edge,wood,walnut,wood,wood,walnut])
  for z,r,t,c in [(-10.49,.83,.12,gold),(-9.56,.64,.28,edge),(-9.35,.61,.12,gold),(-9.08,.57,.34,ruby),(-8.86,.59,.075,bronze),(-3.95,.72,.16,bronze),(-3.7,.75,.34,edge),(-3.45,.74,.12,gold)]:
   shift=.14 if z<-10 else 0
   box(x-sx*shift,y-sy*shift,z,r*2,r*2,t,c,.19,.029)
  finish()
def relief(x,y,z,r,c,n=12):
 start=len(V)
 for i in range(n):
  a=i*2*pi/n
  V.append(Vector((x+r*cos(a),y,z+r*sin(a)))-origin)
 F.append(list(range(start,len(V))));C.append(c)
for j in range(4):
 L=10.53 if j%2==0 else 8.53
 begin('CloudApron',(0,0,0),root)
 Y=-19.06+L
 box(0,Y,-2.02,2*L,.74,1.62,walnut,.12,.055)
 box(0,Y-.39,-1.61,2*L,.1,.13,red)
 box(0,Y-.39,-2.64,2*L,.1,.09,bronze)
 for i in range(-4,5):
  x=i*(L-1)/4.5
  disk(x,Y-.41,-2.12,.38,.08,bronze,4,True)
  relief(x,Y-.458,-2.12,.26,teal,4)
  relief(x,Y-.47,-2.12,.12,gold,6)
 for s in [-1,1]:
  def carving(pts,y,t,c):plate([(s*(L-u),z) for u,z in pts],Y+y,t,c)
  carving([(.35,-2.69),(6,-2.69),(5.54,-3.1),(3.7,-3.12),(3.4,-3.55),(2.44,-3.56),(1.86,-4.2),(1.58,-4.95),(.4,-5.59)],0,.55,wood)
  carving([(.59,-2.82),(4.95,-2.82),(3.4,-2.98),(3,-3.33),(1.89,-3.34),(1.42,-3.95),(1.41,-4.57),(.59,-4.96)],-.31,.08,edge)
  carving([(.61,-3),(2.94,-3),(2.63,-3.21),(1.26,-3.21),(1.26,-4.41),(.59,-4.75)],-.37,.07,bronze)
  # cloud scroll
  for u,z,r in [(2.71,-3.27,.53),(2.04,-3.61,.43),(3.36,-3.04,.32)]:
   for delta,radius,c in [(0,r,edge),(.07,r*.85,gold),(.14,r*.64,teal),(.2,r*.29,bronze)]:
    if delta==0:disk(s*(L-u),Y-.38,z,radius,.27,c,10,True)
    else:relief(s*(L-u),Y-.52-delta*.22,z,radius,c,12)
  box(s*L,Y-.73,-2.26,1.06,.11,1.78,bronze,.06)
  box(s*L,Y-.8,-2.26,.84,.07,1.55,walnut,.05)
  disk(s*L,Y-.86,-2.26,.37,.09,gold,4,True)
  disk(s*L,Y-.91,-2.26,.21,.09,jade,4,True)
 finish()
 group.rotation_euler.z=j*pi/2
 # bronze coin pendants at the side rails
 if j%2:
  begin('CoinKnots',(0,0,0),root)
  for s in [-1,1]:
   X=s*(L-1.35)
   y=Y-1
   disk(X,Y-.66,-2.29,.14,.83,bronze,8,True)
   box(X,y,-3.38,.11,.12,3.74,red)
   for r,z,c in [(.23,-2.29,gold),(.23,-3.09,red),(.19,-3.5,jade),(.17,-4.99,gold)]:
    disk(X,y-.07,z,r,.25,c,8,True,.8)
   for r,d,c in [(.64,0,edge),(.6,.06,gold),(.49,.12,bronze)]:
    if d==0:disk(X,y,-4.29,r,.14,c,16,True)
    else:relief(X,y-.06-d,-4.29,r,c,16)
   box(X,y-.2,-4.29,.45,.07,.45,gold)
   box(X,y-.25,-4.29,.31,.06,.31,edge)
   for i in range(5):
    disk(X+(i-2)*.131,y,-6.17+.07*abs(i-2),.12,1.91,red if i%2==0 else ruby,6,False,.56)
   disk(X,y,-5.24,.3,.39,red,10)
   disk(X,y,-5.45,.32,.095,gold,10)
  finish()
  group.rotation_euler.z=j*pi/2
sc.view_settings.view_transform='Standard'
sc.world=b.data.worlds.new('Backdrop')
sc.render.engine='CYCLES';sc.cycles.samples=8;sc.cycles.use_denoising=False
sc.render.resolution_x=1440;sc.render.resolution_y=1080;sc.render.resolution_percentage=100
b.ops.object.camera_add(location=(-26,-38,25))
cam=sc.camera=b.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=36
def aim(z):cam.rotation_euler=(Vector((0,0,z))-cam.location).to_track_quat('-Z','Y').to_euler()
aim(-4.5)
sc.world.use_nodes=True
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=rgb('cabdb1')+[1]

for ar in b.context.screen.areas:
 if ar.type=='VIEW_3D':
  ar.spaces.active.region_3d.view_perspective='CAMERA'
  ar.spaces.active.shading.color_type='VERTEX'
  ar.spaces.active.shading.light='FLAT'
  ar.spaces.active.overlay.show_overlays=False
b.ops.object.select_all(action='DESELECT')
for o in sc.objects:
 if o.type=='MESH':o.select_set(True)
b.context.view_layer.objects.active=root
b.ops.export_scene.gltf(filepath=path('Table.glb'),use_selection=True,export_vertex_color='ACTIVE',export_yup=True)
print('TRIS',sum(len(p.vertices)-2 for o in sc.objects if o.type=='MESH' for p in o.data.polygons))
b.ops.wm.save_as_mainfile(filepath=path('Table.blend'))
import json,struct
file=path('Table.glb')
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
doc['images']=[dict(name='TablePalette',bufferView=len(doc['bufferViews']),mimeType='image/png')]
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
for i in range(4):
 b.ops.mesh.primitive_circle_add(vertices=64,radius=1,fill_type='NGON',location=(.4,.4,-10.95+.03*i))
 o=b.context.object;o.scale=(17-i,13-i*.72,1)
 m=mat.copy()
 e=next(v for v in m.node_tree.nodes if v.type=='EMISSION')
 m.node_tree.links.remove(e.inputs[0].links[0])
 e.inputs[0].default_value=rgb(['bcb0a6','b4a49d','ab9a94','a4928e'][i])+[1]
 o.data.materials.append(m)
sc.render.filepath=path('Preview.png');b.ops.render.render(write_still=True)
scale=path('scale.blend')
if not os.path.exists(scale):scale=path('../balance/Balance.blend')
with b.data.libraries.load(scale) as (data,loaded):
 loaded.objects=[v for v in data.objects if v!='Camera']
for obj in loaded.objects:
 if obj:sc.collection.objects.link(obj)
cam.location=(-32,-6,28);aim(-2.9);cam.data.ortho_scale=36
sc.render.filepath=path('WithBalance.png');b.ops.render.render(write_still=True)

