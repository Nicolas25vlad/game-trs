"""Cut-specific silhouettes on the same fitted scalp, with closed tapered locks."""
from math import sin, cos, pi, tau
from mathutils import Vector
import numpy as np
from portrait import Surface, skull, facial_point, gauss, sat, XS


# crown lift, temple volume, nape extension, lateral sweep, number of ridges
CUTS = {
    'shaved':(1,1,0,0,0), 'fade':(13,1.6,0,2,18), 'short':(14,4,0,4,20),
    'medium':(21,9,15,-11,14), 'long':(16,13,97,-6,11), 'straight':(10,7,56,8,14),
    'curly':(27,13,6,4,16), 'kinky':(21,10,1,0,22), 'wavy':(23,10,23,11,12),
    'afro':(49,35,12,0,20), 'spiky':(24,5,0,0,20), 'mohawk':(5,1,0,0,0),
    'braids':(6,4,0,0,18), 'dreads':(14,8,10,0,17), 'bun':(10,4,0,1,12),
    'ponytail':(8,4,0,0,12), 'quiff':(23,4,0,14,12), 'fringe':(16,7,3,10,11),
    'parted':(17,5,0,-9,12), 'cap':(11,7,0,0,0),
}


def lock(m, path, radii, width=1):
    line = [Vector(p) for p in path]
    rows = []
    for j,p in enumerate(line):
        tangent = (line[min(j+1,len(line)-1)]-line[max(0,j-1)]).normalized()
        axis = tangent.cross(Vector((1,0,0))).normalized()
        second = axis.cross(tangent)
        row = []
        for i in range(7):
            a = i*tau/7
            v = p+radii[j]*(axis*cos(a)+second*sin(a)*width)
            row.append(m.point(v,Volume=(v.x*.04,v.y*.04,(v.z-30)*.09)))
        rows.append(row)
    m.strip(rows)
    for row in (rows[0],rows[-1]):
        for i in range(1,6):
            m.face((row[0],row[i],row[i+1]),[(.5+.2*cos(j*tau/7),.5+.2*sin(j*tau/7)) for j in (0,i,i+1)])


def cut(style, props, mat):
    m = Surface()
    crown,side,tail,sweep,ridges = props
    rows = []
    for layer in [-1,0,1,2,3,4,5,6,7,8,9,10,11,12]:
        row = []
        f = max(0,layer)/12
        k = sin(f*pi/2)
        for i in range(48):
            a = i*tau/48-pi
            u = abs(a)
            forehead = sat(1-u/.96)
            nape = sat((u-1.05)/.92)
            line = np.interp(u,[0,.28,.58,.83,1.04,1.21,1.31,1.61,1.82,2.23,pi],
                                [54,57,54,44,39,4,-8,16,10,-31,-42])
            if style=='cap':
                line = 15+23*cos(a)
            if style=='afro':
                line = 4+34*cos(a)
            if style in ('fringe','medium','long','straight','wavy'):
                line -= 24*gauss(a-.23,.51)+6*sin(9*a)*forehead
            if style in ('fade','shaved','mohawk'):
                line += 7*nape
            z = line+(119.7-line)*k
            x,d,z = skull(a,z)
            if u < 1.46:
                d += 3.1*gauss(u-.52,.27)*gauss(z-16,9)
            ripple = cos(ridges*a+4*f+3*sin(5*f+a)) if ridges else 0
            lift = crown
            if style in ('curly','kinky','afro'):
                ripple = sin(a*ridges+2*sin(f*16))*cos(f*23+sin(a*12))
                ripple *= 3
            if style=='quiff':
                lift += 23*gauss(a,.85)*gauss(f-.57,.27)
                d += 16*gauss(a,.8)*gauss(f-.38,.23)
            if style=='parted':
                lift += (11*gauss(a+.14,.57) - 12*gauss(a-.49,.08))*(1-k**4)
            volume = side*(1+.16*ripple)+lift*.23*sin(pi*f)
            if style=='fade':
                volume *= .4+sat((z-22)/45)
            r = (volume+1.7)*(1-k**5)
            if style=='afro':
                r *= .42+.67*sat(f*4)
            if layer<0:
                r = -6
                z += 4
            elif layer==0:
                r *= .54
                z += 1.3*sin(21*a)+.83*cos(16*a)
            lift *= k**1.4 * (1+.075*ripple*(1-k**5))
            x += r*sin(a)+sweep*k*k
            d += r*cos(a)
            z += lift-tail*nape*sat(1-f*3)
            row.append(m.point((x,d,z),Volume=(r*sin(a)*.53,r*cos(a)*.53,lift*.48)))
        rows.append(row)
    m.strip(rows)
    for top in (False,True):
        row = rows[-1 if top else 0]
        pole = (sweep,-10,120+crown) if top else (0,-10,53)
        j = m.point(pole,Volume=(0,0,crown*.48 if top else 0))
        for i in range(48):
            m.face((row[i],row[(i+1)%48],j),((i/48,.97),((i+1)/48,.97),((i+.5)/48,1)))
    if style in ('braids','dreads'):
        for i in range(11):
            a = (i-5)*.30
            length = (98 if style=='braids' else 128)+14*sin(i*13)
            path = [(58*sin(a),-70*cos(a),62)]
            for j in range(6):
                path.append(((77+j)*sin(a)+3*sin(i+j*3),-(98+j)*cos(a)+3*cos(j*3),40-j*length/5))
            lock(m,path,[7,10,9,8,7,6,2] if style=='braids' else [9,14,13,12,11,9,5])
    if style=='bun':
        lock(m,[(0,-64,74),(0,-87,88),(0,-105,95),(0,-122,96),(0,-131,99)],[13,29,34,26,9],1.12)
    if style=='ponytail':
        lock(m,[(0,-80,61),(0,-108,58),(0,-126,41),(3,-135,11),(10,-129,-28),(14,-140,-65)],[16,13,22,24,17,4],.87)
    if style=='cap':
        lock(m,[(0,54,42),(0,84,40),(0,122,34),(0,141,30)],[4,4,3,2],16)
    if style=='mohawk':
        for i in range(12):
            a = .53+i*.205
            lock(m,[(0,70*cos(a),100*sin(a)),(0,86*cos(a),122*sin(a)),(0,113*cos(a)-10,153*sin(a))],[14,14,2],1.08)
    if style=='spiky':
        for i in range(23):
            a = i*2.39996
            t = (i/24)**.5
            x,d,z = 56*t*sin(a),64*t*cos(a),123-43*t*t
            lock(m,[(x*.84,d*.86,z-15),(x,d,z+11),(x*1.26,d*1.33-9,z+34+6*sin(i))],[13,16,1])
    m.finish('Hair_'+style,mat)


