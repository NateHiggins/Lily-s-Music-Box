"""Quarter ink cast. Blender --background --python quarter.py -- output_dir"""

import bpy
import sys
import math
import bmesh
from math import sin, cos, pi

from pathlib import Path

out = Path(sys.argv[-1])
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
types = [
    "mouse",
    "poodle",
    "dog",
    "rabbit",
    "cat",
    "frog",
    "dinosaur",
    "strip_cat",
    "brick_mouse",
    "clown",
    "clown_dog",
    "bear",
    "tiger",
    "sailor",
    "dresser",
    "silver_shoes",
    "straw",
    "tin",
    "mime",
    "sleuth",
    "doctor",
    "bird",
    "goat",
    "bath",
    "tram",
    "captain",
    "constable",
    "dancer",
    "bones",
    "clock",
    "plate",
    "piano",
]
K, W, G, S = 0.009, 0.93, 0.32, 0.62


def egg(x, y, z, a, b, c, tone=K, r=0, taper=0, n=16):
    start = len(v)
    for j in range(11):
        u = pi * j / 10
        for segment in range(n if j not in (0, 10) else 1):
            q = pi * 2 * segment / n
            dx = a * sin(u) * cos(q) * (1 - taper * cos(u))
            dy = b * cos(u)
            v.append(
                (
                    x + dx * cos(r) - dy * sin(r),
                    -z - c * sin(u) * sin(q),
                    y + dy * cos(r) + dx * sin(r),
                )
            )
            colors.append((tone, group, 0, 1))
    for j in range(10):
        for segment in range(n):

            def ix(j, segment):
                return start + (
                    0
                    if not j
                    else 1 + 9 * n if j == 10 else 1 + (j - 1) * n + segment % n
                )

            f.append(
                tuple(
                    dict.fromkeys(
                        [
                            ix(j, segment),
                            ix(j, segment + 1),
                            ix(j + 1, segment + 1),
                            ix(j + 1, segment),
                        ]
                    )
                )
            )


# Ink B is local motion data. Its meaning depends on the part in G.
def weight(start, value):
    for index in range(start, len(v)):
        colors[index] = (*colors[index][:2], value, 1)


def smile(y, z, width, gap, rise, slant=0):
    # Cut an asymmetric crescent and inset a small tongue. Both deform
    # around the same hinge on the upper lip.
    start = len(v)
    egg(0, y, z, width, gap, 0.034, K, n=24)
    if gap > 0.045:
        egg(0.012, y - gap * 0.54, z + 0.027, width * 0.43, gap * 0.32, 0.013, W)
    for j in range(start, len(v)):
        x, d, h = v[j]
        u = x / width
        v[j] = (x, d + 0.042 * u * u, h + u * u * rise + slant * u)
    weight(start, 0.52 + y * 0.18)


def sweep(points, tone=W):
    # Connected cross sections keep the neck and tail clear of scalloped seams.
    start = len(v)
    for j, (x, y, r) in enumerate(points):
        a, b, _ = points[max(0, j - 1)]
        c, d, _ = points[min(len(points) - 1, j + 1)]
        angle = math.atan2(d - b, c - a) + pi / 2
        for segment in range(16):
            t = pi * segment / 8
            v.append(
                (x + r * cos(t) * cos(angle), r * sin(t), y + r * cos(t) * sin(angle))
            )
            colors.append((tone, group, 0, 1))
            if j:
                m = start + j * 16 + segment
                n = start + j * 16 + (segment + 1) % 16
                f.append((m, n, n - 16, m - 16))
    f.extend([tuple(range(start, start + 16)), tuple(range(len(v) - 16, len(v)))])


def rod(x, y, X, Y, w, t=K, z=0):
    egg(
        (x + X) / 2,
        (y + Y) / 2,
        z,
        w,
        math.hypot(X - x, Y - y) / 2 + w * 0.54,
        w,
        t,
        math.atan2(x - X, Y - y),
        0,
        8,
    )


def hose(A, B, C, w, t, z=0):
    start = len(v)
    for j in range(13):
        u = j / 12
        x, y = [
            (1 - u) ** 2 * a + 2 * u * (1 - u) * b + u * u * c
            for a, b, c in zip(A, B, C)
        ]
        dx, dy = [(1 - u) * (b - a) + u * (c - b) for a, b, c in zip(A, B, C)]
        angle = math.atan2(dy, dx) + pi / 2
        for segment in range(8):
            q = segment * pi / 4
            v.append(
                (
                    x + w * cos(q) * cos(angle),
                    -z - w * sin(q),
                    y + w * cos(q) * sin(angle),
                )
            )
            colors.append((t, group, 0, 1))
            if j:
                f.append(
                    tuple(
                        start + h * 8 + g % 8
                        for h, g in [
                            (j - 1, segment),
                            (j, segment),
                            (j, segment + 1),
                            (j - 1, segment + 1),
                        ]
                    )
                )
    f.extend([tuple(range(start, start + 8)), tuple(range(start + 96, start + 104))])


def stroke(pts, w, t=K, z=0):
    for a, b in zip(pts, pts[1:]):
        rod(*a, *b, w, t, z)


def block(x, y, z, a, b, c, t):
    i = len(v)
    for h in [-b, b]:
        for dx, dz in [(-a, -c), (a, -c), (a, c), (-a, c)]:
            v.append((x + dx, -z - dz, y + h))
            colors.append((t, group, 0, 1))
    for face in [(0, 1, 2, 3), (7, 6, 5, 4)] + [
        (k, k + 4, (k + 1) % 4 + 4, (k + 1) % 4) for k in range(4)
    ]:
        f.append(tuple(i + j for j in face))


# Second company. All measurements are local, before venue scaling.
# head height, half-width, half-height, waist, stance, left and right wrists
COMPANY = {
    "bear": (1.18, 0.328, 0.307, 0.355, 0.19, (-0.363, 0.615), (0.57, 0.79)),
    "tiger": (1.435, 0.265, 0.274, 0.182, 0.226, (-0.235, 0.718), (0.45, 0.793)),
    "sailor": (1.35, 0.178, 0.225, 0.297, 0.267, (-0.384, 0.54), (0.575, 0.864)),
    "dresser": (1.662, 0.137, 0.202, 0.118, 0.202, (-0.16, 0.45), (0.412, 0.914)),
    "silver_shoes": (
        1.155,
        0.272,
        0.286,
        0.163,
        0.197,
        (-0.217, 0.626),
        (0.469, 0.792),
    ),
    "straw": (1.346, 0.226, 0.249, 0.223, 0.242, (-0.467, 1.015), (0.47, 0.783)),
    "tin": (1.424, 0.177, 0.184, 0.193, 0.182, (-0.325, 0.494), (0.493, 0.781)),
    "mime": (1.468, 0.203, 0.25, 0.161, 0.216, (-0.412, 0.962), (0.412, 0.962)),
    "sleuth": (1.679, 0.151, 0.212, 0.127, 0.163, (-0.155, 0.719), (0.398, 0.842)),
    "doctor": (1.29, 0.245, 0.225, 0.385, 0.173, (-0.404, 0.712), (0.593, 0.906)),
    "bird": (1.343, 0.253, 0.272, 0.285, 0.155, (-0.437, 0.61), (0.467, 0.986)),
    "goat": (1.318, 0.219, 0.28, 0.225, 0.205, (-0.382, 0.786), (0.447, 0.644)),
    "bath": (0.61, 0.559, 0.215, 0.47, 0.404, (-0.644, 0.744), (0.667, 0.591)),
    "tram": (0.801, 0.536, 0.409, 0.47, 0.327, (-0.648, 0.69), (0.653, 0.95)),
    "captain": (1.51, 0.233, 0.228, 0.431, 0.247, (-0.49, 0.645), (0.53, 0.868)),
    "constable": (1.348, 0.234, 0.235, 0.346, 0.223, (-0.337, 0.675), (0.553, 0.71)),
    "dancer": (1.435, 0.205, 0.211, 0.143, 0.184, (-0.408, 1.17), (0.31, 0.652)),
    "bones": (1.494, 0.23, 0.232, 0.165, 0.204, (-0.49, 0.811), (0.426, 1.213)),
    "clock": (0.903, 0.411, 0.405, 0.386, 0.211, (-0.573, 0.743), (0.49, 1.215)),
    "plate": (0.945, 0.449, 0.448, 0.405, 0.241, (-0.584, 1.144), (0.59, 0.804)),
    "piano": (0.866, 0.535, 0.491, 0.49, 0.418, (-0.622, 0.877), (0.659, 0.723)),
}


def can(y, r, h, tone):
    sweep(
        [
            (0, y - h, r * 0.96),
            (0, y - h + 0.018, r),
            (0, y + h - 0.018, r),
            (0, y + h, r * 0.96),
        ],
        tone,
    )
    for s in [-1, 1]:
        sweep([(0, y + s * h - 0.016, r + 0.012), (0, y + s * h + 0.016, r + 0.012)], G)


