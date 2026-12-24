"""Run with Blender: -b -P convert_gameplay.py -- SOCCER.zip UAL.zip"""
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

import bpy
from mathutils import Matrix, Quaternion, Vector

ANIMATION = Path(__file__).resolve().parents[1]
CHAINS = {
    'body': ('Pelvis', 'pelvis', 'spine_01'),
    'middle': ('Spine', 'spine_01', 'neck_01'),
}
for side in ('left', 'right'):
    suffix = side[0]
    for key, target, a, b in (
        ('shoulder', 'Arm', 'upperarm', 'lowerarm'), ('elbow', 'Elbow', 'lowerarm', 'hand'),
        ('thigh', 'Thigh', 'thigh', 'calf'), ('knee', 'Shin', 'calf', 'foot'),
        ('ankle', 'Foot', 'foot', 'ball'),
    ):
        CHAINS[f'{side}_{key}'] = (f'{target}_{suffix.upper()}', f'{a}_{suffix}', f'{b}_{suffix}')
BY_BONE = {v[0]: (k, *v[1:]) for k, v in CHAINS.items()}
TO_GODOT = Quaternion((1, 0, 0), -1.5707963267948966)


def sample(source_path, clip=None, start=None, end=None, count=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 60
    bpy.ops.import_scene.gltf(filepath=str(ANIMATION.parent / 'body/athlete.glb'))
    target = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    if clip:
        bpy.ops.import_scene.gltf(filepath=str(source_path))
    else:
        bpy.ops.import_scene.fbx(filepath=str(source_path))
    source = next(o for o in bpy.data.objects if o.type == 'ARMATURE' and o != target)
    if clip:
        action = bpy.data.actions[clip]
        source.animation_data.action = action
        start, end = action.frame_range
    order = sorted(target.data.bones, key=lambda bone: len(bone.parent_recursive))
    world = target.matrix_world.to_quaternion()
    out = []
    count = count or (end - start + 1)
    for i in range(count):
        time = start + (end - start) * i / (count - 1)
        scene.frame_set(int(time), subframe=time % 1)
        points = source.pose.bones
        matrices = {}
        row = {}
        for bone in order:
            rest = bone.matrix_local
            base = matrices[bone.parent.name] @ bone.parent.matrix_local.inverted() @ rest if bone.parent else rest
            matrices[bone.name] = base
            if bone.name not in BY_BONE:
                continue
            key, a, b = BY_BONE[bone.name]
            if clip and key not in ('middle', 'left_shoulder', 'right_shoulder', 'left_elbow', 'right_elbow'):
                continue
            direction = source.matrix_world.to_3x3() @ (points[b].head - points[a].head)
            basis = (target.matrix_world @ base).to_quaternion()
            delta = (basis @ Vector((0, 1, 0))).rotation_difference(direction.normalized())
            local = basis.inverted() @ delta @ basis
            matrices[bone.name] = base @ local.to_matrix().to_4x4()
            bind = TO_GODOT @ world @ rest.to_quaternion()
            q = bind @ local @ bind.inverted()
            row[key] = [round(v, 6) for v in (q.x, q.y, q.z, q.w)]
        out.append(row)
    return out


def main(soccer_zip, ual_zip):
    data = {}
    with TemporaryDirectory() as directory:
        with ZipFile(soccer_zip) as archive:
            for key, name, first, last in (
                ('pass', '08_Side_Foot_Kick', 84, 122),
                ('shot', '09_Power_Kick', 151, 195),
                ('dribble', '03_Dribble_03', 85, 125),
            ):
                source = archive.extract(f'mocap/UE5/{name}_ue5.fbx', directory)
                data[key] = sample(source, start=first, end=last)
        with ZipFile(ual_zip) as archive:
            member = next(n for n in archive.namelist() if n.endswith('/UAL1_Standard.glb'))
            source = archive.extract(member, directory)
            for name in ('Idle', 'Walk', 'Jog_Fwd', 'Sprint'):
                data[name] = sample(source, clip=f'{name}_Loop', count=33)
    (ANIMATION / 'gameplay_motions.json').write_text(json.dumps(data, separators=(',', ':')) + '\n')


if __name__ == '__main__':
    main(*sys.argv[sys.argv.index('--') + 1:])
