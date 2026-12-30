"""Blender 5.x: blender -b -t 4 -P art/room/build.py. Local front is -Y."""
import bpy
from math import sin, cos, pi, tau
from mathutils import Vector
from pathlib import Path
import random, json, struct, zlib

here = Path(__file__).resolve().parent
target = here.parents[1] / 'game/models/room'
target.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
random.seed(34)
ink, dark, wood, cedar = '151324','311d2c','72332b','a74a32'
bronze, gold, light, silk = '99542e','e5a454','ffda84','ffe7b1'
green, jade, mint = '104047','217674','60c2ae'
wine, red, coral = '84232a','d5412c','ff7541'
mat = bpy.data.materials.new('Lacquer')
mat.use_nodes = True
nodes = mat.node_tree.nodes
nodes.clear()
attr = nodes.new('ShaderNodeVertexColor')
attr.layer_name = 'Paint'
emit = nodes.new('ShaderNodeEmission')
links = mat.node_tree.links
links.new(attr.outputs[0],emit.inputs[0])
links.new(emit.outputs[0],nodes.new('ShaderNodeOutputMaterial').inputs[0])
verts, faces, colors = [], [], []
def loft(rows, c):
    n = len(rows[0])
    start = len(verts)
    for row in rows:
        verts.extend(row)
    faces.append(list(range(start,start+n))[::-1])
    colors.append(c if isinstance(c,str) else c[0])
    for j in range(len(rows)-1):
        for i in range(n):
            a,b = start+i,start+(i+1)%n
            faces.append((a,b,b+n,a+n))
            colors.append(c if isinstance(c,str) else c[j])
        start += n
    faces.append(list(range(start,start+n)))
    colors.append(c if isinstance(c,str) else c[-1])

def bake_palette(doc, buf, name):
    # Same nearest-filtered, embedded palette technique as art/table/build.py.
    attrs = doc['meshes'][0]['primitives'][0]['attributes']
    attrs['TEXCOORD_0'] = attrs.pop('COLOR_0')
    accessor = doc['accessors'][attrs['TEXCOORD_0']]
    view = doc['bufferViews'][accessor['bufferView']]
    assert accessor['componentType']==5123 and view.get('byteStride',8)==8
    offset = view.get('byteOffset',0)+accessor.get('byteOffset',0)
    palette = {}
    for j in range(offset, offset+accessor['count']*8, 8):
        color = bytes(round(255*max(0,1.055*(v/65535)**(1/2.4)-.055)) for v in struct.unpack_from('<3H',buf,j))
        i = palette.setdefault(color,len(palette))
        assert i<256
        struct.pack_into('<ff',buf,j,(i%16+.5)/16,(i//16+.5)/16)
    accessor.update(componentType=5126,type='VEC2')
    accessor.pop('normalized',None)
    def chunk(tag,payload):
        return struct.pack('>I',len(payload))+tag+payload+struct.pack('>I',zlib.crc32(tag+payload))
    cells = list(palette)+[bytes(3)]*(256-len(palette))
    pixels = b''.join((b'\0'+b''.join(c*8 for c in cells[i:i+16]))*8 for i in range(0,256,16))
    png = b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',128,128,8,2,0,0,0))
    png += chunk(b'IDAT',zlib.compress(pixels,9))+chunk(b'IEND',b'')
    doc['images']=[dict(name=name+'Palette',bufferView=len(doc['bufferViews']),mimeType='image/png')]
    doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(png)))
    buf.extend(png)
    doc['buffers'][0]['byteLength']=len(buf)
    buf.extend(bytes(-len(buf)%4))
    doc['samplers']=[dict(magFilter=9728,minFilter=9728)]
    doc['textures']=[dict(source=0,sampler=0)]

