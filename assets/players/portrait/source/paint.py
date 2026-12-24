"""Generate the two shared sRGB maps in memory, including the facial feature insets."""
import bpy
import numpy as np


def material(name, rgb, roughness):
    height, width, _ = rgb.shape
    image = bpy.data.images.new(name, width, height, alpha=False)
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    mat = bpy.data.materials.new(name)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Roughness'].default_value = roughness
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = image
    node.location = (-430, 260)
    mat.node_tree.links.new(node.outputs[0], bsdf.inputs['Base Color'])
    return mat


def g(x, width):
    return np.exp(-np.square(x / width))


def skin():
    rng = np.random.default_rng(47)
    v, u = np.mgrid[0:1024, 0:1024].astype(np.float32) / 1024
    x, z = np.abs((u - .375) * 400), v * 248 - 120
    noise = rng.normal(size=u.shape).astype(np.float32)
    melanin = 1 + .017 * noise + .012 * np.sin(1.7*x + np.sin(z)) * np.sin(z*2.5)
    # Warm temples, cheek flush, nasolabial creases, follicle grain.
    shade = .14*g(x-63, 19)*g(z+48, 40) + .08*g(x-55, 22)*g(z-15, 42)
    shade += .11*g(x-42, 12)*g(z+53, 22) + .11*g(x, 36)*g(z+80, 6)
    shade += .145*g(x-19+(.49*(z+43)), 2.8)*g(z+51, 10)
    flush = .12*g(x-42, 20)*g(z+22, 18) + .115*g(x, 20)*g(z+34, 12)
    grit = np.clip((-z-45)/24, 0, 1) * np.clip((97-x)/31, 0, 1)
    shade += grit*(.085 + .18*np.maximum(0, noise-1.1))
    # Brow hair and shadow run over the animated supraorbital ridge.
    arch = 16.2 + .155*(x-32) - .023*np.maximum(x-35, 0)**2
    brow_height = 2.8 - .046*(x-22) + .46*noise
    bounds = np.clip((x-8)/10, 0, 1)*np.clip((58-x)/11, 0, 1)
    brow = bounds * np.clip(brow_height+1.15-abs(z-arch), 0, 1)
    brow *= .77 + .12*np.sin(x*4 - (z-arch)*(.7+(x-8)*.11)) + .068*noise
    shade += .22*g(x-32, 20)*g(z-9, 11) + .12*g(x-33, 17)*g(z+8, 6)
    shade += .38*g(x-32, 16)*g(z-8, 1.4) + .68*g(x-32, 18)*g(z-5.6, 1.1)
    shade += .22*g(x-32, 17)*g(z+4, 1.15) + .1*g(x-30, 12)*g(z+11, 1.6)
    shade += .09*g(x-7, 3)*g(z-19, 9)
    # Bridge, alar rim, nostrils, philtrum and cupid's bow.
    shade += .105*g(x-10, 4)*g(z+14, 22) + .24*g(x-17, 2.2)*g(z+36, 6)
    shade += .16*g(x, 18)*g(z+41, 2.8) + .17*g(x, 3)*g(z+49, 5)
    shade += .085*g(x-29, 4)*g(z+65, 5)
    nostril = np.clip(1.55*g(x-9, 4.2)*g(z+38-.27*(x-9), 1.65), 0, .92)
    color = (melanin * (1-shade) * (1-brow) * (1-nostril))[..., None] * [.87, .616, .45]
    color -= flush[..., None] * [.035, .42, .35]
    color += brow[..., None] * [.087,.063,.045]
    # Atlas x=.875, y=.1/.3/.5/.8: lips, oral cavity, eyes, ears.
    dx = (u-.875)*320
    dz = (v-.1)*120
    lip = (.86 + .12*np.tanh(dz) + .05*g(dz+3.4, 1.8) + .035*np.sin(dx*5+.035*dz**2)+.019*noise)
    edge = np.clip((1-(dx/27)**2-(dz/8)**2)*2.1, 0, 1)[..., None]
    rgb = edge * lip[..., None] * [.79,.45,.39] + (1-edge) * [.75,.54,.399]
    color = np.where(((u>.75)&(v<.2))[...,None], rgb, color)
    dz = (v-.3)*100
    oral = [.17,.043,.047] + g(dz+5, 2)[..., None]*g(dx,18)[...,None]*[.25,.085,.088]
    incisor = np.clip((dz-2.6+.3*np.cos(dx*.8))*1.25, 0, 1)*np.clip((22-abs(dx))/6, 0, 1)
    enamel = .92-.12*g(np.sin(dx*.4),.14)-.24*g(dz-9, 2)
    oral += (incisor*enamel)[...,None] * [.78,.8,.74]
    color = np.where(((u>.75)&(v>=.2)&(v<.4))[...,None], oral, color)
    dx = (u-.875)*190
    dz = (v-.5)*100
    radius = np.hypot(dx, dz-1)
    fibre = np.arctan2(dz-1,dx)
    eye = (1-.47*g(dz-5, 2.5)-.17*g(dz+5, 2.4)-.3*g(abs(dx)-14, 4))[..., None] * [.88,.83,.78]
    iris = .93 + .12*np.sin(52*fibre+radius) + .1*np.sin(33*fibre) + .065*noise
    iris *= (1-.7*g(radius-5.7, .8)) * (1-.56*g(dz-5, 3))
    eye = np.where((radius<6.6)[...,None], iris[...,None]*[.35,.245,.15], eye)
    eye = np.where((radius<2.7)[...,None], [.062,.046,.046], eye)
    eye += (g(dx+2, .95)*g(dz-3, .8)+.37*g(dx-2.5, .6)*g(dz+1.8,.6))[...,None]
    color = np.where(((u>.75)&(v>=.4)&(v<.62))[...,None], eye, color)
    ear = np.hypot((u-.875)/.095,(v-.80)/.16)
    color = np.where(((u>.75)&(v>=.62))[...,None], (1-.38*g(ear-.39,.23)-.16*g(ear-.77,.07))[...,None]*[.85,.55,.42],color)
    return material('Complexion', color, .58)


def strands():
    v,u = np.mgrid[0:512,0:512].astype(np.float32) / 512
    rng = np.random.default_rng(64)
    locks = 2*np.pi*(u + .009*np.sin(v*8 + 4*np.sin(2*np.pi*u)))
    shade = .72 + .085*np.sin(locks*29+v) + .065*np.sin(locks*13+2*v)
    shade += .11*np.sin(locks*151+.7*np.sin(v*23)) + .07*np.sin(locks*203-v*17)
    shade += .042*rng.normal(size=u.shape) - .24*g(v,.12)
    return material('Strands', shade[...,None]*[.32,.23,.175], .71)