def beard(style,mat):
    m = Surface()
    def patch(xs,outline,thickness):
        rows = []
        for i in range(9):
            row = []
            for h in xs:
                low,high = outline(abs(h))
                f = min(1,max(0,(i-1)/6))
                z = low+(high-low)*f
                # Remain attached even as the jawline and expression change.
                p,keys = facial_point(h,z)
                x,d,z = p
                a = h*.019
                r = -4 if i in (0,8) else thickness*(1+.083*sin(5*h))*(1-.45*f)
                under = sat((-z-74)/26)
                length = max(0,thickness-5)*under
                if i==0:
                    offset = (x*.84, d*.82, z+3+under*11)
                else:
                    offset = (x+r*sin(a), d+r*cos(a), z-length*1.8)
                row.append(m.point(offset,**{k:keys[k] for k in ('Jaw','Chin','Open','Smile','Width')}))
            rows.append(row)
        m.strip(rows,False)
        n = len(xs)
        for j in range(n-1):
            m.face([rows[-1][j],rows[-1][j+1],rows[0][j+1],rows[0][j]],[(j/n,1),((j+1)/n,1),((j+1)/n,0),(j/n,0)])
        for col in (0,-1):
            for i in range(1,8):
                m.face([rows[j][col] for j in (0,i,i+1)],[(.45,.1),(.55,i/9),(.55,(i+1)/9)])
    if style in ('stubble','short','full','long','goatee','mustacheGoatee'):
        goatee = style in ('goatee','mustacheGoatee')
        xs = [h for h in XS if abs(h)<=(19 if goatee else 72)]
        def outline(t):
            high = np.interp(t,[0,10,22,28,34,49,58,64,72],[-76,-81,-79,-73,-57,-47,-41,-18,-18])
            low = np.interp(t,[0,28,49,64,72],[-111,-108,-92,-78,-42])
            return low,high+23*sat((t-58)/7)
        patch(xs,outline,{'stubble':1.65,'short':3,'full':7,'long':16}.get(style,6))
    if style in ('full','long','thinMustache','thickMustache','mustacheGoatee'):
        def stache(t):
            z = -55-9*(t/28)**3+1.3*gauss(t-6,4)
            return z-1,z+(2.7 if style=='thinMustache' else 7)
        patch([h for h in XS if abs(h)<=28],stache,5)
    if style=='sideburns':
        for s in (-1,1):
            patch([s*h for h in [59,61,64,67,70,73]],lambda h:(-45+(h-60)*.3,10),4)
    m.finish('Beard_'+style,mat)


def generate(mat):
    for style,props in CUTS.items():
        cut(style,props,mat)
    for style in ('short','full','long','goatee','thinMustache','thickMustache','mustacheGoatee','sideburns','stubble'):
        beard(style,mat)
    band = Surface()
    rows = []
    for r,height in ((-1,0),(9,0),(10,2),(10,12),(9,14),(-1,14)):
        row = []
        for i in range(48):
            a = i*tau/48
            x,d,z = skull(a,22+11*cos(a)+height)
            row.append(band.point((x+r*sin(a),d+r*cos(a),z)))
        rows.append(row)
    band.strip(rows+[rows[0]])
    band.finish('Headband',mat)