def finish(name, location, yaw=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    mesh.materials.append(mat)
    paint = mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    for face,col in zip(mesh.polygons,colors):
        dot = face.normal.dot(Vector((-.38,-.52,.77)))
        k = 1 if dot>.65 or col.startswith('#') else .79 if dot>.22 else .49 if dot>-.3 else .28
        rgb = [((v/255+.055)/1.055)**2.4*k for v in bytes.fromhex(col.strip('#'))]+[1]
        for i in face.loop_indices:
            paint.data[i].color = rgb
    verts.clear()
    faces.clear()
    colors.clear()
    obj.select_set(True)
    file = target / (name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(file),use_selection=True,export_vertex_color='ACTIVE',export_yup=True)
    # Preserve the cel shading in Godot independently of scene lights.
    data = file.read_bytes()
    end = 20+struct.unpack_from('<I',data,12)[0]
    doc = json.loads(data[20:end])
    buf = bytearray(data[end+8:])
    bake_palette(doc,buf,name)
    doc['materials'] = [dict(name=name, extensions={'KHR_materials_unlit':{}},
                             pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=0))]
    doc['extensionsUsed'] = ['KHR_materials_unlit']
    body = json.dumps(doc,separators=(',',':')).encode()
    body += b' '*(-len(body)%4)
    file.write_bytes(data[:8]+struct.pack('<II',28+len(body)+len(buf),len(body))+b'JSON'+body+struct.pack('<I',len(buf))+b'BIN\0'+buf)
    obj.select_set(False)
    obj.location = location
    obj.rotation_euler.z = yaw

def box(x,y,z,w,d,h,c,r=.05,angle=0):
    a,b = w/2,d/2
    r = min(a*.8,b*.8,r)
    pts = [(-a+r,-b),(a-r,-b),(a,-b+r),(a,b-r),(a-r,b),(-a+r,b),(-a,b-r),(-a,-b+r)]
    loft([[(x+u*cos(angle)-v*sin(angle),y+v*cos(angle)+u*sin(angle),t) for u,v in pts]
          for t in (z-h/2,z+h/2)],c)

def lathe(x,y,profile,c,n=16,depth=1):
    loft([[(x+r*cos(t*tau/n),y+r*depth*sin(t*tau/n),z) for t in range(n)] for z,r in profile],c)

def disk(x,y,z,r,h,c,n=16,depth=1):
    lathe(x,y,[(z-h/2,r),(z+h/2,r)],c,n,depth)

def rod(p,q,r,c,end=None,n=10):
    axis = (Vector(q)-Vector(p)).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    loft([[Vector(pos)+rad*(cos(t*tau/n)*u+sin(t*tau/n)*v) for t in range(n)]
          for pos,rad in [(p,r),(q,end if end!=None else r)]],c)

def path(pts,r,c):
    for p,q in zip(pts,pts[1:]):
        rod(p,q,r,c)

def panel(pts,y,d,c):
    if sum(a*e-b*f for (a,b),(f,e) in zip(pts,pts[1:]+pts[:1]))<0:
        pts = pts[::-1]
    loft([[(x,t,z) for x,z in pts] for t in (y+d/2,y-d/2)],c)

def medallion(x,y,z,r,c,d=.09,n=24):
    rod((x,y+d/2,z),(x,y-d/2,z),r,c,n=n)

def tassel(x,y,z,h,c=red):
    rod((x,y,z),(x,y,z-.32*h),.052,gold)
    lathe(x,y,[(z-h,.14*h),(z-.52*h,.067*h),(z-.42*h,.105*h),
               (z-.32*h,.07*h),(z-.24*h,.09*h),(z-.17*h,.02*h)],[c,gold,c,light,gold],10)
    for i in (-1,0,1):
        rod((x+i*h*.027,y-h*.06,z-h*.53),(x+i*h*.067,y-h*.11,z-h*.96),.022,coral)

def shadow(x,y,w,d):
    for i,c in enumerate(['221a28','161421','100f1c']):
        disk(x,y,.015+i*.012,w*(1-i*.105),.01,'#'+c,40,d/w)

