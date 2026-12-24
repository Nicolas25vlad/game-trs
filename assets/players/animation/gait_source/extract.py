"""Build gait.gd from CMU Acclaim takes. Requires NumPy. See Gait-CMU.txt."""
import hashlib
from pathlib import Path
from urllib.request import urlopen

import numpy as np

# Take, zero-based midstance frames, leading foot, ASF and AMC digests.
TAKES = {
    'WALK': ('07_01', (92, 155, 220), 'l',
             'c29414591d76a34885bff0b04a2666bf9659f869751a2549591c55277cf95b04',
             '3ca8e8b834481c97c32e9dd555f8c9023e33b6c52d93c9d556c83570204bf3f2'),
    'RUN': ('09_01', (4, 47, 91), 'l',
            'be10dbce393fd60a2d322410032d618757afcc5bb2f7a508d887c5b0213f1897',
            '02c94e8c2d4d2ff05f9a784f06403700c2c9d7caedd9bd92b50284d1a05f2bee'),
    'SPRINT': ('127_08', (50, 88, 129), 'r',
               '5c28c8c780fd5ae9ece226fbfce83dbce140a11394f183cca3376d238a33f395',
               '7d3e11835496c6f47c169f2289f1d4c1cf76b6b8028be6f887c2ce0d01bc80c6'),
}


def fetch(path, digest):
    # CMU's server can omit the intermediate TLS certificate. Authenticate by digest.
    with urlopen('http://mocap.cs.cmu.edu/subjects/' + path, timeout=20) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f'Unexpected CMU data: {path}')
    return data.decode('ascii')


def rotation(xyz):
    # Acclaim XYZ: first rotate about X, then Y, then Z.
    angles = np.deg2rad(xyz).T
    a, b, c = np.cos(angles)
    u, v, w = np.sin(angles)
    matrix = np.array([[b*c, u*v*c-a*w, a*v*c+u*w],
                       [b*w, u*v*w+a*c, a*v*w-u*c], [-v, u*b, a*b]])
    return np.moveaxis(matrix, -1, 0) if matrix.ndim == 3 else matrix


def capture(asf, amc):
    channels = {}
    for line in amc.splitlines():
        key, *values = line.split()
        if key.isalpha():
            channels.setdefault(key, []).append(list(map(float, values)))
    root = np.array(channels['root'])
    scale = 0.0254 / 0.45  # CMU units to metres
    dx, _, dz = root[-1, :3] - root[0, :3]
    align = rotation([0, -np.degrees(np.arctan2(dx, dz)), 0])
    joints = {'root': scale * root[:, :3] @ align.T}
    basis = {'root': align @ rotation(root[:, 3:])}
    bones, hierarchy = asf.split(':hierarchy')
    parents = {child: parent for line in hierarchy.splitlines() if line.strip()
               for parent, *children in [line.split()] for child in children}
    for block in bones.split('begin')[1:]:
        fields = {line.split()[0]: line.split()[1:] for line in block.splitlines() if line.strip()}
        name = fields['name'][0]
        parent = parents[name]
        axis = rotation(np.array(fields['axis'][:3], float))
        angles = np.zeros((len(root), 3))
        for dof, values in zip(fields.get('dof', []), np.array(channels.get(name, [])).T):
            angles[:, 'xyz'.index(dof[1])] = values
        basis[name] = basis[parent] @ axis @ rotation(angles) @ axis.T
        offset = np.array(fields['direction'], float) * float(fields['length'][0]) * scale
        joints[name] = joints[parent] + basis[name] @ offset
    return joints, basis['root']