def company_body(k):
    global group
    y, a, b, waist, stance, left, right = COMPANY[k]
    heavy = k in ("captain", "doctor", "sailor", "constable")
    metal = k == "tin"
    for s, hand in ((-1, left), (1, right)):
        group = 0.25 if s < 0 else 0.5
        x = s * stance
        leg = len(v)
        if k == "bath":
            hose((s * 0.4, 0.56), (s * 0.603, 0.213), (x, 0.088), 0.066, G)
            for digit in range(3):
                egg(x + 0.063 * (digit - 1), 0.064, 0.082, 0.042, 0.064, 0.092, W)
        elif k == "plate":
            pass
        elif k == "tram":
            block(x, 0.287, 0, 0.104, 0.103, 0.18, K)
            for d in (-0.186, 0.186):
                egg(x, 0.144, d, 0.141, 0.141, 0.056, K)
                egg(x, 0.144, d * 1.27, 0.079, 0.079, 0.016, S)
        elif k == "piano":
            block(x, 0.277, -0.164, 0.057, 0.191, 0.075, K)
            block(x, 0.29, 0.231, 0.052, 0.204, 0.063, G)
            egg(x, 0.069, -0.163, 0.072, 0.069, 0.075, G)
            egg(x, 0.066, 0.23, 0.075, 0.067, 0.085, G)
        else:
            high = 0.716 if k in ("dancer", "bones", "tin", "sleuth") else 0.538
            thin = k in ("bones", "bird", "straw", "dresser", "tiger")
            tone = (
                W
                if k in ("bones", "dancer", "silver_shoes")
                else S if k in ("tiger", "tin", "straw", "bear") else K
            )
            knee = x + (0.111 if k in ("dancer", "straw", "tiger") else -0.04 * s)
            foot = 0.075 + (0.145 if s < 0 and k in ("dancer", "bird", "tiger") else 0)
            hose(
                (s * stance * 0.65, high),
                (knee, 0.33),
                (x, foot),
                0.042 if thin else 0.105 if heavy or k == "bear" else 0.064,
                tone,
            )
            if k == "tiger":
                for j in range(2):
                    egg(0.91 * x + 0.058, 0.255 + 0.082 * j, 0, 0.052, 0.022, 0.056, K)
            if k == "straw":
                for j in range(4):
                    rod(
                        x,
                        0.134,
                        x + (j - 1.5) * 0.041,
                        0.237 - 0.021 * (j % 2),
                        0.012,
                        S,
                        0.061,
                    )
            if metal or k == "bones":
                egg(
                    knee * 0.5 + 0.425 * x,
                    0.343,
                    0,
                    0.083,
                    0.077,
                    0.083,
                    G if metal else W,
                )
            if k == "silver_shoes":
                egg(
                    x - 0.045 * s,
                    0.073,
                    0.084,
                    0.171,
                    0.074,
                    0.237,
                    W,
                    -s * 0.096,
                    0.44,
                )
                rod(x - 0.141 * s, 0.048, x + 0.094 * s, 0.05, 0.017, K, 0.27)
                egg(x + 0.038 * s, 0.092, 0.292, 0.058, 0.018, 0.017, K, s * 0.47)
            elif k == "goat":
                block(x, 0.072, 0.014, 0.103, 0.066, 0.119, G)
            elif k == "mime":
                block(x, 0.069, 0.079, 0.142, 0.068, 0.198, K)
            else:
                egg(
                    x + s * 0.055,
                    foot,
                    0.074,
                    0.225 if k == "dresser" else 0.156,
                    0.074,
                    0.208,
                    (
                        W
                        if k in ("silver_shoes", "bones")
                        else S if k in ("bear", "tin") else K
                    ),
                    s * 0.065,
                )
            if k == "silver_shoes":
                egg(x + s * 0.068, 0.113, 0.215, 0.073, 0.036, 0.078, G)
                rod(x, 0.084, x + 0.052, 0.143, 0.013, W, 0.29)
            if k == "bird":
                for j in range(3):
                    rod(
                        x,
                        foot,
                        x + s * (0.106 + j * 0.046),
                        foot - 0.045,
                        0.021,
                        G,
                        0.164,
                    )
        weight(leg, 0.06)
        arm = len(v)
        X, h = hand
        shoulder = (
            min(1.113, y - 0.267)
            if k not in ("clock", "plate", "piano", "bath", "tram")
            else y
        )
        thick = (
            0.085
            if heavy or k == "bear"
            else 0.038 if k in ("dresser", "bones", "dancer") else 0.055
        )
        tone = (
            W
            if k in ("dancer", "bones", "silver_shoes", "sailor")
            else S if k in ("tin", "bear", "tiger", "straw") else K
        )
        elbow = (
            s * (waist + 0.24 if abs(X) < waist + 0.14 else waist + 0.156),
            min(shoulder, h) - 0.184,
        )
        hose((s * waist * 0.83, shoulder), elbow, hand, thick, tone)
        if metal:
            ex = (s * waist * 0.83 + 2 * elbow[0] + X) * 0.25
            ey = (shoulder + 2 * elbow[1] + h) * 0.25
            egg(ex, ey, 0, 0.081, 0.081, 0.081, G)
            egg(ex, ey, 0.069, 0.033, 0.033, 0.024, K)
        if k == "mime":
            egg(X, h, 0.05, 0.122, 0.112, 0.083, W)
        if k == "captain":
            egg(X - 0.06 * s, h + 0.062, 0, 0.112, 0.132, 0.108, W)
        if k == "bird":
            for j in range(3):
                egg(
                    X + s * 0.038 * j,
                    h + 0.06,
                    0,
                    0.051,
                    0.132,
                    0.059,
                    G,
                    -s * 0.41 * j,
                )
        if k == "tiger":
            for j in range(2):
                egg(
                    X - 0.052 * s,
                    h - 0.027 + 0.049 * j,
                    0,
                    0.063,
                    0.022,
                    0.064,
                    K,
                    s * 0.49,
                )
        if k == "sailor":
            egg(X - 0.066 * s, h + 0.018, 0.021, 0.138, 0.119, 0.117, W)
        if k == "straw":
            for j in range(4):
                rod(
                    X - 0.04,
                    h,
                    X + 0.072 + j * 0.018,
                    h + 0.098 - 0.034 * j,
                    0.014,
                    S,
                    0.083,
                )
        open_hand = k in ("dancer", "bones", "mime", "bird", "straw")
        palm = W if k not in ("bear", "tiger", "tin", "goat") else tone
        egg(X, h, 0.052, 0.086, 0.081, 0.073, palm)
        for j in range(4):
            t = (j - 1.5) * 0.76
            size = 0.123 if open_hand else 0.076
            sign = 1 if h > 0.68 else -1
            egg(
                X + size * sin(t),
                h + sign * size * cos(t),
                0.101,
                0.033,
                0.068 if open_hand else 0.046,
                0.032,
                palm,
                -sign * t,
                n=10,
            )
        for idx in range(arm, len(v)):
            colors[idx] = (
                colors[idx][0],
                group,
                0.2 + 0.8 * min(1, (idx - arm) // 8 / 12),
                1,
            )
    group = 0
    if k == "bones":
        rod(0, 0.51, 0, 1.343, 0.033, W)
        for j in range(5):
            for s in [-1, 1]:
                hose(
                    (0, 0.782 + 0.087 * j),
                    (s * (0.369 - 0.016 * j), 0.79 + 0.087 * j),
                    (s * 0.089, 0.692 + 0.087 * j),
                    0.021,
                    W,
                    0.061,
                )
        egg(0, 0.62, 0, 0.181, 0.094, 0.091, W)
    elif k in ("clock", "plate"):
        egg(0, y, 0, a, b, 0.118 if k == "clock" else 0.048, K, n=32)
        egg(0, y, 0.064, a - 0.025, b - 0.025, 0.09, W, n=32)
        if k == "plate":
            egg(0, y, 0.109, 0.35, 0.35, 0.051, G, n=32)
            egg(0, y, 0.12, 0.338, 0.338, 0.048, W, n=32)
        else:
            for j in range(12):
                egg(
                    0.333 * sin(j * pi / 6),
                    y + 0.333 * cos(j * pi / 6),
                    0.152,
                    0.014,
                    0.04,
                    0.013,
                    K,
                    -j * pi / 6,
                    n=8,
                )
            group = 0.13
            rod(0, 0.534, 0, 0.285, 0.018, K, 0.092)
            egg(0, 0.268, 0.092, 0.087, 0.087, 0.038, G)
            for s in [-1, 1]:
                rod(0.099 * s, 1.196, 0.24 * s, 1.401, 0.028, K)
                egg(0.235 * s, 1.346, 0, 0.155, 0.086, 0.128, G, -0.524 * s)
            group = 0
    elif k == "bath":
        egg(0, y, 0, a, b, 0.305, W)
        egg(0, 0.79, 0, 0.601, 0.051, 0.342, G)
        egg(0, 0.812, 0, 0.514, 0.039, 0.268, K)
        for xx in (0.247, 0.413):
            rod(xx, 0.791, xx, 0.959, 0.024, G, 0.085)
            rod(xx - 0.064, 0.946, xx + 0.064, 0.946, 0.025, G, 0.085)
        for j in range(9):
            egg(0.344, 0.786 - 0.051 * j, 0.281, 0.019, 0.031, 0.015, K)
        egg(0.344, 0.335, 0.281, 0.055, 0.059, 0.027, G)
        group = 0.13
        hose((-0.396, 0.773), (-0.535, 1.616), (-0.129, 1.527), 0.038, G)
        egg(-0.114, 1.482, 0, 0.132, 0.078, 0.125, S)
        for j in range(3):
            egg(
                -0.179 + j * 0.068,
                1.345 - 0.048 * (j % 2),
                0,
                0.023,
                0.051,
                0.021,
                W,
                taper=0.61,
            )
        group = 0
    elif k in ("tram", "piano"):
        block(0, y, 0, a, b, 0.252, G)
        group = 0.59
        block(0, y + b, 0, a + 0.061, 0.046, 0.315, K)
        group = 0
        block(0, y - b, 0, a + 0.017, 0.042, 0.274, K)
        if k == "tram":
            for s in [-1, 1]:
                for d in [-0.12, 0.12]:
                    block(s * 0.539, 1.011, d, 0.013, 0.128, 0.091, W)
            for j in range(5):
                block((j - 2) * 0.198, 1.011, 0.255, 0.086, 0.129, 0.018, W)
            for s in [-1, 1]:
                egg(s * 0.418, 0.554, 0.279, 0.067, 0.067, 0.029, W)
            rod(0, 1.22, 0.395, 1.617, 0.019, K)
            rod(0.295, 1.618, 0.488, 1.618, 0.017, K)
            group = 0.13
            block(0, 0.302, 0.307, 0.435, 0.042, 0.126, S)
        else:
            block(0, 0.617, 0.289, 0.504, 0.16, 0.042, K)
            for s in (-1, 1):
                block(0.492 * s, 0.935, 0.263, 0.027, 0.396, 0.038, S)
            group = 0.13
            for j in range(13):
                x = (j - 6) * 0.072
                block(x, 0.609, 0.348, 0.032, 0.114, 0.027, W)
                if j % 7 in (0, 1, 3, 4, 5):
                    block(x + 0.033, 0.661, 0.385, 0.016, 0.071, 0.018, K)
        group = 0
    elif metal:
        can(0.905, 0.211, 0.353, S)
        for j in range(5):
            for s in [-1, 1]:
                egg(0.119 * s, 0.65 + j * 0.13, 0.18, 0.026, 0.026, 0.014, K, n=8)

    else:
        cloth = dict(bear=S, tiger=S, sailor=W, straw=S, sleuth=G, doctor=G).get(k, K)
        bottom = 0.614 if k in ("dancer", "silver_shoes") else 0.31
        egg(
            0,
            (y + bottom) * 0.5,
            0,
            waist,
            (y - bottom + 0.024) * 0.5,
            0.285 if heavy else 0.216,
            cloth,
            taper=(
                -0.41 if k in ("sailor", "captain") else 0.36 if k == "bear" else 0.24
            ),
        )
        if k == "bird":
            for j in range(3):
                egg(
                    -0.289,
                    0.687 + 0.079 * j,
                    -0.123,
                    0.069,
                    0.249,
                    0.085,
                    G,
                    0.94 - j * 0.294,
                )
        if k == "goat":
            egg(0.221, 0.591, -0.103, 0.057, 0.187, 0.065, G, -0.49)
        if k == "straw":
            for j in range(8):
                rod((j - 3.5) * 0.031, 1.071, (j - 3.5) * 0.059, 1.217, 0.011, S, 0.149)
        if k == "silver_shoes":
            for s in (-1, 1):
                egg(s * 0.164, 0.817, 0, 0.093, 0.109, 0.095, W)
            for j in range(4):
                for col in range(4):
                    block(
                        (col - 1.5) * 0.061,
                        0.478 + 0.067 * j,
                        0.237,
                        0.031,
                        0.034,
                        0.008,
                        S if (j + col) % 2 else K,
                    )
        if k == "dancer":
            group = 0.13
            for j in range(13):
                u = (j - 6) / 6
                egg(0.128 * u, 0.822 + 0.31 * u * u, 0.229, 0.022, 0.022, 0.022, W, n=8)
            group = 0
        if k in ("dresser", "silver_shoes", "dancer", "mime", "sleuth"):
            hem = (
                0.24
                if k in ("dresser", "mime", "sleuth")
                else 0.559 if k == "dancer" else 0.395
            )
            egg(
                0,
                (hem + 0.877) * 0.5,
                0,
                waist + 0.053,
                (0.92 - hem) * 0.5,
                0.234,
                K if k in ("dresser", "mime", "dancer") else G,
                taper=0.72,
            )
            for j in range(7):
                x = (j - 3) * 0.051
                if k == "dancer":
                    rod(x, 0.763, x * 1.31, 0.55 + 0.036 * (j % 2), 0.017, W, 0.218)
                elif k == "silver_shoes":
                    egg(x, 0.474, 0.172, 0.039, 0.045, 0.033, W)
        if k == "tiger":
            group = 0.13
            for j in range(21):
                t = j / 20
                egg(
                    -0.12 - 0.475 * sin(t * 2.39),
                    0.492 + 0.685 * t - 0.281 * sin(5 * t),
                    -0.108,
                    0.062,
                    0.089,
                    0.062,
                    K if j % 4 < 2 else S,
                    n=10,
                )
            hose((-0.444, 1.446), (-0.18, 1.491), (-0.333, 1.236), 0.048, K, -0.108)
            group = 0
            for j in range(5):
                egg(
                    0,
                    0.533 + j * 0.137,
                    0,
                    0.199 - j * 0.014,
                    0.036,
                    0.228,
                    K,
                    0.12 * (-1) ** j,
                )
        if k == "bear":
            for s in [-1, 1]:
                egg(s * 0.235, 0.562, 0.127, 0.105, 0.107, 0.058, G)
                for j in range(4):
                    rod(
                        s * 0.164,
                        0.683 + j * 0.038,
                        s * 0.214,
                        0.712 + j * 0.038,
                        0.006,
                        K,
                        0.191,
                    )
        if k == "doctor":
            block(0, 0.821, 0, 0.303, 0.332, 0.171, G)
        if k == "captain":
            egg(0, 1.111, 0, 0.532, 0.213, 0.245, K)
        if k == "constable":
            hose((-0.185, 1.378), (0, 0.938), (0.185, 1.378), 0.016, G, 0.171)
        if heavy:
            for s in (-1, 1):
                rod(0, 0.887, s * 0.223, 1.126, 0.046, K if k == "sailor" else W, 0.234)
            if k != "sailor":
                for j in range(3):
                    egg(0, 0.564 + 0.108 * j, 0.288, 0.028, 0.028, 0.019, W)
        if k == "straw":
            for s in (-1, 1):
                egg(s * 0.088, 1.084, 0.176, 0.098, 0.048, 0.032, K, 0.26 * s)
            block(-0.091, 0.62, 0.197, 0.072, 0.067, 0.016, G)
        if k == "mime":
            for j in range(3):
                egg(0, 0.702 + 0.148 * j, 0.224, 0.04, 0.04, 0.034, W)
        if k == "sleuth":
            egg(0, 1.187, 0, 0.295, 0.237, 0.263, G, taper=0.68)
        if k == "dresser":
            for j in range(8):
                egg((j - 3.5) * 0.034, 1.286, 0.118, 0.033, 0.039, 0.046, W)

    group = 0.75
    obj = k in ("bath", "tram", "clock", "plate", "piano")
    depth = dict(bath=0.307, tram=0.284, clock=0.166, plate=0.176, piano=0.278).get(
        k, a * 0.906
    )
    if metal:
        can(y, a, b, S)
        rod(0, y - 0.088, 0, y - 0.035, 0.053, G, 0.203)
        block(0, y - 0.111, 0.179, 0.137, 0.013, 0.015, K)
    elif not obj:
        egg(0, y, 0, a, b, depth, S if k in ("bear", "straw", "tin", "tiger") else W)
    if k in ("bear", "tiger"):
        for s in [-1, 1]:
            egg(0.81 * s * a, y + b * 0.75, 0, 0.092, 0.091, 0.064, S)
            egg(0.81 * s * a, y + b * 0.75, 0.051, 0.061, 0.056, 0.019, G)
            if k == "tiger":
                for j in range(3):
                    egg(
                        s * 0.191,
                        y + 0.165 - 0.093 * j,
                        0.113,
                        0.083,
                        0.025,
                        0.045,
                        K,
                        0.5 * s,
                    )
        egg(0, y - 0.086, depth - 0.012, 0.157, 0.109, 0.123, W)
        egg(0, y - 0.047, depth + 0.112, 0.066, 0.042, 0.041, K)
        if k == "tiger":
            for j in range(3):
                rod(
                    (j - 1) * 0.06,
                    y + 0.247,
                    (j - 1) * 0.04,
                    y + 0.142,
                    0.021,
                    K,
                    0.193,
                )
    if k in ("dresser", "silver_shoes", "dancer"):
        egg(0, y + 0.128, -0.057, a + 0.044, 0.153, a + 0.031, K)
        for s in (-1, 1):
            if k != "dresser":
                egg(s * a, y - 0.012, -0.016, 0.057, 0.155, 0.11, K)
            if k == "silver_shoes":
                for j in range(4):
                    egg(
                        s * (a + 0.043 * j),
                        y - 0.127 - 0.064 * j,
                        0,
                        0.057,
                        0.052,
                        0.056,
                        K,
                    )
                egg(s * (a + 0.15), y - 0.321, 0, 0.079, 0.033, 0.038, W, 0.57 * s)
        if k == "dresser":
            egg(-0.101, y + 0.269, -0.092, 0.112, 0.117, 0.11, K)
            egg(0, y - 0.028, depth, 0.042, 0.042, 0.112, W)
        if k == "dancer":
            egg(0, y + 0.139, 0, 0.263, 0.142, 0.235, G)
            egg(0, y + 0.115, 0, 0.318, 0.027, 0.264, K)
            group = 0.59
            egg(-0.177, y + 0.292, 0, 0.052, 0.204, 0.037, G, 0.497)
            egg(-0.14, y + 0.142, 0.142, 0.046, 0.046, 0.046, W)
            group = 0.75
    if k in (
        "sailor",
        "captain",
        "constable",
        "doctor",
        "straw",
        "sleuth",
        "mime",
        "tin",
    ):
        h = y + b * 0.765
        if k == "mime":
            for j in range(6):
                egg(
                    (j - 2.5) * 0.064,
                    h + 0.035,
                    0.013,
                    0.072,
                    0.108,
                    0.192,
                    G if j % 2 else K,
                )
        elif k == "tin":
            sweep(
                [
                    (0, h + 0.229 * u, 0.239 * (1 - u) + 0.018)
                    for u in (j / 8 for j in range(9))
                ],
                G,
            )
            block(0, h + 0.257, 0, 0.034, 0.078, 0.034, S)
        elif k == "straw":
            egg(0, h, 0, 0.355, 0.031, 0.245, G)
            sweep(
                [
                    (-0.167 * u * u, h + 0.411 * u, 0.218 * (1 - u) + 0.011)
                    for u in (j / 12 for j in range(13))
                ],
                G,
            )
        elif k == "sleuth":
            egg(0, h, 0, 0.203, 0.145, 0.191, G)
            egg(0, h - 0.026, 0, 0.184, 0.029, 0.307, K)
            for s in [-1, 1]:
                egg(0.147 * s, h - 0.029, 0, 0.068, 0.111, 0.093, G)
        elif k == "sailor":
            egg(0, h + 0.056, 0, 0.209, 0.102, 0.186, W, 0.18)
            egg(0, h, 0, 0.176, 0.034, 0.18, K)
            egg(0.035, y - 0.03, 0.164, 0.084, 0.064, 0.107, W)
            egg(-0.032, y - 0.143, 0.076, 0.153, 0.118, 0.135, W)
        else:
            radius = dict(straw=0.371, captain=0.311, doctor=0.304, constable=0.255)[k]
            egg(0, h, 0, radius, 0.038, 0.253, G if k == "straw" else K)
            egg(
                0,
                h + 0.103,
                0,
                radius * 0.735,
                0.145 if k != "constable" else 0.219,
                0.202,
                K if k != "straw" else S,
                taper=0.31,
            )
            if k == "straw":
                for j in range(10):
                    x = (j - 4.5) * 0.063
                    rod(x, h, x * 1.15, h - 0.047 - 0.033 * cos(j), 0.012, G, 0.158)
            elif k == "doctor":
                for s in (-1, 1):
                    egg(s * 0.079, y + 0.03, 0.211, 0.083, 0.084, 0.022, K)
                    egg(s * 0.079, y + 0.03, 0.229, 0.069, 0.066, 0.013, W)
            else:
                egg(0, h + 0.064, 0.207, 0.044, 0.054, 0.022, W)
                if k == "captain":
                    egg(0, y - 0.147, 0.04, 0.224, 0.169, 0.186, G, taper=-0.49)
    if k == "bird":
        for j in range(3):
            egg(
                0.079 * j - 0.083,
                y + 0.33,
                0,
                0.066,
                0.101 + 0.054 * j,
                0.064,
                G,
                -j * 0.361,
            )
        egg(0, y - 0.068, 0.291, 0.139, 0.069, 0.162, G)
        egg(0, y - 0.146, 0.252, 0.114, 0.041, 0.117, S)
    if k == "goat":
        for s in [-1, 1]:
            hose(
                (s * 0.122, y + 0.185),
                (s * 0.283, y + 0.321),
                (s * 0.174, y + 0.487),
                0.046,
                G,
            )
            egg(s * 0.224, y + 0.088, 0, 0.121, 0.051, 0.063, W, s * 0.4)
        egg(0, y - 0.31, 0.124, 0.079, 0.173, 0.077, K, taper=-0.56)
        egg(0, y - 0.113, depth, 0.158, 0.114, 0.138, W)
        for s in (-1, 1):
            egg(s * 0.051, y - 0.076, depth + 0.129, 0.017, 0.014, 0.014, K)
    if k == "goat":
        for j, (xx, dd, hh) in enumerate(v):
            if hh > y + 0.18:
                v[j] = (xx, dd + (hh - y - 0.18) * 0.69, hh)
    if k == "bones":
        egg(0, y - 0.186, 0.071, 0.15, 0.124, 0.131, W)
        egg(0, y - 0.065, 0.216, 0.037, 0.043, 0.019, K, taper=0.7)
        block(0, y - 0.165, 0.204, 0.135, 0.054, 0.019, K)
        for j in range(6):
            block((j - 2.5) * 0.043, y - 0.164, 0.226, 0.017, 0.04, 0.009, W)

    eye_h = y + dict(piano=0.141, tram=0.038, bath=0.017, clock=0.059, plate=0.071).get(
        k, 0.044
    )
    spacing = dict(
        piano=0.144, tram=0.102, bath=0.103, clock=0.106, plate=0.107, bones=0.093
    ).get(k, a * 0.332)
    for s in [-1, 1]:
        start = len(v)
        narrow = k in ("bear", "dresser", "doctor", "sleuth", "straw")
        w = dict(
            clock=0.05,
            plate=0.084,
            tiger=0.057,
            goat=0.048,
            bath=0.085,
            piano=0.104,
            tram=0.094,
        ).get(k, 0.032 if narrow else 0.069)
        tall = dict(
            clock=0.074,
            plate=0.065,
            doctor=0.041,
            tiger=0.108,
            bath=0.04,
            goat=0.081,
            tram=0.094,
            captain=0.049,
        ).get(k, 0.054 if narrow else 0.093)
        z = depth + (0.034 if k == "doctor" else 0.0)
        if k == "straw":
            egg(s * spacing, eye_h, z, 0.024, 0.034 if s < 0 else 0.062, 0.019, K)
        elif k == "sailor" and s < 0:
            hose((-0.112, eye_h), (-0.064, eye_h + 0.052), (-0.018, eye_h), 0.012, K, z)
        elif k == "mime":
            egg(s * spacing, eye_h, z, 0.021, 0.084, 0.018, K)
        elif k == "bones":
            egg(s * spacing, eye_h, z, 0.076, 0.097, 0.034, K, -s * 0.26)
            egg(s * spacing + 0.014, eye_h, z + 0.034, 0.022, 0.029, 0.014, W)
        else:
            if not narrow:
                egg(s * spacing, eye_h, z, w, tall, 0.034, W)
            egg(
                s * spacing + 0.006,
                eye_h,
                z + (0.005 if narrow else 0.033),
                w * 0.61,
                tall * (0.58 if narrow else 0.71),
                0.017,
                K,
            )
            if k in ("dancer", "mime", "tiger", "silver_shoes"):
                egg(
                    s * spacing + 0.016,
                    eye_h + 0.023,
                    z + 0.047,
                    0.012,
                    0.018,
                    0.009,
                    W,
                    n=8,
                )
        if k in ("sleuth", "doctor", "captain", "piano", "goat"):
            angle = dict(
                captain=0.32, doctor=-0.17, sleuth=0.26, piano=-0.31, goat=0.23
            )[k]
            egg(
                s * spacing,
                eye_h + tall * 0.56,
                z + 0.054,
                w * 1.08,
                tall * 0.61,
                0.011,
                W,
                s * angle,
            )
            rod(
                s * spacing - w,
                eye_h - s * angle * w,
                s * spacing + w,
                eye_h + s * angle * w,
                0.009,
                K,
                z + 0.066,
            )
        weight(start, 0.08 + eye_h * 0.1)
        if k not in ("bones", "tram", "bear"):
            brow = eye_h + tall + 0.011
            rod(
                s * spacing - 0.046,
                brow,
                s * spacing + 0.046,
                brow + s * 0.022 * (1 if k in ("captain", "constable", "tin") else -1),
                0.012,
                K,
                z + 0.009,
            )
        if k in ("captain", "constable", "doctor"):
            egg(0.083 * s, y - 0.071, depth + 0.01, 0.099, 0.042, 0.044, K, -0.22 * s)
        if k == "dancer":
            for j in range(3):
                rod(
                    s * (spacing + 0.035),
                    eye_h + 0.05,
                    s * (spacing + 0.055 + 0.023 * j),
                    eye_h + 0.108,
                    0.008,
                    K,
                    z + 0.033,
                )
    if k not in ("bones", "bird", "piano", "bear", "tin", "doctor"):
        offset = dict(tiger=0.111, bear=0.111, goat=0.125, sailor=0.05).get(k, -0.009)
        low = dict(
            bath=0.078,
            sailor=0.13,
            tram=0.114,
            tiger=0.151,
            bear=0.148,
            goat=0.156,
            doctor=0.131,
            captain=0.129,
            constable=0.126,
        ).get(k, 0.093)
        smile(
            y - low,
            depth + offset,
            0.127 if obj or k == "tiger" else 0.072,
            0.049 if k in ("dancer", "tiger", "plate", "mime", "tram") else 0.022,
            0.048 if k not in ("tin", "clock", "constable") else -0.016,
            0.019 if k == "sleuth" else 0.0,
        )
    if k == "straw":
        for j in range(5):
            rod(
                (j - 2) * 0.033,
                y - 0.122,
                (j - 2) * 0.033,
                y - 0.068,
                0.005,
                K,
                depth + 0.017,
            )
    if k == "sleuth":
        egg(0, y - 0.022, depth, 0.036, 0.051, 0.096, W)

    if k == "plate":
        for j, (xx, dd, hh) in enumerate(v):
            v[j] = (xx, dd, hh - 0.486)
    group = 1.0
    x, h = right
    if k == "bear":
        egg(x, h + 0.163, 0.113, 0.137, 0.144, 0.113, G)
        egg(x, h + 0.271, 0.113, 0.142, 0.038, 0.116, K)
        egg(x, h + 0.148, 0.207, 0.099, 0.078, 0.026, W)
        group = 0.13
        egg(x, h + 0.134, 0.239, 0.022, 0.022, 0.012, G)
    if k == "tiger":
        hose((x - 0.151, h), (x, h + 0.327), (x + 0.151, h), 0.019, K, 0.143)
        block(x, h - 0.092, 0.135, 0.158, 0.087, 0.076, G)
        for j in range(5):
            block(x + (j - 2) * 0.057, h - 0.092, 0.216, 0.011, 0.084, 0.011, W)
    if k == "sailor":
        block(x, h + 0.091, 0.134, 0.133, 0.026, 0.043, G)
    if k == "dresser":
        for s in (-1, 1):
            egg(x + s * 0.076, h + 0.084, 0.147, 0.083, 0.056, 0.039, G, 0.359 * s)
        hose(
            (x, h + 0.081),
            (x + 0.224, h - 0.13),
            (x + 0.115, h - 0.388),
            0.024,
            S,
            0.147,
        )
    if k in ("silver_shoes", "sleuth"):
        rod(x, h, x, h + 0.261, 0.026, G, 0.127)
        if k == "sleuth":
            # Open lens. The eye remains visible when the rim crosses the face.
            for j in range(16):
                t = 2 * pi * j / 16
                egg(
                    x + 0.147 * cos(t),
                    h + 0.356 + 0.147 * sin(t),
                    0.127,
                    0.017,
                    0.04,
                    0.019,
                    K,
                    t,
                    n=8,
                )
            rod(x + 0.063, h + 0.451, x + 0.108, h + 0.39, 0.012, W, 0.154)
        else:
            egg(x, h + 0.356, 0.127, 0.164, 0.164, 0.036, K)
            egg(x, h + 0.356, 0.159, 0.14, 0.14, 0.019, W)
            rod(x - 0.063, h + 0.312, x + 0.048, h + 0.427, 0.013, W, 0.185)
    if k == "straw":
        for j in range(3):
            block(x + 0.023 * j, h + 0.066 + j * 0.027, 0.143, 0.121, 0.011, 0.065, W)
    if k == "tin":
        egg(x, h + 0.112, 0.132, 0.126, 0.113, 0.105, G, taper=0.49)
        rod(x + 0.044, h + 0.151, x + 0.242, h + 0.293, 0.021, K, 0.132)
    if k == "bird":
        rod(x - 0.015, h, x + 0.067, h + 0.263, 0.018, G, 0.092)
        egg(x + 0.076, h + 0.285, 0.092, 0.064, 0.064, 0.064, W)
    if k == "goat":
        egg(x, h + 0.143, 0.103, 0.125, 0.128, 0.094, G, taper=0.5)
        egg(x, h + 0.036, 0.103, 0.162, 0.031, 0.124, W)
    if k == "doctor":
        group = 0.25
        bag = len(v)
        egg(-0.411, 0.454, 0.092, 0.172, 0.154, 0.1, K)
        hose((-0.49, 0.55), (-0.412, 0.794), (-0.336, 0.55), 0.022, K, 0.092)
        weight(bag, 1.0)
        group = 1.0
        hose((0.211, 1.369), (0.293, 0.441), (x, h), 0.018, K, 0.193)
        egg(x, h, 0.148, 0.085, 0.085, 0.041, G)
    if k == "constable":
        egg(x, h + 0.094, 0.129, 0.167, 0.03, 0.145, W)
    if k == "captain":
        block(x, h + 0.082, 0.125, 0.159, 0.046, 0.128, S)
        for j in range(3):
            block(x + (j - 1) * 0.091, h + 0.13, 0.125, 0.04, 0.014, 0.124, G)
    if k == "bones":
        stroke(
            [
                (x, h),
                (x - 0.112, h - 0.224),
                (x + 0.147, h - 0.224),
                (x + 0.024, h - 0.034),
            ],
            0.011,
            G,
            0.137,
        )


# Review-only hand positions in local metres (lateral, height, forward).
# The mesh generator uses the same curve controls for all three study drawings.
poses = [
    [
        [(0.21, 0.91, 0.54), (0.19, 0.85, 0.62)],
        [(0.19, 0.78, 0.52), (0.20, 0.90, 0.54)],
        [(0.38, 0.48, 0), (0.38, 0.46, 0.05)],
    ],
    [
        [(0.22, 1.06, 0.27), (0.22, 1.05, 0.3)],
        [(0.16, 1.11, 0.43), (0.29, 1.32, 0.22)],
        [(0.13, 0.42, 0.32), (0.13, 0.42, 0.31)],
    ],
    [
        [(0.27, 0.74, 0.24), (0.36, 0.71, 0.14)],
        [(0.24, 1.09, 0.33), (0.39, 1.22, 0.37)],
        [(0.19, 0.58, 0.18), (0.22, 0.62, 0.17)],
    ],
    [
        [(0.11, 0.91, 0.57), (0.14, 0.85, 0.58)],
        [(0.32, 0.41, 0.13), (0.36, 0.57, 0.22)],
        [(0.24, 0.84, 0.53), (0.29, 0.89, 0.44)],
    ],
    [
        [(0.14, 0.72, 0.52), (0.16, 0.82, 0.54)],
        [(0.22, 0.89, 0.42), (0.21, 0.87, 0.49)],
        [(0.22, 0.69, 0.49), (0.22, 0.76, 0.49)],
    ],
    [
        [(0.52, 1.42, 0.11), (0.61, 1.32, 0.06)],
        [(0.225, 0.59, 0.14), (0.225, 0.59, 0.14)],
        [(0.34, 0.42, 0.11), (0.34, 0.42, 0.11)],
    ],
    [[], [], []],
    [
        [(0.16, 0.84, 0.36), (0.17, 0.88, 0.38)],
        [(0.21, 0.51, 0.2), (0.18, 0.49, 0.23)],
        [(0.15, 0.65, 0.26), (0.13, 0.69, 0.19)],
    ],
    [
        [(0.17, 0.53, 0.14), (0.34, 1.253, -0.19)],
        [(0.14, 0.89, 0.33), (0.28, 1.386, 0.314)],
        [(0.22, 0.84, 0.27), (0.462, 1.202, 0.572)],
    ],
    [
        [(0.16, 1.29, 0.48), (0.23, 1.23, 0.46)],
        [(0.13, 0.94, -0.31), (0.17, 0.98, -0.29)],
        [(0.69, 1.19, 0.09), (0.69, 1.24, 0.12)],
    ],
    [
        [(0.28, 0.62, 0.11), (0.31, 0.74, 0.21)],
        [(0.31, 0.59, 0.03), (0.28, 0.62, 0.02)],
        [(0.19, 0.61, 0.06), (0.18, 0.59, 0.06)],
    ],
]

study = "--study" in sys.argv
for ordinal in range(33 if study else len(types)):
    i = ordinal // 3 if study else ordinal
    drawing = ordinal % 3
    k = types[i]

    v, f, colors = [], [], []
    group = 0

    def is_a(lst):
        return k in lst.split()

    animal = i < 13 or k in ["goat", "bird"]
    heavy = is_a("doctor captain constable bear sailor")
    lanky = is_a("dresser strip_cat sleuth clown dancer dog")
    obj = is_a("clock bath tram plate piano")
    y = 1.52 if lanky else 1.18 if animal or obj else 1.33
    a = dict(
        mouse=0.36,
        poodle=0.39,
        dog=0.281,
        cat=0.361,
        strip_cat=0.262,
        brick_mouse=0.222,
        clown=0.158,
        clown_dog=0.342,
        frog=0.409,
        sleuth=0.166,
        doctor=0.272,
    ).get(k, 0.335 if animal else 0.205 if lanky else 0.245)
    b = 0.203 if k == "frog" else a
    if k == "clown":
        y = 1.66
    if k == "cat":
        y = 1.196
    if k == "dog":
        y = 1.38
    if k == "poodle":
        y = 1.29
    body = 0.36 if heavy else 0.154 if lanky else 0.235
    body = dict(
        doctor=0.40,
        sleuth=0.12,
        strip_cat=0.121,
        brick_mouse=0.071,
        poodle=0.125,
        dog=0.141,
        clown=0.202,
        mime=0.178,
        cat=0.158,
        captain=0.418,
    ).get(k, body)
    coat = (
        W
        if is_a("sailor tin brick_mouse bones clown_dog")
        else S if is_a("bear straw tiger doctor") else K
    )
    if i >= 11:
        company_body(k)
    elif k == "dinosaur":
        egg(0, 0.73, 0, 1.06, 0.55, 0.51, W)
        for j in range(4):
            x = (-0.76, -0.49, 0.45, 0.75)[j]
            leg = len(v)
            depth = 0.23 * (-1) ** j
            tone = S if j % 2 else W
            egg(x, 0.394, depth, 0.185, 0.39, 0.172, tone)
            egg(x + 0.02, 0.095, depth, 0.185, 0.095, 0.172, tone)
            for toe in range(3):
                egg(x - 0.07 + 0.09 * toe, 0.051, depth + 0.146, 0.041, 0.039, 0.025, W)
            weight(leg, 0.12 if j == 2 else 0.06)
        for j in range(13):
            u = j / 13
            x = 0.61 + 0.71 * u + 0.19 * sin(pi * u)
            h = 0.83 + 1.53 * u
            r = 0.309 - 0.176 * u
            for sign in (-1, 1):
                rod(x - 0.026, h, x + 0.008, h + 0.063, 0.007, K, sign * (r - 0.002))
                tx = -0.86 - 1.41 * u
                ty = 0.73 - 0.42 * sin((0.14 + 1.41 * u) / 1.64 * 2.53)
                rod(
                    tx,
                    ty,
                    tx + 0.026,
                    ty + 0.046,
                    0.006,
                    K,
                    sign * (0.32 * (1 - (0.14 + 1.41 * u) / 1.64) ** 1.23 + 0.009),
                )
        for j in range(11):
            x = -0.79 + j * 0.143
            top = 0.73 + 0.55 * math.sqrt(1 - (x / 1.06) ** 2)
            rod(x, top - 0.062, x + 0.043, top + 0.013, 0.008, K, 0.095)
        for j in range(5):
            for s in [-1, 1]:
                rod(
                    0.074 + 0.096 * j,
                    0.54,
                    0.139 + 0.096 * j,
                    0.675 + 0.02 * j,
                    0.006,
                    K,
                    (0.485 - 0.012 * j) * s,
                )
        sweep(
            [
                (
                    0.61 + 0.71 * u + 0.19 * sin(pi * u),
                    0.83 + 1.53 * u,
                    0.309 - 0.176 * u,
                )
                for u in (j / 30 for j in range(31))
            ]
        )
        sweep(
            [
                (
                    -0.72 - 1.64 * u,
                    0.73 - 0.42 * sin(u * 2.53),
                    0.32 * (1 - u) ** 1.23 + 0.009,
                )
                for u in (j / 30 for j in range(31))
            ]
        )
        egg(1.47, 2.36, 0, 0.395, 0.188, 0.216, W)
        egg(1.51, 2.175, 0, 0.188, 0.084, 0.156, W, -0.37)
        for s in [-1, 1]:
            rod(1.43, 2.254, 1.68, 2.218, 0.011, K, 0.146 * s)
            rod(1.417, 2.515, 1.495, 2.483, 0.012, K, 0.15 * s)
        for s in [-1, 1]:
            weight_start = len(v)
            egg(1.44, 2.42, s * 0.208, 0.047, 0.07, 0.025)
            weight(weight_start, 0.325)
            egg(1.75, 2.38, s * 0.114, 0.018, 0.021, 0.016)
    else:
        for s in [-1, 1]:
            group = 0.25 if s == -1 else 0.5
            x = s * (0.126 if not lanky else 0.09)
            light = is_a(
                "poodle dancer dresser silver_shoes brick_mouse bones clown_dog"
            )
            tone = W if light else G if k == "tin" else K
            stride = 0.098 * sin(i * 2.1) + (0.12 if k == "frog" else 0)
            foot = 1.4 * x + stride * s
            lift = 0.148 if k == "frog" and s < 0 else 0
            if k == "bath":
                continue
            if k == "cat":
                foot = s * 0.242
            if k == "clown":
                foot = s * 0.253
                x = s * 0.2
            if k == "brick_mouse":
                foot = s * 0.114
            if k == "poodle":
                foot = s * 0.149
            if k == "dog":
                foot = s * 0.179
            leg_start = len(v)
            hose(
                (x, 0.5),
                (
                    (
                        s * 0.087
                        if k == "poodle"
                        else x if k == "clown" else x + sin(i) * 0.11
                    ),
                    0.28,
                ),
                (foot, 0.1 + lift),
                (
                    0.085
                    if heavy
                    else (
                        0.035
                        if is_a("strip_cat brick_mouse")
                        else 0.052 if k == "mouse" else 0.061
                    )
                ),
                tone,
            )
            egg(
                foot + s * 0.03,
                0.08 + lift,
                0.055,
                (
                    0.196
                    if k in ["mouse", "clown", "frog"]
                    else 0.072 if k == "brick_mouse" else 0.136
                ),
                0.08,
                0.241 if k == "mouse" else 0.092 if k == "brick_mouse" else 0.171,
                (
                    W
                    if k
                    in [
                        "silver_shoes",
                        "mouse",
                        "frog",
                        "rabbit",
                        "clown",
                        "dog",
                        "clown_dog",
                        "brick_mouse",
                    ]
                    else K
                ),
                s * 0.08,
            )
            dx = body + 0.184
            h = 0.80 if s > 0 else 0.59 + 0.24 * cos(1.61 * i)
            X = s * (dx + 0.057) if s > 0 else -body - 0.16 - 0.15 * sin(i)
            if i >= 21:
                X = s * (dx + 0.07 * cos(i))
                h = 0.71 + 0.21 * sin(i + s)
            if k == "cat":
                X, h = s * 0.09, 0.56
            if k in ["mouse", "clown"]:
                X, h = s * body, 0.544 if k == "mouse" else 0.805
            if k == "frog":
                X, h = (0.604, 1.32) if s > 0 else (-0.219, 0.583)
            if k == "poodle":
                X, h = (0.501, 0.714) if s > 0 else (-0.203, 0.67)
            if k == "dresser":
                X, h = 0.039 * s, 0.394
            if k == "sleuth" and s < 0:
                X, h = -0.12, 0.481
            if k == "rabbit":
                for j in range(3):
                    egg(foot + (j - 1) * 0.068, 0.062, 0.166, 0.066, 0.057, 0.087, W)
            if k == "poodle":
                egg(x, 0.35, 0.008, 0.083, 0.029, 0.081, K)
                rod(foot, 0.024, foot, 0.14, 0.03, K, -0.083)
            w = 0.076 if heavy else 0.032 if is_a("strip_cat brick_mouse") else 0.054
            elbow = (s * (dx + 0.17), 0.40 + 0.23 * sin(i + s))
            if k in ["mouse", "clown", "cat"]:
                elbow = (s * (dx + 0.29), 0.80 if k != "clown" else 1.16)
            if k == "clown":
                X = s * 0.219
            if k == "bath":
                continue
            if obj:
                X = s * 0.62
            if k == "poodle":
                egg(0.118 * s, 0.21, 0.004, 0.067, 0.11, 0.066, W, -0.39 * s)
            weight(leg_start, 0.06)
            if k == "frog" and s < 0:
                elbow = (-0.699, 0.795)
            if k == "cat":
                elbow = (s * 0.774, 0.595)
            if k == "rabbit" and s > 0:
                X = 0.562
            if k == "dog" and s > 0:
                X = 0.47
            if k == "clown_dog" and s > 0:
                X = 0.503
            if k == "dog":
                elbow = (-0.48, 0.49) if s < 0 else (0.417, 0.52)
            if k == "rabbit" and s < 0:
                X, h, elbow = -0.21, 0.54, (-0.86, 0.714)
            if k == "strip_cat":
                X, h, elbow = s * 0.22, 0.537 + s * 0.08, (s * 0.403, 0.953)
            if k == "clown_dog" and s < 0:
                X, h, elbow = -0.33, 0.335, (-0.57, 0.72)
            if k == "clown":
                w = 0.072
                elbow = (s * 0.829, 1.089)
            if k == "frog" and s > 0:
                elbow = (0.52, 0.835)
            arm_start = len(v)
            if study:
                radius, h, reach = poses[i][drawing][int(s > 0)]
                X = s * radius
                elbow = (
                    s * max(0.33, radius * 0.86),
                    (0.85 + h) * 0.5 + (-0.19 if h > 0.98 else 0.03),
                )

            hose(
                (
                    s * body * 0.73,
                    1.197 if k == "clown" else 0.77 if not lanky else 0.94,
                ),
                elbow,
                (X, h),
                w,
                K if is_a("dog frog") else tone,
                -0.19 if k == "cat" else 0,
            )
            if k == "sailor":
                egg(X - 0.03 * s, h - 0.076, 0.01, 0.105, 0.14, 0.112, S)
            palm = -0.223 if k == "cat" else 0.045
            if is_a("clown dog frog"):
                tone = W
            spread = (k == "frog" and s > 0) or (study and k == "clown")
            size = 0.72 if k == "brick_mouse" else 1.15 if spread else 1.0
            egg(X, h, palm, 0.091 * size, 0.085 * size, 0.079 * size, tone)
            for j in range(4):
                u = j - 1.5
                angle = s * u * (0.87 if spread else 0.71 if i < 11 else 0.52)
                direction = 1 if spread or s > 0 else -1
                length = (0.137 if spread else 0.092 if i < 11 else 0.076) * size
                egg(
                    X + length * sin(angle),
                    h + direction * length * cos(angle),
                    palm + 0.03,
                    0.039 * size,
                    (0.083 if spread else 0.053) * size,
                    0.043 * size,
                    tone,
                    -direction * angle,
                )
            for index in range(arm_start, len(v)):
                fraction = min(1.0, (index - arm_start) // 8 / 12.0)
                colors[index] = (
                    colors[index][0],
                    group,
                    0.2 + 0.8 * fraction,
                    1,
                )
            if study:
                for index in range(arm_start, len(v)):
                    vx, vy, vz = v[index]
                    t = min(1.0, (index - arm_start) // 8 / 12.0)
                    v[index] = (vx, vy - (reach + (0.19 if k == "cat" else 0)) * t, vz)
        group = 0
        egg(
            0,
            (y + (0.644 if k == "clown" else 0.28)) / 2,
            0,
            0.042 if k == "bones" else body,
            (y - (0.684 if k == "clown" else 0.32)) / 2,
            0.092 if k == "brick_mouse" else 0.205,
            coat,
            0,
            0.28 if not heavy else 0.11,
        )
        if k == "poodle":
            egg(0, 0.865, 0, 0.231, 0.137, 0.186, W)
            egg(0, 0.794, 0.028, 0.21, 0.134, 0.202, K)
            egg(0.056, 0.519, 0, 0.225, 0.111, 0.243, K, 0.08, 0.65)
        if is_a("dancer dresser silver_shoes"):
            egg(0, 0.53, 0, 0.28, 0.164, 0.255, G, 0, 0.63)
        if k == "bones":
            for j in range(5):
                egg(0, 0.55 + j * 0.09, 0.16, 0.22 - j * 0.012, 0.025, 0.099, W)
        if k in ["mouse", "rabbit"]:
            egg(0, 0.496, 0, 0.26, 0.169, 0.231, W, 0, 0.19)
            for s in [-1, 1]:
                egg(s * 0.087, 0.51, 0.218, 0.036, 0.059, 0.018, K)
            for s in [-1, 1]:
                egg(s * 0.087, 0.51, 0.23, 0.022, 0.044, 0.014, W)
        if k == "rabbit":
            egg(0, 0.531, -0.24, 0.121, 0.115, 0.112, W)
        if k == "clown":
            for s in [-1, 1]:
                egg(0.216 * s, 0.445, 0, 0.147, 0.367, 0.151, K, s * 0.23, -0.38)
                egg(0.145 * s, 0.778, 0, 0.173, 0.202, 0.178, K, -s * 0.18, 0.4)
            for j in range(3):
                egg(0, 0.803 + 0.196 * j, 0.193, 0.049, 0.049, 0.049, W)
            for j in range(9):
                egg(
                    (j - 4) * 0.063,
                    1.417,
                    0.0,
                    0.066,
                    0.087,
                    0.101,
                    W,
                    0.21 * (4 - j),
                )
        if is_a("cat strip_cat tiger mouse brick_mouse"):
            tail = len(v)
            if k == "cat":
                hose((-0.09, 0.48), (-0.85, 0.217), (-0.601, 0.737), 0.059, K, -0.092)
                egg(-0.602, 0.73, -0.093, 0.061, 0.059, 0.064)
            elif k == "tiger":
                for j in range(13):
                    egg(
                        -0.33 - 0.188 * sin(j * 0.32),
                        0.39 + j * 0.077,
                        -0.146,
                        0.075,
                        0.098,
                        0.089,
                        K if j % 2 else S,
                    )
            else:
                hose(
                    (-0.09, 0.48),
                    (-0.794, 0.121),
                    (-0.733, 0.876),
                    (
                        0.039
                        if k == "strip_cat"
                        else 0.011 if k == "brick_mouse" else 0.016
                    ),
                    K,
                    -0.093,
                )
            weight(tail, 0.93)
        group = 0.75
        z = 0.35 if obj and k not in ["clock", "plate"] else 0
        for s in [-1, 1]:
            if k == "mouse":
                group = 0.63 if s < 0 else 0.867
            if is_a("bear mouse brick_mouse tiger"):
                egg(
                    s * (0.197 if k == "brick_mouse" else 0.268),
                    y + (0.159 if k == "brick_mouse" else 0.284),
                    0,
                    0.192 if k == "mouse" else 0.108,
                    0.192 if k == "mouse" else 0.104,
                    0.04 if k == "mouse" else 0.079,
                    coat,
                )
            group = 0.75
            if k == "rabbit":
                ear = len(v)
                hose(
                    (s * 0.11, y + 0.22),
                    (s * 0.327, y + 1.03),
                    (s * 0.408, y + 0.589),
                    0.081,
                    K,
                )
                egg(s * 0.408, y + 0.589, 0.002, 0.09, 0.109, 0.091)
                weight(ear, 0.96)
            if is_a("cat strip_cat goat"):
                egg(
                    s * 0.225,
                    y + 0.235,
                    0,
                    0.125,
                    0.202 if k == "strip_cat" else 0.184,
                    0.111,
                    K,
                    -s * 0.369,
                    0.75,
                )
            if is_a("clown_dog poodle dog"):
                ear = len(v)
                egg(
                    s * (0.253 if k == "dog" else 0.348),
                    y - 0.052,
                    -0.086 if k == "poodle" else 0,
                    0.061 if k == "poodle" else 0.105,
                    0.25 if k == "dog" else 0.188 if k == "clown_dog" else 0.282,
                    0.117,
                    W if k in ["dog", "poodle"] else K,
                    s * (0.73 if k == "clown_dog" else 0.232),
                    -0.29,
                )
                if k == "poodle":
                    egg(s * 0.321, y - 0.237, -0.061, 0.069, 0.105, 0.079, W)
                weight(ear, 0.96)
        egg(
            0,
            y,
            z,
            a,
            b,
            a * 0.91,
            K if is_a("cat mouse rabbit") else S if is_a("tiger bear straw") else W,
        )
        if k == "mouse":
            egg(0, y - 0.017, 0.229, 0.259, 0.282, 0.099, W)
        if k == "frog":
            egg(0, 0.711, 0.166, 0.201, 0.312, 0.089, W)
            for s in [-1, 1]:
                egg(s * 0.056, 0.802, 0.253, 0.061, 0.037, 0.024, K, s * 0.28)
            for j in range(2):
                egg(0, 0.536 + j * 0.128, 0.253, 0.027, 0.027, 0.017, K)
            egg(0, y - 0.072, 0.28, 0.345, 0.166, 0.117, W)
            lip = len(v)
            smile(y - 0.097, 0.397, 0.294, 0.112, 0.107)
            for j in range(lip, len(v)):
                xx, dd, hh = v[j]
                v[j] = (xx, dd + 0.055 * ((hh - y + 0.072) / 0.166) ** 2, hh)
        for s in [-1, 1]:
            Y = y + b * (0.89 if k == "frog" else 0.19)
            eye = len(v)
            spacing, wide, tall = {
                "cat": (0.13, 0.142, 0.171),
                "mouse": (0.099, 0.105, 0.179),
                "poodle": (0.124, 0.11, 0.107),
                "dog": (0.071, 0.079, 0.142),
                "rabbit": (0.083, 0.099, 0.156),
                "frog": (0.147, 0.139, 0.155),
                "strip_cat": (0.09, 0.047, 0.057),
                "brick_mouse": (0.074, 0.049, 0.092),
                "clown": (0.044, 0.039, 0.062),
                "clown_dog": (0.102, 0.105, 0.145),
            }[k]
            depth = a * 0.842
            if k == "frog":
                egg(s * spacing, Y - 0.028, 0.205, wide, 0.17, 0.162, W)
                eye = len(v)
            egg(s * spacing, Y, depth, wide, tall, 0.061, W)
            weight(eye, 0.08 + Y * 0.1)
            pupil = len(v)
            pw, ph = {
                "cat": (0.055, 0.111),
                "mouse": (0.041, 0.106),
                "dog": (0.024, 0.086),
                "strip_cat": (0.016, 0.026),
                "brick_mouse": (0.018, 0.058),
                "clown": (0.015, 0.037),
                "frog": (0.053, 0.092),
                "poodle": (0.063, 0.071),
                "rabbit": (0.029, 0.082),
            }.get(k, (0.05, 0.085))
            px = s * spacing + (0.027 if k in ["frog", "cat"] else 0.007)
            egg(px, Y, depth + 0.059, pw, ph, 0.021)
            if k in ["poodle", "clown_dog", "dog"]:
                egg(
                    px + pw * 0.46,
                    Y + ph * 0.42,
                    depth + 0.077,
                    pw * 0.38,
                    ph * 0.23,
                    0.009,
                    W,
                )
            weight(pupil, 0.30 + Y * 0.1)
            if k == "poodle":
                lid = len(v)
                egg(
                    s * spacing,
                    Y + 0.075,
                    depth + 0.078,
                    0.107,
                    0.066,
                    0.021,
                    W,
                    s * 0.088,
                )
                hose(
                    (s * spacing - 0.106, Y + 0.023),
                    (s * spacing, Y - 0.007),
                    (s * spacing + 0.106, Y + 0.026),
                    0.012,
                    K,
                    depth + 0.103,
                )
                for j in range(4):
                    xx = s * (spacing + 0.022 * j + 0.022)
                    rod(
                        xx,
                        Y + 0.014,
                        xx + s * 0.027,
                        Y + 0.056 + 0.006 * j,
                        0.009,
                        K,
                        depth + 0.104,
                    )
                weight(lid, 0.08 + Y * 0.1)
            if k in ["clown", "dog", "poodle", "clown_dog"]:
                brow = Y + tall + 0.016
                hose(
                    (s * spacing - wide * 0.8, brow),
                    (s * spacing, brow + 0.058),
                    (s * spacing + wide * 0.8, brow + 0.016 * s),
                    0.009,
                    K,
                    depth + 0.014,
                )
            # Wrap eye paint around the front of the head in profile.
            for j in range(eye, len(v)):
                xx, dd, hh = v[j]
                v[j] = (
                    xx,
                    dd + (0.094 if k == "cat" else 0.046) * (xx / a) ** 2,
                    hh,
                )
        if is_a("cat mouse dog rabbit brick_mouse strip_cat clown_dog"):
            width, depth, nose, grin, gap, lift = {
                "cat": (0.297, 0.091, 0.044, 0.221, 0.078, 0.102),
                "mouse": (0.219, 0.212, 0.062, 0.137, 0.056, 0.063),
                "dog": (0.189, 0.278, 0.101, 0.128, 0.056, 0.059),
                "rabbit": (0.228, 0.157, 0.051, 0.163, 0.066, 0.074),
                "brick_mouse": (0.096, 0.28, 0.035, 0.082, 0.014, 0.029),
                "strip_cat": (0.207, 0.117, 0.058, 0.104, 0.021, 0.049),
                "clown_dog": (0.232, 0.171, 0.076, 0.133, 0.076, 0.05),
            }[k]
            end = a * 0.796 + depth
            snout = len(v)
            egg(0, y - 0.128, a * 0.796, width, 0.14, depth, W)
            if k == "brick_mouse":
                for j in range(snout, len(v)):
                    xx, dd, hh = v[j]
                    reach = max(0, (-dd - 0.796 * a) / depth)
                    v[j] = (xx * (1 - 0.65 * reach), dd, hh + 0.057 * reach)
            egg(
                0,
                y - (0.038 if k == "mouse" else 0.061),
                end,
                nose,
                nose * 0.78,
                nose,
                K,
            )
            lip = len(v)
            smile(
                y - 0.188, end - 0.009, grin, gap, lift, 0.024 if k == "cat" else 0.009
            )
            # Project the drawing onto the muzzle instead of floating a flat
            # decal past the nose. Keep a shallow relief for the ink pass.
            for j in range(lip, len(v)):
                xx, dd, hh = v[j]
                u = (xx / width) ** 2 + ((hh - y + 0.128) / 0.14) ** 2
                surface = a * 0.796 + depth * math.sqrt(max(0.03, 1 - u))
                v[j] = (
                    xx,
                    -surface
                    - 0.006
                    + (dd + end - 0.009 - 0.042 * (xx / grin) ** 2) * 0.54,
                    hh,
                )
        elif k == "clown":
            egg(0, y - 0.028, 0.164, 0.043, 0.039, 0.051, W)
            smile(y - 0.091, 0.143, 0.079, 0.038, 0.037)
        elif k == "poodle":
            egg(0, y - 0.06, 0.38, 0.049, 0.03, 0.03, K)
            smile(y - 0.151, 0.34, 0.085, 0.044, 0.032, 0.014)
        if k == "clown":
            egg(0, y + 0.143, 0, 0.178, 0.036, 0.165, K)
            sweep(
                [
                    (-0.048 * u * u, y + 0.14 + 0.34 * u, 0.159 * (1.0 - u) + 0.006)
                    for u in (j / 12 for j in range(13))
                ],
                K,
            )
            egg(-0.048, y + 0.48, 0, 0.043, 0.043, 0.043, W)
        if k == "clown_dog":
            for j in range(4):
                egg(-0.106 + j * 0.064, y + 0.324, 0, 0.047, 0.11, 0.069, K, j * 0.34)
            egg(0, 0.75, 0, 0.244, 0.397, 0.208, W)
            egg(-0.11, 0.74, 0.174, 0.081, 0.105, 0.043, K)
            egg(0.103, 0.545, 0.172, 0.052, 0.06, 0.032, K)
            egg(0.168, y + 0.185, 0.197, 0.089, 0.096, 0.061, K)
        if k == "poodle":
            egg(0, y + 0.206, -0.066, 0.398, 0.218, 0.337, K)
            for j in range(11):
                t = (j - 5) * 0.308
                egg(
                    0.365 * sin(t),
                    y + 0.109 + 0.294 * cos(t),
                    0.134,
                    0.084,
                    0.081,
                    0.119,
                    K,
                )
            for s in [-1, 1]:
                egg(0.178 * s, y - 0.127, 0.201, 0.145, 0.107, 0.099, W)
            for j in range(3):
                egg(-0.17 + j * 0.154, y + 0.265, 0.258, 0.086, 0.091, 0.071, K)
        if k == "strip_cat":
            for s in [-1, 1]:
                for j in range(3):
                    rod(
                        0.19 * s,
                        y - 0.07,
                        0.53 * s,
                        y - 0.13 + j * 0.07,
                        0.008,
                        K,
                        0.268,
                    )
        if k == "strip_cat":
            for j in range(9):
                u = 0.55 + j * 0.055
                rod(-0.069, u, 0.065, u + 0.085, 0.005, W, 0.191 + 0.011 * sin(j))
    group = 1.0
    x = body + 0.241

    def oval(h, a, b, t=W):
        egg(x, h, 0.16, a, b, min(a, b) * 0.68, t)

    if k == "brick_mouse":
        if study:
            x, h, d = poses[i][drawing][1]
            h += 0.103
            d += 0.083
        else:
            h, d = 0.936, 0.144
        block(x, h, d, 0.124, 0.081, 0.079, G)
        for j in range(4):
            rod(
                x - 0.06 + 0.032 * j,
                h - 0.068,
                x - 0.033 + 0.032 * j,
                h - 0.029,
                0.006,
                K,
                d + 0.081,
            )
    elif (
        study
        or i >= 11
        or k
        in [
            "mouse",
            "cat",
            "clown",
            "frog",
            "dresser",
            "strip_cat",
            "dinosaur",
        ]
    ):
        pass
    elif is_a("poodle dog doctor plate"):
        if k == "poodle":
            x = 0.505
            oval(0.87, 0.096, 0.016, G)
            rod(x, 0.88, x, 0.989, 0.014, G, 0.16)
            egg(x, 1.033, 0.16, 0.077, 0.058, 0.077, S, 0, -0.64)
            oval(1.081, 0.089, 0.012, K)
        else:
            for j in range(3 if k == "dog" else 1):
                oval(0.884 + j * 0.042, 0.181, 0.023, G)
                oval(0.897 + j * 0.042, 0.174, 0.014, W)
    elif k == "rabbit":
        x = 0.553
        block(x, 0.83, 0.122, 0.097, 0.125, 0.011, W)
        for j in range(3):
            egg(x - 0.064 + j * 0.061, 0.921, 0.136, 0.012, 0.012, 0.004, K)
        for sign in (-1, 1):
            rod(x - 0.131, 0.835 + sign * 0.036, x + 0.073, 0.838, 0.022, G, 0.155)
        egg(x + 0.052, 0.838, 0.173, 0.026, 0.026, 0.009, W)
    elif k == "clown_dog":
        rod(x - 0.085, 0.764, x + 0.121, 0.928, 0.032, G, 0.134)
        for j in range(6):
            rod(
                x + 0.068 + 0.022 * j,
                0.894 - 0.019 * j,
                x + 0.145 + 0.022 * j,
                0.996 - 0.019 * j,
                0.016,
                K,
                0.134,
            )
    if is_a("mouse rabbit dog frog poodle"):
        # Lengthen the shins below the costume without scaling the shoes.
        for j, (xx, dd, hh) in enumerate(v):
            amount = 0.169 if k == "poodle" else 0.12
            v[j] = (xx, dd, hh + amount * max(0, min(1, (hh - 0.15) / 0.23)))
    if study:
        k += str(drawing)
    mesh = bpy.data.meshes.new(k)
    mesh.from_pydata(v, [], f)
    # Parametric surfaces wind inward at the crown.
    for p in mesh.polygons:
        p.use_smooth = True

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new(name="Ink", type="FLOAT_COLOR", domain="POINT")
    for item, c in zip(col.data, colors):
        item.color = c
    ob = bpy.data.objects.new("toon_" + k, mesh)
    bpy.context.collection.objects.link(ob)
    ob.location = ((i % 8 - 3.5) * 2.1, 0, (3 - i // 8) * 2.43)
    if i == 6:
        ob.scale = (0.4,) * 3
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(
    filepath=str(out / ("studies.blend" if study else "quarter.blend"))
)
bpy.ops.export_scene.gltf(
    filepath=str(out / ("studies.glb" if study else "quarter.glb")),
    export_vertex_color="ACTIVE",
    export_all_vertex_colors=True,
    export_materials="NONE",
)