# Horseshoe chairs with a swept crest, open arms and a pierced back splat.
for name,col,bright,pos,yaw in [('PlayerChair',jade,mint,-15,pi/2),('EnemyChair',wine,red,15,-pi/2)]:
    shadow(0,0,5.55,4.55)
    for s in (-1,1):
        for t in (-1,1):
            x,y = s*3.22,t*2.85
            lathe(x,y,[(0,.45),(.34,.45),(.51,.38),(.7,.33),(5.35,.45),(5.84,.41)],
                  [dark,gold,bronze,wood,dark],8)
            disk(x,y,4.65,.46,.15,gold,8)
            rod((x,y,4.4),(x-s*1.5,y,5.35),.18,wood)
        box(0,s*2.85,1.7,6.4,.38,.43,wood)
        box(s*3.22,0,2.05,.36,5.7,.39,wood)
        rod((s*3.22,2.85,5.8),(s*3.48,3.38,13.56),.34,wood)
        rod((s*3.22,-2.45,5.9),(s*3.32,-2.62,8.76),.29,cedar)
        for z in (6.5,8.3):
            disk(s*3.3,-2.55,z,.34,.17,gold)
        arm = [(s*3.32,-3.12,8.64),(s*3.4,-2.4,8.92),(s*3.51,1.3,9.05),(s*3.41,3.02,9.76)]
        path(arm,.4,wood)
        path([(x,y,z+.36) for x,y,z in arm],.069,gold)
        rod(arm[0],arm[1],.413,bronze)
        medallion(s*3.32,-3.28,8.63,.21,gold)
        for y in (.1,1.15):
            box(s*3.36,y,7.66,.27,.27,2.8,wood)
    for z,w,d,h,c in [(5.35,7.7,6.95,.45,dark),(5.61,7.88,7.13,.13,gold),
                      (5.88,7.85,7.1,.44,wood),(6.15,7.18,6.6,.18,dark),
                      (6.33,6.98,6.3,.24,col),(6.48,6.64,5.98,.08,bright),(6.54,6.45,5.8,.08,col)]:
        box(0,0,z,w,d,h,c,.44)
    for w,y,c in [(1.56,2.85,wood),(1.36,2.63,gold),(1.25,2.57,dark)]:
        panel([(-w,6.5),(-w*.72,9),(-w,13.7),(w,13.7),(w*.72,9),(w,6.5)],y,.17,c)
    for r,y,c in [(1.45,2.36,bronze),(1.28,2.26,gold),(1.12,2.17,col)]:
        medallion(0,y,10.95,r,c)
    panel([(0,11.91),(.32,11.23),(.89,10.95),(.32,10.67),(0,9.99),(-.32,10.67),(-.89,10.95),(-.32,11.23)],2.08,.06,light)
    crest=[(-4.36,3.38,13.65),(-3.5,3.38,13.34),(-1.38,3.38,13.96),(1.38,3.38,13.96),(3.5,3.38,13.34),(4.36,3.38,13.65)]
    path(crest,.54,wood)
    path([(x,y-.47,z+.16) for x,y,z in crest],.09,gold)
    for i in (0,-1):
        rod(crest[i],crest[i+1 if i==0 else -2],.56,bronze)
    box(0,3.38,13.97,2.05,1.12,1.2,col,.18)
    for r,y,c in [(1.44,3,bronze),(1.27,3.09,gold),(1.11,3.18,col),(.84,3.27,green if col==jade else wine)]:
        medallion(0,y,10.95,r,c,.1,12)
    for z in (10.95,14):
        size=.72 if z<12 else .48
        panel([(0,z+size),(size,z),(0,z-size),(-size,z)],3.99 if z>12 else 3.36,.08,light)
    for s in (-1,1):
        rod((s*3.39,3.18,10.42),(s*3.41,3.23,10.78),.38,bronze)
        rod((s*3.45,3.32,12.66),(s*3.47,3.36,13.09),.38,gold)
    finish(name,(pos,0,0),yaw)

# Freestanding moon mirror. The enemy queue is drawn on the front in Godot.
shadow(0,0,12.2,3.4)
for s in (-1,1):
    x=s*9.86
    for z,w,d,h,c in [(.38,3.2,5.8,.76,dark),(.85,3,5.6,.2,gold),(1.22,2.66,5.2,.55,wood),
                      (1.63,2.23,3.1,.32,bronze)]:
        box(x,0,z,w,d,h,c,.32)
    lathe(x,0,[(1.78,1),(2.8,.73),(3,.78),(3.32,.62),(22.5,.62),(22.8,.76),(23.2,.7),(24.3,.08)],
          [wood,gold,bronze,wood,gold,red,gold],8)
    for z in (5.2,15.8,20.3,21.9):
        disk(x,0,z,.68,.22,gold,8)
    for t in (-1,1):
        rod((x,t*2.19,1.35),(x,0,5.2),.26,cedar)
    box(s*9.04,0,21.8,2.25,1.42,.89,bronze)
    medallion(x,-.76,21.8,.6,gold)
    medallion(x,-.83,21.8,.43,jade)
    tassel(s*10.65,-.51,21.52,5.3)
    path([(x,0,6),(s*7.4,0,6),(s*7.4,0,9),(s*5.7,0,9),(s*5.7,0,7.6)],.36,wood)
