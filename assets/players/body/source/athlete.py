"""Regenerate: export trs_jersey from jersey.sculta to jersey.glb, then blender -b --factory-startup --python-exit-code 1 -P athlete.py."""
from pathlib import Path
from math import pi, sin, cos, tau, exp
import json
import struct
import bpy
import bmesh
from mathutils import Vector, Euler

src = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.import_scene.gltf(filepath=str(src / 'jersey.glb'))
block = bpy.context.object
assert .44 < block.dimensions.x < .46 and .59 < block.dimensions.z < .61
verts, faces, weights, texcoords, surfaces, colors = [], [], [], [], [], []
KIT, SKIN, LEATHER, TRIM, HAND = range(5)


def blend(a, b, amount):
    if amount <= .01:
        return {a: 1}
    if amount >= .99:
        return {b: 1}
    return {a: 1-amount, b: amount}


def vertex(co, binding, shade=1):
    verts.append(co)
    weights.append({binding: 1} if isinstance(binding, str) else binding)
    colors.append((shade, shade, shade, 1))
    return len(verts)-1


def face(ids, mat, uv):
    faces.append(ids)
    surfaces.append(mat)
    texcoords.extend([(u/512, 1-v/512) for u, v in uv])


# Each strip owns its seam loops. Front and back halves use separate panels of the TRS kit atlas.
def shell(rows, mat, binding, n=12, atlas=(260, 452, 248, 56), split=False, shape=None, shade=None):
    ox, oy, w, h = atlas
    rings = []
    for i, (z, x, y, rx, ry) in enumerate(rows):
        ring = []
        for j in range(n):
            a = pi + j*tau/n
            p = (x + rx*cos(a), y + ry*sin(a), z)
            if shape:
                p = shape(*p, a)
            weight = binding(*p) if callable(binding) else binding
            ring.append(vertex(p, weight, shade(i, a) if shade else 1))
        rings.append(ring)
    for i in range(len(rows)-1):
        t = lambda k: (rows[-1][0]-rows[k][0])/(rows[-1][0]-rows[0][0])
        for j in range(n):
            k = (j+1) % n
            ids = [rings[i][j], rings[i][k], rings[i+1][k], rings[i+1][j]]
            def panel(q):
                if not split:
                    return q/n
                half = int(j >= n//2)
                return .5*half + .25*(1-cos(tau*q/n-pi*half))
            uv = [(ox+2+(w-4)*panel(q), oy+2+(h-4)*t(r)) for q, r in ((j,i),(j+1,i),(j+1,i+1),(j,i+1))]
            face(ids, mat, uv)
    for idx in (0, -1):
        row = rings[idx]
        center = sum((Vector(verts[k]) for k in row), Vector())/n
        c = vertex(center, weights[row[0]], .82)
        cy = oy + (h-4 if idx == 0 else 4)
        for j in range(n):
            uv = [(ox+9, cy)] + [(ox+9+3*cos(tau*k/n), cy+3*sin(tau*k/n)) for k in (j, j+1)]
            face([c, row[j], row[(j+1)%n]], mat, uv)


def jersey(x, y, z, a):
    # Retopologize the Sculta blockout along the panel seams, shaping the chest and hem.
    hit, co, _, _ = block.ray_cast((0, 0, z), (cos(a), sin(a), 0))
    assert hit, z
    low = exp(-((z-1.02)/.13)**2)
    crease = .003*sin(9*a+3*z) + low*(.006*sin(12*a-8*z)+.004*sin(4*a+110*z))
    neckline = max(0, -sin(a))**3 * max(0, (z-1.474)/.055)
    return co.x + crease*cos(a), co.y + crease*sin(a), z + .004*low*sin(6*a)-.043*neckline


zs = [.9355,.945,.97,.99,1.01,1.034,1.055,1.09,1.14,1.21,1.29,1.36,1.409,1.45,1.473,1.495,1.511,1.529]
shell([(z,0,0,0,0) for z in zs], KIT, lambda x,y,z: blend('Pelvis','Spine',(z-.95)/.25), 28,
      (0,0,512,320), True, jersey, lambda i,a: .9+.065*sin(9*a+zs[i]*3)+.03*cos(i*2+a) if i<10 else .965)
bpy.data.objects.remove(block, do_unlink=True)
shell([(1.473,0,0,.066,.062),(1.532,0,0,.058,.059),(1.573,0,-.005,.056,.056),(1.632,0,-.009,.061,.063)], SKIN,
      lambda x,y,z: blend('Spine','Head',(z-1.55)/.1), 16, shade=lambda i,a: [.75,.92,.94,.70][i])
shell([(1.511,0,.003,.112,.094),(1.515,0,.003,.115,.096),(1.535,0,.003,.087,.08),(1.539,0,.003,.078,.072)],KIT,'Spine',24,
      (100,312,36,8),shape=lambda x,y,z,a:(x,y+.009*sin(a),z-.039*max(0,-sin(a))**3))
shell([(.823,0,.01,.132,.091),(.857,0,.009,.176,.112),(.924,0,.004,.179,.127),(.976,0,.002,.171,.115),(.994,0,0,.168,.11)],
      KIT,'Pelvis',20,(256,320,256,63),True)


def boot(x, ankle):
    # Last sections run heel-to-toe; the sole curves upward under the toes.
    last = [(-.074,.018,.059,.101),(-.061,.036,.036,.122),(-.032,.044,.028,.135),(.012,.044,.027,.123),(.047,.043,.029,.111),(.082,.047,.027,.093),(.117,.053,.025,.078),(.155,.051,.026,.068),(.188,.038,.032,.064),(.201,.018,.039,.056)]
    for sole in (False,True):
        rows = [(d*1.04 if sole else d,x,lo if sole else (lo+hi)/2,w+.001 if sole else w,.008 if sole else (hi-lo)/2) for d,w,lo,hi in last]
        shell(rows, TRIM if sole else LEATHER, ankle, 14, shape=lambda xx,z,d,a:(xx,-d,z), shade=lambda i,a: .73 if sin(a)<-.2 else 1)
    for d in (-.046,-.015,.092,.134,.17):
        for s in (-1,1):
            cx = x+s*(.024 if d < .04 else .029)
            shell([(.002,cx,-d,.006,.008),(.006,cx,-d,.008,.01),(.03,cx,-d,.01,.012)], LEATHER,ankle,6)
    for i in range(4):
        d = .042+i*.016
        z = .114-i*.008
        shell([(z-.004,x,-d,.023,.004),(z+.002,x,-d,.027,.004),(z+.004,x,-d,.02,.003)],TRIM,ankle,8)


def hand(s, elbow):
    x = .224*s
    shell([(.814,x,-.011,.018,.033),(.834,x,-.008,.023,.043),(.86,x,-.005,.023,.043),(.898,x,0,.02,.03),(.921,x,0,.023,.03)],HAND,elbow,10)
    for j,d in enumerate([-.039,-.018,.003,.023]):
        z = [.742,.736,.744,.759][j]
        shell([(z,x-.023*s,d,.005,.006),(z+.006,x-.021*s,d,.008,.008),(.784,x-.009*s,d,.009,.009),(.812,x,d,.009,.009),(.831+j*.002,x,d,.009,.009)],HAND,elbow,8)
    shell([(.798,x-.029*s,-.059,.007,.007),(.808,x-.029*s,-.059,.011,.011),(.84,x-.017*s,-.049,.014,.014),(.875,x,-.029,.014,.015)],HAND,elbow,8)


for s, suffix in ((1,'_L'),(-1,'_R')):
    arm, elbow, thigh, shin, ankle = [name+suffix for name in ('Arm','Elbow','Thigh','Shin','Foot')]
    x = .224*s
    shell([(1.248,x,0,.067,.067),(1.257,x,0,.068,.069),(1.271,x,0,.067,.069),(1.323,x,0,.07,.076),(1.4,x,0,.077,.088),(1.451,.213*s,0,.069,.079),(1.481,.199*s,0,.053,.062),(1.496,.184*s,0,.027,.046)],
          KIT, lambda x,y,z: blend(arm,'Spine',(z-1.393)*6),14,(0 if s>0 else 128,320,128,96),shade=lambda i,a: .78 if i==1 else .97)
    shell([(.888,x,0,.018,.026),(.907,x,0,.023,.031),(.954,x,0,.028,.033),(1.035,x,0,.039,.046),(1.086,x,0,.043,.048),(1.115,x,.003,.039,.043),(1.141,x,.003,.037,.042),(1.167,x,0,.04,.044),(1.214,x,-.005,.048,.057),(1.257,x,0,.051,.059),(1.306,x,0,.05,.055)],
          SKIN,lambda x,y,z: blend(elbow,arm,(z-1.09+.3*y)/.1),12,shade=lambda i,a: .78 if i>=9 else .98)
    hand(s,elbow)
    x = .096*s
    def hip_weight(x,y,z):
        return blend(thigh,'Pelvis',max(0,(z-.81+.18*y)/.15))
    shell([(.688,x,0,.098,.104),(.696,x,0,.1,.108),(.709,x,0,.098,.106),(.765,x,0,.099,.112),(.83,x,.004,.102,.121),(.894,x,.006,.101,.122),(.966,x,0,.086,.107)],
          KIT,hip_weight,16,(256,343,256,105),True,lambda x,y,z,a:(x+.003*cos(a*7)*cos(a),y+.004*sin(a*6+z*5),z+.006*cos(a*3)),lambda i,a: .89+.095*sin(7*a+.3*i))
    shell([(.361,x,.004,.052,.053),(.429,x,.001,.051,.053),(.46,x,0,.052,.055),(.485,x,-.005,.056,.061),(.506,x,-.007,.058,.065),(.53,x,-.004,.058,.063),(.565,x,0,.066,.073),(.639,x,0,.078,.087),(.702,x,0,.083,.09),(.775,x,0,.089,.095)],
          SKIN,lambda x,y,z: blend(shin,thigh,(z-.445+.23*y)/.1),14,shade=lambda i,a: .74 if i>=8 else .97)
    shell([(.059,x,0,.036,.045),(.107,x,0,.04,.047),(.139,x,0,.038,.042),(.166,x,.004,.036,.043),(.198,x,.008,.038,.045),(.255,x,.013,.047,.052),(.32,x,.017,.056,.065),(.357,x,.014,.058,.064),(.387,x,.008,.057,.061),(.405,x,.005,.057,.059),(.414,x,.005,.059,.061),(.441,x,.003,.057,.058)],KIT,
          lambda x,y,z:blend(ankle,shin,(z-.065)/.07),14,(0,416,256,96),shade=lambda i,a: .81 if i in (2,4,9) else 1)
    boot(x,ankle)

mesh = bpy.data.meshes.new('Athlete')
mesh.from_pydata(verts, [], faces)
mesh.update()
body = bpy.data.objects.new('Athlete', mesh)
scene.collection.objects.link(body)
uv = mesh.uv_layers.new(name='Panels')
for loop, point in zip(uv.data, texcoords, strict=True):
    loop.uv = point
color = mesh.color_attributes.new(name='Cloth', type='BYTE_COLOR', domain='POINT')
for item,value in zip(color.data,colors,strict=True):
    item.color = value
for name, rgb, rough in [('Kit',(.048,.146,.38),.82),('Skin',(.53,.26,.13),.57),('Boot',(.045,.06,.09),.37),('Detail',(.94,.92,.83),.45),('Hand',(.53,.26,.13),.59)]:
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*rgb,1)
    node = next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    node.inputs['Base Color'].default_value = (*rgb,1)
    node.inputs['Roughness'].default_value = rough
    mesh.materials.append(material)
