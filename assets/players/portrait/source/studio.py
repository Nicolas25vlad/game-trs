"""Select one default cut in the editable source; export all variants."""
import bpy
import json
import struct
from mathutils import Vector


def save(root, face, show):
    sc = bpy.context.scene
    bpy.context.preferences.filepaths.save_version = 0
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 6
    sc.cycles.max_bounces = 2
    sc.cycles.use_denoising = True
    sc.world.color = (.12,.13,.16)
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND')
    bg.inputs[0].default_value = (.084,.112,.15,1)
    sc.view_settings.view_transform = 'Khronos PBR Neutral'
    sc.render.resolution_x = sc.render.resolution_y = 440
    sc.render.resolution_percentage = 100
    camera = bpy.data.cameras.new('Lookbook')
    camera.type = 'ORTHO'
    camera.ortho_scale = .318
    camera.clip_start = .01
    sc.camera = bpy.data.objects.new('Camera',camera)
    sc.collection.objects.link(sc.camera)
    for name,loc,power,size,color in [('Key',(-.38,-.46,.46),9,.47,(1,.88,.8)),('Fill',(.41,-.42,.14),4,.52,(.67,.82,1)),('Edge',(.12,.26,.35),10,.25,(.94,.96,1))]:
        light = bpy.data.lights.new(name,'AREA')
        light.energy,light.size,light.color = power,size,color
        ob = bpy.data.objects.new(name,light)
        ob.location = loc
        ob.rotation_euler = (-ob.location).to_track_quat('-Z','Y').to_euler()
        sc.collection.objects.link(ob)
    meshes = [o for o in sc.objects if o.type=='MESH']
    def select(cut,trim,angle):
        for ob in meshes:
            hidden = ob.name not in ('Face','Hair_'+cut,'Beard_'+trim)
            ob.hide_set(hidden)
            ob.hide_render = hidden
            ob.rotation_euler.z = angle
        sc.camera.location = (0,-.56,.024)
        sc.camera.rotation_euler = (Vector((0,0,.012))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
        bpy.context.view_layer.update()
    select('short','',0)
    print('HEAD', list(face.dimensions), 'tris',sum(len(p.vertices)-2 for p in face.data.polygons),flush=True)
    assert bpy.ops.wm.save_as_mainfile(filepath=str(root/'portrait.blend'),compress=True)=={'FINISHED'}
    if show:
        shots = [('short','',0,{}),('parted','',.63,{'Smile':.65,'Open':.23}),('fade','stubble',1.49,{}),('afro','goatee',-.46,{'Furrow':-.7,'Jaw':.5}),('spiky','full',.09,{'Smile':.6,'Open':.91}),('dreads','',2.57,{}),('quiff','',.35,{'Blink':1}),('long','long',-.4,{})]
        for i,(cut,trim,angle,expression) in enumerate(shots):
            select(cut,trim,angle)
            for ob in meshes:
                if ob.data.shape_keys:
                    for key in ob.data.shape_keys.key_blocks:
                        key.value = expression.get(key.name,0)
            sc.render.filepath = str(root/f'shot{i}.png')
            assert bpy.ops.render.render(write_still=True)=={'FINISHED'}
        return
    for ob in meshes:
        ob.hide_set(False)
        ob.hide_render = False
    glb = root.parent/'portrait.glb'
    assert bpy.ops.export_scene.gltf(filepath=str(glb), export_format='GLB',export_yup=True,export_animations=False,export_morph=True,export_morph_normal=True,export_cameras=False,export_lights=False)=={'FINISHED'}
    with glb.open('rb') as f:
        f.seek(12)
        length = struct.unpack('<I',f.read(4))[0]
        f.seek(20)
        scene = json.loads(f.read(length))
    assert len(scene['meshes']) == len(meshes) and len(scene['images']) == 2
    print('EXPORTED',glb.stat().st_size,len(meshes),'meshes',len(scene['materials']),'materials')