for z in (3.5,11.55):
    box(0,0,z,19.8,.96,.72,wood)
    box(0,-.5,z,19.5,.09,.13,gold)
for i in range(-4,5):
    x=i*1.92
    path([(x-.86,0,3.6),(x-.86,0,7),(x+.86,0,7),(x+.86,0,5),(x,0,5),(x,0,6.1)],.17,bronze)
for r,y,d,c in [(9.25,0,1.35,dark),(9.12,-.39,.81,bronze),(8.98,-.76,.31,gold),
                (8.8,-.89,.16,wine),(8.08,-.96,.15,gold),(7.91,-1.04,.15,green),
                (7.73,-1.1,.12,light),(7.61,-1.16,.1,'#15383f')]:
    medallion(0,y,22.6,r,c,d,96)
# Slanting bands of reflected light clipped to the glass.
for a,b,c in [(-6.72,-6.33,'214950'),(-5.92,-4.42,'245459'),(-4.24,-4,'346369'),
              (-3.43,-2.3,'19444b'),(1.72,2.17,'19444b'),(4.64,5.92,'245459'),(6.18,6.45,'386467')]:
    arc=[]
    for sign in (1,-1):
        for i in (range(13) if sign==1 else reversed(range(13))):
            u=a+(b-a)*i/12
            v=sign*(7.57**2-u*u)**.5
            arc.append((u*cos(.38)+v*sin(.38),22.6+v*cos(.38)-u*sin(.38)))
    panel(arc,-1.233,.018,'#'+c)
for i in range(64):
    a=i*tau/64
    def polar(r,t):
        return (r*cos(t),22.6+r*sin(t))
    panel([polar(8.16,a),polar(8.45,a-.043),polar(8.73,a),polar(8.45,a+.043)],-1,.09,gold if i%2 else light)
    if i%8==0:
        x,z=polar(8.48,a)
        for r,y,c in [(.67,-1.1,bronze),(.55,-1.23,light),(.4,-1.32,jade),(.23,-1.39,mint)]:
            medallion(x,y,z,r,c,.16,8)
finish('MoonMirror',(24,0,0),-pi/2)

# The fire rests in a low bronze tripod.
shadow(0,0,5.45,5.2)
for i in range(3):
    a=tau*i/3-pi/2
    rod((cos(a)*2.76,sin(a)*2.76,.06),(cos(a)*2.18,sin(a)*2.18,2.4),.38,bronze,.62,8)
lathe(0,0,[(.8,1.8),(1.2,2.7),(2.45,3.62),(2.6,3.77),(3.08,3.79),(3.32,3.97),(3.48,3.97),(3.5,3.6)],
      [bronze,green,gold,bronze,wood,gold,dark],24)
disk(0,0,3.54,3.48,.09,'#f14920',24)
for i in range(16):
    a=i*tau/16
    rod((3.15*cos(a),3.15*sin(a),1.8),(3.39*cos(a),3.39*sin(a),1.68),.26,gold,n=6)
for s in (-1,1):
    path([(s*3.35,-.7,3),(s*4.68,-.7,4),(s*4.68,.7,4),(s*3.35,.7,3)],.24,gold)
for i in range(7):
    a=i*tau/7
    p=Vector((3.48*cos(a),3.48*sin(a),3.99))
    q=Vector((.76*cos(a+.84),.76*sin(a+.84),5.5))
    rod(p,q,.54,dark,.43,8)
    rod(p,p+(p-q)*.04,.43,cedar,n=8)
    rod(p,p+(p-q)*.05,.26,wood,n=8)
for i in range(17):
    a=i*2.4
    r=2.48*(i/16)**.65
    h=(9.8-1.88*r)*random.uniform(.71,1.12)
    w=1.13-.19*r
    x,y=r*cos(a),r*sin(a)
    loft([[(x+u*w+w*k*cos(t*tau/7),y+w*k*sin(t*tau/7),3.61+h*v) for t in range(7)]
          for v,k,u in [(0,.57,0),(.23,1,0),(.48,.65,.45),(.72,.32,.18),(1,.012,.7)]],
          ['#fffbb0','#ffce41','#ff8029','#f54320'])
for i in range(33):
    x,y,z=random.uniform(-2.7,2.7),random.uniform(-2.7,2.7),random.uniform(6,14)
    rod((x,y,z),(x+.1,y,z+.34),random.uniform(.04,.14),'#ffbe42',.01,5)
