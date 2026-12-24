"""blender -b --factory-startup --python-exit-code 1 -P portrait.py [-- show]
Rebuild profile.obj from profile.sculta with Sculta eval --part portrait_cranium.
Sculpt in mm (x, forward, height); convert to Blender axes once per vertex.
"""
from pathlib import Path
from math import asin, cos, exp, pi, sin, sqrt, tau
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
sys.dont_write_bytecode = True
import paint

# Recover the successive cranium cross sections from the Sculta cage.
verts = np.array([line.split()[1:] for line in (ROOT/'profile.obj').read_text().splitlines()
                  if line.startswith('v ')], dtype=float)
levels = np.unique(verts[:,2])
rings = np.stack([verts[verts[:,2]==z] for z in levels])
width = rings[:,:,0].max(axis=1)
front = -rings[:,:,1].min(axis=1)
back = rings[:,:,1].max(axis=1)
profile = np.stack((width,front,back),axis=1)
slopes = np.gradient(profile,levels,axis=0)
assert len(levels) == 19 and levels[-1] == 120


def gauss(x, radius):
    return exp(-(x/radius)**2)


def sat(x):
    return max(0., min(x, 1.))


def skull(a,z):
    i = max(0,levels.searchsorted(z)-1)
    span = levels[i+1]-levels[i]
    mix = (z-levels[i])/span
    a0,a1 = profile[i],profile[i+1]
    w,f,b = a0 + (a1-a0)*mix**2*(3-2*mix) + span*mix*(1-mix)*((1-mix)*slopes[i]-mix*slopes[i+1])
    # Square off the maxilla relative to the round occiput of the original loft.
    t = cos(a)
    flatten = .46*sat((89-z)/35)*sat((z+106)/32)
    return w*sin(a), (f-b)/2 + (f+b)/2*t*(1+flatten*max(t,0)*(1-t)), z


def co(x,d,z):
    return Vector((x*.001,-d*.001,z*.001))


class Surface:
    def __init__(self):
        self.vertices, self.faces, self.uvs, self.keys = [], [], [], {}

    def point(self, p, **shapes):
        i = len(self.vertices)
        self.vertices.append(co(*p))
        for key, delta in shapes.items():
            self.keys.setdefault(key, {})[i] = co(*delta)
        return i

    def face(self, points, uvs):
        self.faces.append(points)
        self.uvs.extend(uvs)

    def strip(self, rows, repeat=True):
        for r in range(len(rows)-1):
            n = len(rows[r])
            for i in range(n if repeat else n-1):
                j = (i+1)%n
                a,b = i/n, (i+1)/n
                c,d = r/(len(rows)-1), (r+1)/(len(rows)-1)
                self.face((rows[r][i],rows[r][j],rows[r+1][j],rows[r+1][i]), ((a,c),(b,c),(b,d),(a,d)))

    def finish(self, name, mat):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        assert not mesh.validate(), name
        uv = mesh.uv_layers.new(name='UVMap')
        uv.data.foreach_set('uv',np.asarray(self.uvs,dtype=np.float32).ravel())
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
        ob = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(ob)
        mesh.materials.append(mat)
        if self.keys:
            ob.shape_key_add(name='Basis')
            for key, values in self.keys.items():
                block = ob.shape_key_add(name=key,from_mix=False)
                block.slider_min = -1
                block.value = 0
                for i, delta in values.items():
                    block.data[i].co = self.vertices[i] + delta
        return ob


# Sculpted horizontal loops follow the outer lip, oral lining and inner eyelid.
HS = [0,4,7,10,13,16,19,22,25,28,31,34,37,40,43,46,49,53,58,64,72,81,92,105,118,131,144]
XS = [-x for x in HS[:0:-1]] + HS
ZS = [-112,-109,-104,-99,-91,-84,-78,-74,-71,-68,-66,-65,-64,-62,-59,-56,-51,-46,-42,-40,-38,-36,-33,-29,-23,-16,-11,-7,-5,-4,-2,1,3,5,6,8,11,14,17,21,26,33,42,52,62,72,81,89,96,102,108,112,116,118,120]