for poly,mat in zip(mesh.polygons,surfaces,strict=True):
    poly.material_index = mat
    poly.use_smooth = len(poly.vertices)==4
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
assert all(edge.is_manifold for edge in bm.edges)
assert all(f.calc_area()>1e-9 for f in bm.faces)
bm.to_mesh(mesh)
bm.free()
armature = bpy.data.armatures.new('Football')
rig = bpy.data.objects.new('Football',armature)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')


def bone(name, parent, x, z, end_z, end_y=0):
    b = armature.edit_bones.new(name)
    b.head, b.tail = (x,0,z), (x,end_y,end_z)
    b.align_roll(Vector((0,-1,0)) if not end_y else Vector((0,0,1)))
    if parent:
        b.parent = armature.edit_bones[parent]
        b.use_connect = (b.parent.tail-b.head).length < .0001


bone('Root',None,0,0,.15)
bone('Pelvis','Root',0,.94,1.03)
bone('Spine','Pelvis',0,1.03,1.655)
bone('Head','Spine',0,1.655,1.78)
for s,suffix in ((1,'_L'),(-1,'_R')):
    bone('Arm'+suffix,'Spine',s*.224,1.433,1.14)
    bone('Elbow'+suffix,'Arm'+suffix,s*.224,1.14,.894)
    bone('Thigh'+suffix,'Pelvis',s*.096,.94,.495)
    bone('Shin'+suffix,'Thigh'+suffix,s*.096,.495,.087)
    bone('Foot'+suffix,'Shin'+suffix,s*.096,.087,.042,-.168)