finish('Brazier',(-10,18.5,0))

def lantern(x,y,z,r):
    lathe(x,y,[(z+a*r,b*r) for a,b in [(-1.44,.58),(-1.26,.61),(-1,.8),(-.5,1),
          (.5,1),(1,.8),(1.26,.61),(1.47,.6)]],[dark,'#e23c19','#ff7326','#ffce66','#ff932e','#f0531e',dark],12)
    for a,b in [(-1.22,.66),(-.5,1.02),(.5,1.02),(1.22,.66)]:
        disk(x,y,z+a*r,r*b,.065,bronze,12)
    for i in range(8):
        a=i*tau/8
        path([(x+r*k*cos(a),y+r*k*sin(a),z+r*t) for t,k in [(-1.24,.64),(-.5,1.01),(.5,1.01),(1.24,.64)]],.035,wood)
    tassel(x,y,z-r*1.41,1.75*r)

def cabinet(w,d,h):
    shadow(0,0,w*.68,d*.88)
    for s in (-1,1):
        for t in (-1,1):
            x,y=s*(w/2-.88),t*(d/2-.71)
            box(x,y,h*.48,.85,.85,h*.96,wood,.14)
            for z in (.39,h-.94):
                box(x,y,z,.9,.9,.48,bronze)
                box(x,y,z+.22,.94,.94,.1,gold)
        box(s*(w/2-.88),0,1.5,.49,d-1,.51,wood)
        box(0,s*(d/2-.71),1.5,w-1,.45,.47,wood)
    for z,off,t,c in [(h-2.4,1,.29,dark),(h-1.5,1,1.53,wood),(h-.64,.1,.41,dark),(h-.38,0,.15,gold),(h-.15,.04,.3,wood)]:
        box(0,0,z,w-off,d-off,t,c,.24)
    for i in (-1,0,1):
        x=i*(w-2.5)/3
        y=-d/2+.38
        box(x,y,h-1.55,(w-2.7)/3,.28,1.28,dark)
        box(x,y-.1,h-1.55,(w-3.6)/3,.18,1.08,cedar)
        medallion(x,y-.24,h-1.55,.36,gold)
        medallion(x,y-.38,h-1.55,.22,bronze,.23)
    for s in (-1,1):
        box(0,s*(d*.5-.24),h+.021,w-.45,.075,.04,gold)
        box(s*(w*.5-.24),0,h+.021,.075,d-.45,.04,gold)

def vessel(x,y,z,r,c):
    lathe(x,y,[(z+r*t,r*k) for t,k in [(0,.67),(.18,.7),(.8,1),(1.38,.85),(1.7,.41),(2,.42),(2.16,.5)]],
          [bronze,c,c,c,c,gold])
    disk(x,y,z+2.19*r,.37*r,.32*r,wood)
    disk(x,y,z+.83*r,r*1.02,.15*r,gold)

# Fox peddler: brocade kaftan, ivory mask, travelling chest, wares.
shadow(0,3,5,3.1)
box(0,4.6,10,8.6,3.55,10,dark,.45)
for z in (5.4,9.4,14.55):
    box(0,4.6,z,8.78,3.67,.5,bronze)
for s in (-1,1):
    rod((s*4,3.03,5),(s*4,3.03,15.7),.3,wood)
    for j in range(3):
        x=s*(2.47+j*.77)
        rod((x,3.95,14.65),(x,3.95,16+j*.45),.42,silk)
        disk(x,3.95,15.59,.46,.34,red)
lathe(0,2.44,[(.2,3.8),(.58,3.8),(1,3.7),(6.72,2.59),(7.55,2.65),(10.75,3.42),(11.42,2.86),(12.1,1.71)],
      [dark,gold,green,wine,jade,green,dark],16,.79)
for s in (-1,1):
    box(s*1.49,.58,.42,2,3,.84,dark,.58)
    rod((s*2.32,2.4,10.51),(s*4.22,.72,7.59),1.37,green,1.75)
    rod((s*4.22,.72,7.59),(s*3.58,-1,8.55),1.77,jade,1.57)
    rod((s*3.58,-1,8.55),(s*3.39,-1.4,8.76),1.59,gold,1.47)
    rod((s*3.39,-1.4,8.76),(s*3.21,-1.8,8.89),1.39,green)
    rod((s*3.21,-1.8,8.89),(s*2.77,-2.46,8.96),.72,dark,.59)
    for i in range(3):
        rod((s*(2.46+i*.36),-2.26,9.13),(s*(2.27+i*.36),-2.72,8.52),.19,cedar,.12)
    rod((s*1.8,.73,11.56),(-s*.64,.03,7.74),.51,wine)
    rod((s*1.58,.18,11.61),(-s*.78,-.34,7.92),.12,gold)