def facial_point(h, row):
    t = abs(h)
    sign = -1 if h<0 else 1
    a = asin(t/71) if t<64 else asin(64/71)+(pi-asin(64/71))*(t-64)/80
    x,d,z = skull(sign*a,row)
    # Masseter, hollow under the cheekbone, zygoma, temple and brow bone.
    d += 5*gauss(t-42,21)*gauss(z+21,15) - 4.4*gauss(t-53,13)*gauss(z+50,20)
    d += 3.6*gauss(t-31,21)*gauss(z-17,7) - 4.7*gauss(t-31,20)*gauss(z-3,11)
    d -= 3*gauss(t-61,10)*gauss(z-16,20)
    d += 2.5*gauss(t,26)*gauss(z+59,14) + 2*gauss(t,24)*gauss(z+96,8)
    d -= 1.8*gauss(t,16)*gauss(z+81,3.8)
    d -= 1.7*gauss(t-20+(z+43)*.46,4)*gauss(z+52,9)
    # Continuous nasal bridge, lobule, alae, septum, alar furrow and philtrum.
    nose = (14*gauss(z+13,24)+14*gauss(z+32,10))*gauss(t,9) * sat((z+44)/8)
    nose += 10*gauss(t-12,5)*gauss(z+35,6) + 3*gauss(t,4)*gauss(z+39,4)
    nose -= 3.6*gauss(t-10,3)*gauss(z+38,1.8) + 1.6*gauss(t-18,2.6)*gauss(z+36,6)
    d += nose + .9*gauss(t-4,2.5)*gauss(z+49,5)
    shapes = {'Jaw': (x*.17*gauss(row+78,28),0,0),
              'Chin': (0,4*gauss(t,28)*gauss(row+97,17),-10*sat((-row-76)/35)),
              'Nose': (x*.21*gauss(t,17)*gauss(row+30,23),nose*.4,0)}
    # Commissures taper to a tight seam. Separate oral rows expose enamel on a shout.
    mouth = sqrt(sat(1-(t/28)**2))
    cupid = 1.6*gauss(t-7,5)-.5*gauss(t,3)
    if -78<=row<=-51:
        lip = {-74:1.5,-71:4.8,-68:5.5,-66:2,-65:1.65,-64:2.3,-62:5.6,-59:4.1,-56:1}
        d += lip.get(row,0)*mouth
        z += (cupid*gauss(row+59,3) - .65*gauss(t-15,6)*gauss(row+65,4))*mouth
        z -= (row+65)*(.76*mouth*gauss(row+65,2) + .81*(1-mouth)*gauss(row+65,7))*sat((39-t)/10)
    gap = .5*(1+max(-1,min(1,(-65-row))))
    opening = -gap*sat((-row-59)/5)*sat((row+109)/36)*mouth*16
    opening += 3*sat((row+65)/2)*gauss(row+64,7)*mouth
    drop = sat((-row-68)/26)*sat((118-t)/64)
    shapes['Open'] = (0,-3.8*drop,opening-9*drop)
    shapes['Smile'] = (sign*3*gauss(t-25,13)*gauss(row+65,12),0,6.3*gauss(t-26,13)*gauss(row+65,13))
    shapes['Width'] = (x*.25*sat((49-t)/21)*gauss(row+65,14),0,0)
    # Almond canthi, rolled lid edges and upper fold.
    ex = t-31
    arch = sqrt(sat(1-(ex/15)**2))
    if -11<=row<=11:
        tilt = (ex*.072-.38)*sat((23-abs(ex))/6)*gauss(row,12)
        z += tilt - (row-.4)*(1-arch)*.86*sat((22-abs(ex))/7)*sat((10-abs(row))/4)
        d += gauss(ex,15)*gauss(row,7)*6.1
        d += arch*({-7:-.55,-5:.6,-4:.2,5:.1,6:1.55,8:-.9,11:.45}.get(row,0))
        shapes['Blink'] = (0,.65*gauss(ex,15)*gauss(row-5,4), (-1.9-z)*sat((11-abs(row))/5)*sat((20-abs(ex))/5)*.986)
    eyes = gauss(ex,18)*gauss(row,11)
    shapes['EyeSize'] = (sign*ex*.45*eyes,0,z*.48*eyes)
    brow = gauss(row-18,6)*sat((28-abs(ex))/9)
    shapes['Raise'] = (0,0,7*brow)
    shapes['Furrow'] = (0,0,-.2*brow*ex)
    shapes['BrowSize'] = (0,.75*brow, (row-17)*.55*brow)
    return (x,d,z),shapes