def profile(take, markers, lead, asf_sha, amc_sha):
    subject = take.split('_')[0]
    j, root = capture(fetch(f'{subject}/{subject}.asf', asf_sha), fetch(f'{subject}/{take}.amc', amc_sha))
    hip = (j['lhipjoint'] + j['rhipjoint']) / 2
    chest = (j['lclavicle'] + j['rclavicle']) / 2
    spine = chest - hip
    shoulder = j['lclavicle'] - j['rclavicle']
    angle = np.arctan2
    pelvis = np.column_stack((-np.arcsin(root[:, 1, 2]), angle(root[:, 0, 2], root[:, 2, 2]),
                              angle(root[:, 1, 0], root[:, 1, 1])))
    torso = np.column_stack((angle(spine[:, 2], spine[:, 1]), -angle(shoulder[:, 2], shoulder[:, 0]),
                             -angle(spine[:, 0], spine[:, 1])))
    # Normalize each half-stride to 16 frames. Remove endpoint drift before
    # averaging opposite limbs to avoid a hitch when wrapping or mirroring.
    phase = np.linspace(0, 1, 33)
    frames = np.interp(phase, [0, 0.5, 1], markers)

    def cycle(values):
        row = np.column_stack([np.interp(frames, np.arange(len(v)), v) for v in values.T])
        return row[:-1] - (phase[:-1, None] - 0.5) * (row[-1] - row[0])

    def bilateral(values, signs):
        row = cycle(values)
        if lead == 'r':
            row *= signs
        return (row + np.roll(row, 16, axis=0) * signs) / 2

    body = bilateral(hip, [-1, 1, 1])
    body[:, 1] -= body[:, 1].mean()
    arms, ankles = [], []
    for side, sign in [('l', 1), ('r', -1)]:
        # Arm pitch and spread in the torso frame; forearm flex from the two links.
        arm = j[side+'humerus'] - j[side+'clavicle']
        fore = j[side+'radius'] - j[side+'humerus']
        arm /= np.linalg.norm(arm, axis=1, keepdims=True)
        fore /= np.linalg.norm(fore, axis=1, keepdims=True)
        flex = np.arccos(np.clip(np.sum(arm * fore, axis=1), -1, 1))
        swing = angle(arm[:, 2], -arm[:, 1]) + torso[:, 0]
        spread = sign * (np.arcsin(arm[:, 0]) - torso[:, 2])
        arm_cycle = cycle(np.column_stack((swing, spread, flex)))
        # The tibia endpoint is the ankle. Preserve its path for two-link IK.
        foot = j[side+'tibia']
        toes = j[side+'foot'] - foot
        tilt = -angle(toes[:, 1], toes[:, 2])
        leg = cycle(np.column_stack((sign * (foot - hip)[:, 0], foot[:, 1], (foot - hip)[:, 2], tilt)))
        if side != lead:
            arm_cycle = np.roll(arm_cycle, 16, axis=0)
            leg = np.roll(leg, 16, axis=0)
        leg[:, 1] -= leg[0, 1]
        leg[:, 3] -= leg[0, 3]
        arms.append(arm_cycle)
        ankles.append(leg)
    ankle = np.mean(ankles, axis=0)
    body[:, 2] = ankle[:, 3]
    return (bilateral(pelvis, [1, -1, -1]), bilateral(torso, [1, -1, -1]), body,
            np.mean(arms, axis=0), ankle[:, :3])


def main():
    rows = ['# Generated by gait_source/extract.py; see THIRD_PARTY_LICENSES/Gait-CMU.txt.',
            'extends RefCounted', '', '# Pelvis and chest (pitch/yaw/roll), sway/bob/toe pitch, arm swing/spread/flex, ankle XYZ.']
    for name, take in TAKES.items():
        rows.append(f'const {name} := [')
        for frame in zip(*profile(*take)):
            vectors = [f'Vector3({x:.5f}, {y:.5f}, {z:.5f})' for x, y, z in frame]
            rows.append('\t[' + ', '.join(vectors) + '],')
        rows.append(']\n')
    Path(__file__).resolve().parents[1].joinpath('gait.gd').write_text('\n'.join(rows))


if __name__ == '__main__':
    main()