for i in range(15):
    a=(i-7)*.18
    medallion(2.84*sin(a),-.75+.86*abs(a),9.33+1.55*a*a,.32,red if i%3 else gold,.47,12)
medallion(0,-1,9.19,.73,bronze)
medallion(0,-1.12,9.19,.58,light)
box(0,-1.23,9.19,.43,.12,.43,dark)
tassel(0,-1,8.55,2.87)
# Hood and sculpted mask
lathe(0,1.37,[(11.3,2),(12.8,3.32),(15.38,3.12),(16.8,2.22),(17.34,.45)],dark,12,.9)
for s in (-1,1):
    for y,h,w,c in [(-.25,19.59,1.38,wood),(-.55,19.2,1.13,silk),(-.79,18.43,.75,red)]:
        panel([(s*(2.01-w),15.08),(s*(2.01+w),15.12),(s*3.47,h)],y,.44,c)
loft([[(r*cos(t*tau/12),y+r*.59*sin(t*tau/12),z) for t in range(12)]
      for z,r,y in [(11.48,.64,-1.69),(12.53,1.92,-1.01),(14.2,3.09,-.32),(15.66,2.61,-.18),(16.67,1.15,-.33)]],silk)
for s in (-1,1):
    # Swept eyes, brow and vermilion cheek marks
    for points,y,c in [([(.39,13.7),(1.12,14.46),(2.61,14.82),(1.85,13.97),(1.09,13.65)],-2.21,ink),
                       ([(.83,14),(1.86,14.36),(1.19,13.87)],-2.31,'#ffb336'),
                       ([(.55,14.68),(1.23,15.39),(2.17,15.45),(1.26,15)],-2.06,red),
                       ([(1.03,13.36),(2.4,13.8),(1.56,13.16)],-2.28,red),
                       ([(.97,13.06),(1.78,13.09),(1.27,12.8)],-2.23,red)]:
        panel([(s*x,z) for x,z in points],y,.08,c)
    tassel(s*2.94,-.44,13.93,3.75)
    medallion(s*2.94,-.5,13.95,.4,gold)
panel([(0,16.55),(.46,15.62),(0,14.42),(-.46,15.62)],-1.99,.12,red)
rod((0,-1.99,12.67),(0,-2.94,12.44),.91,silk,.43,8)
panel([(-.48,12.69),(.48,12.69),(0,12.15)],-3,.18,ink)
# Lantern yoke
rod((-5.21,1.54,.16),(-5.21,1.54,18.4),.23,wood)
rod((-7.24,1.54,17.8),(-3.92,1.54,17.8),.21,gold)
rod((-6.66,1.54,17.8),(-6.66,1.54,16.18),.07,red)
lantern(-6.66,1.54,14.41,1.3)
# Move the sales counter in front of the figure.
start=len(verts)
cabinet(11,4.26,6.43)
box(0,0,6.5,5,3.66,.11,wine)
for x,y,r,c in [(-4,0,.87,jade),(-2.7,-.8,.51,mint),(4,.22,.73,red),(2.75,-.62,.52,green)]:
    vessel(x,y,6.56,r,c)