bpy.ops.object.mode_set(mode='OBJECT')
body.parent = rig
body.modifiers.new('Skin','ARMATURE').object = rig
for b in armature.bones:
    body.vertex_groups.new(name=b.name)
for i,binding in enumerate(weights):
    assert 0 < len(binding) <= 4 and abs(sum(binding.values())-1)<1e-6
    for name,weight in binding.items():
        body.vertex_groups[name].add([i],weight,'REPLACE')

# In-place cycles. Game time is distance-driven, with ankle constraints solved on the pitch.
for sprint in (False,True):
    action = bpy.data.actions.new('Run' if sprint else 'Walk')
    action.use_fake_user = True
    rig.animation_data_create().action = action
    def key(name,x=0,y=0,z=0):
        pb = rig.pose.bones[name]
        rest = pb.bone.matrix_local.to_quaternion()
        pb.rotation_quaternion = rest.inverted() @ Euler((x,y,z),'XYZ').to_quaternion() @ rest
        pb.keyframe_insert(data_path='rotation_quaternion',frame=f)
    for f in range(1,26,2):
        phase = (f-1)/24*tau
        key('Spine',.19 if sprint else .045,.04*sin(phase*2),.14*cos(phase) if sprint else .065*cos(phase))
        for s,suffix in ((1,'_L'),(-1,'_R')):
            t = phase if s==1 else phase+pi
            swing = cos(t)
            knee = .17+(.34 if sprint else .13)*max(0,sin(2*t))+ (1.7 if sprint else .83)*max(0,-sin(t))**2
            hip = (.77 if sprint else .4)*swing + .41*knee
            key('Thigh'+suffix,-hip)
            key('Shin'+suffix,knee)
            key('Foot'+suffix,hip-knee+.61*max(0,-sin(t)))
            key('Arm'+suffix,(.61 if sprint else .31)*swing+.21, s*.145, -.08*s*swing)
            key('Elbow'+suffix,(-1.25 if sprint else -.4)+.17*swing)
    rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.rotation_quaternion.identity()
scene.frame_set(1)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(src/'athlete.blend'),compress=True)
path = src.parent/'athlete.glb'
assert bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_animation_mode='ACTIONS', export_force_sampling=True, export_yup=True, export_vertex_color='ACTIVE') == {'FINISHED'}
with path.open('rb') as stream:
    stream.seek(12)
    length,kind = struct.unpack('<II',stream.read(8))
    doc = json.loads(stream.read(length))
tris = sum(doc['accessors'][p['indices']]['count']//3 for p in doc['meshes'][0]['primitives'])
assert len(doc['skins'][0]['joints'])==14 and len(doc['animations'])==2 and tris<9500
print('BODY',tris,'triangles',tuple(round(x,3) for x in body.dimensions),[a['name'] for a in doc['animations']],path.stat().st_size)