def face_uv(h,row,feature):
    if feature=='eye':
        return .875+(h-31*(1 if h>0 else -1))/190, .5+facial_point(h,row)[0][2]/100
    if feature=='mouth':
        return .875+h/320, .3+(row+65)*8/100
    if feature=='lip':
        return .875+h/320, .1+(row+65)/120
    return .375+h/400, (row+120)/248


def ears(m):
    for s in (-1,1):
        rings = []
        for radius, relief in [(.04,2),(.36,.4),(.59,5),(.73,3),(.87,6),(1,2),(.87,-5),(.39,-7)]:
            loop = []
            for i in range(16):
                a = i*tau/16
                z = 28*radius*sin(a)
                d = 13*radius*cos(a)*(1+.25*sin(a))-z*.16
                x = 72-.46*d+relief+.1*z
                p = (s*x, d+2,z-16)
                loop.append(m.point(p,Ears=(s*(x-67)*.38,d*.4,z*.35)))
            rings.append(loop)
        def uv(k,i):
            r = [.04,.36,.59,.73,.87,1,.87,.39][k]
            return .875+.095*r*cos(i*tau/16),.8+.16*r*sin(i*tau/16)
        for k in range(len(rings)-1):
            for i in range(16):
                ids = ((k,i),(k+1,i),(k+1,(i+1)%16),(k,(i+1)%16))
                m.face([rings[j][l] for j,l in ids],[uv(j,l) for j,l in ids])
        for k in (0,-1):
            for i in range(1,15):
                ids = [0,i,i+1]
                m.face([rings[k][j] for j in ids], [uv(k,j) for j in ids])


def head(mat):
    m = Surface()
    grid = {}
    for z in ZS:
        for h in XS[:-1]:
            p, keys = facial_point(h,z)
            grid[h,z] = m.point(p,**keys)
        grid[144,z] = grid[-144,z]
    for z,w in zip(ZS,ZS[1:]):
        for h,j in zip(XS,XS[1:]):
            coords = [(h,z),(j,z),(j,w),(h,w)]
            mid = abs(h+j)/2
            feature = 'skin'
            if 16<mid<46 and -4<=z<5:
                feature = 'eye'
            elif mid<28 and -66<=z<-64:
                feature = 'mouth'
            elif mid<28 and -74<=z<-56:
                feature = 'lip'
            m.face([grid[c] for c in coords],[face_uv(*c,feature) for c in coords])
    for z in (ZS[0],ZS[-1]):
        center = m.point((0,(front[0]-back[0])/2 if z<0 else -10,z),Chin=(0,0,-10 if z<0 else 0))
        for h,j in zip(XS,XS[1:]):
            m.face([grid[h,z],grid[j,z],center], [face_uv(h,z,''),face_uv(j,z,''),(.375+(h+j)/800, .01 if z<0 else .99)])
    ears(m)
    return m.finish('Face',mat)


if __name__ == '__main__':
    assert bpy.app.background and not bpy.data.filepath
    for ob in list(bpy.context.scene.objects):
        bpy.data.objects.remove(ob,do_unlink=True)
    skin = paint.skin()
    hair = paint.strands()
    face = head(skin)
    import cuts
    cuts.generate(hair)
    import studio
    studio.save(ROOT,face, 'show' in sys.argv)