for i in range(6):
    x=(i%3-1)*1.26
    y=(i//3-.5)*1.37
    for j in range(1+i%4):
        disk(x,y,6.68+.26*j,.61,.26,bronze,12)
        disk(x,y,6.76+.26*j,.58,.14,light,12)
    box(x,y,6.84+.26*(i%4),.36,.36,.03,wood)
for i in range(start,len(verts)):
    verts[i]=Vector(verts[i])+Vector((0,-3.88,0))
finish('FoxMerchant',(9,21,0),-.72)

# Scribe's bench with a cutting mat, gilded cards, paper rolls and tools.
cabinet(13.6,7.9,9)
box(0,-.57,9.08,8.32,5.42,.14,green)
for s in (-1,1):
    box(0,-.57+s*2.53,9.17,7.98,.06,.03,gold)
    box(s*3.96,-.57,9.17,.06,5.04,.03,gold)
for i in range(3):
    x=(i-1)*2.45
    for z,w,d,c in [(9.22,2.17,3.52,ink),(9.29,2.04,3.35,gold),(9.35,1.9,3.19,dark),
                    (9.4,1.63,2.89,[wine,jade,wood][i])]:
        box(x,-.54,z,w,d,.08,c,.16)
    for r,z,c in [(.74,9.45,light),(.6,9.49,dark)]:
        disk(x,-.54,z,r,.06,c,8)
    box(x,-.54,9.54,.63,.63,.06,gold,angle=pi/4)
    for s in (-1,1):
        box(x,-.54+s*1.08,9.48,.87,.09,.05,silk)
for y,z in [(2.46,9.44),(3.36,9.44),(2.92,10.19)]:
    rod((-3.8,y,z),(3.6,y,z),.22,wood)
    rod((-3.36,y,z),(3.14,y,z),.44,silk)
    for x in (-2.5,2.5):
        rod((x,y,z),(x+.36,y,z),.47,wine)
lathe(5,1.85,[(9,.84),(9.33,.74),(11.32,.89),(11.55,.94)],[gold,wood,gold])
for i in range(-2,3):
    p=Vector((5,1.84,10))
    v=Vector((i*.16,.25*sin(i),1))
    q=p+v*(4.31+.53*cos(i*3))
    rod(p,q,.116,cedar)
    rod(q-v*.35,q,.15,gold)
    rod(q,q+v*1.05,.18,ink,.018)
disk(5.19,-1.9,9.19,1.08,.39,dark,12,1.28)
disk(5.19,-1.9,9.39,.83,.06,ink,12,1.26)
rod((-5.8,-2.85,9.32),(-5,-.52,9.32),.26,wood)
rod((-5.05,-.62,9.32),(-4.9,-.17,9.32),.28,gold)
rod((-4.9,-.17,9.32),(-4.52,.93,9.32),.23,'adcfcc',.012)
lathe(-5.42,2.57,[(9,1.02),(9.4,.9),(9.63,.24),(15.8,.17)], [bronze,gold,wood])
rod((-5.47,2.57,15.6),(-5.47,.19,15.6),.16,bronze)
rod((-5.47,.49,15.6),(-5.47,.49,14.57),.06,gold)
lantern(-5.47,.49,13.14,1.06)
finish('CardWorkbench',(8,-21,0),-2.37)

# Inlaid plank floor and painted contact shadows
for i in range(-14,15):
    width=61-max(0,abs(i)-9)*4.2
    y=i*2.2
    box(0,y,-.48,width,2.17,.96,['2d2230','352431','302231','362734'][i%4])
    for j in range(7):
        x=random.uniform(-width/2+4,width/2-4)
        box(x,y+random.uniform(-.88,.88),.007,random.uniform(1,7),.04,.01,'281e2b')
    for s in (-1,1):
        box(s*(13+i%5),y,.008,.04,2.16,.01,ink)
for h,r,c in [(-1.04,31.1,dark),(-1.28,31,bronze),(-1.55,30.9,ink)]:
    for s in (-1,1):
        box(0,s*(r-1),h,40,3,.32,c)
        box(s*(r-1),0,h,3,40,.32,c)
        for t in (-1,1):
            box(s*24.8,t*24.8,h,16,2.6,.32,c,angle=-s*t*pi/4)
for s in (-1,1):
    for delta,w,c in [(0,1.82,dark),(.77,.09,bronze),(-.77,.09,bronze)]:
        p=29.65+delta
        z=.032 if not delta else .052
        box(s*p,0,z,w,40,.056,c)
        box(0,s*p,z,40,w,.056,c)
        for t in (-1,1):
            box(s*(24.45+delta*.707),t*(24.45+delta*.707),z,14.4,w,.058,c,angle=-s*t*pi/4)
for s in (-1,1):
    for t in (-1,1):
        disk(s*10.42,t*8.6,.045,1.9,.012,ink)
shadow(0,0,15.5,12.48)
finish('Floor',(0,0,0))
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        view=area.spaces.active
        view.shading.color_type='VERTEX'
        view.shading.light='FLAT'
        view.overlay.show_overlays=False
        view.region_3d.view_distance=75
        view.region_3d.view_location=(0,0,10)
        view.region_3d.view_rotation=Vector((70,-16,-40)).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(here/'Room.blend'))

