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
    if k == "dinosaur":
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
        if obj:
            if k == "tram":
                egg(0, 1.177, 0, 0.57, 0.067, 0.29, K)
                for j in range(4):
                    egg((j - 1.5) * 0.223, 0.371, 0, 0.084, 0.084, 0.26, K)
                rod(0, 1.18, 0.444, 1.564, 0.018)
                rod(0.36, 1.57, 0.565, 1.57, 0.024)
            if k in ["piano", "tram"]:
                block(0, 0.746, 0, 0.51, 0.37, 0.235, G)
                for j in range(9):
                    block(
                        (j - 4) * 0.105,
                        0.65 if k == "piano" else 0.88,
                        0.249,
                        0.047,
                        0.111,
                        0.025,
                        W,
                    )
                    if k == "piano" and j % 3:
                        block(
                            (j - 4) * 0.105 - 0.045, 0.718, 0.28, 0.019, 0.06, 0.019, K
                        )
            if k == "bath":
                egg(0, 0.61, 0, 0.571, 0.225, 0.34, W)
                egg(0, 0.78, 0, 0.62, 0.061, 0.37, S)
                rod(-0.41, 0.78, -0.45, 1.08, 0.044, G)
                rod(-0.45, 1.08, -0.32, 1.08, 0.044, G)
            y, b, a = (
                (0.93, 0.13, 0.16)
                if k in ["tram", "piano"]
                else (0.82, 0.39, 0.39) if k != "bath" else (0.62, 0.134, 0.15)
            )
        else:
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
                    hose(
                        (-0.09, 0.48), (-0.85, 0.217), (-0.601, 0.737), 0.059, K, -0.092
                    )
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
        if k == "bath":
            for s in [-1, 1]:
                hose((s * 0.44, 0.58), (s * 0.56, 0.09), (s * 0.396, 0.072), 0.074, G)
                egg(s * 0.397, 0.078, 0, 0.117, 0.078, 0.103, K)
        if k == "clock":
            for j in range(12):
                egg(
                    0.308 * cos(j * pi / 6),
                    y + 0.308 * sin(j * pi / 6),
                    0.222,
                    0.019,
                    0.039,
                    0.022,
                    K,
                    j * pi / 6,
                )
        for s in [-1, 1]:
            if k == "tiger":
                for j in range(3):
                    egg(
                        0.22 * s,
                        y + 0.12 - j * 0.087,
                        0.181,
                        0.068,
                        0.019,
                        0.035,
                        K,
                        s * 0.32,
                    )
            Y = y + b * (0.89 if k == "frog" else 0.19)
            if i < 11:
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
                continue
            egg(
                s * a * 0.305,
                Y,
                z + a * 0.83,
                a * (0.285 if k == "poodle" else 0.348),
                b * (0.667 if k == "frog" else 0.45),
                0.055,
                W,
            )
            egg(
                s * a * 0.305 + 0.01,
                Y,
                z + a * 0.83 + 0.053,
                a * (0.066 if k == "strip_cat" else 0.17 if k == "mouse" else 0.129),
                b * (0.11 if k == "strip_cat" else 0.28),
                0.021,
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
        elif animal and k not in ["frog", "bird", "poodle"]:
            depth = 0.181 if is_a("mouse rabbit dog") else 0.112
            egg(
                0, y - 0.093, a * 0.817, 0.244 if k == "cat" else 0.192, 0.128, depth, W
            )
            egg(
                0,
                y - 0.047,
                a * 0.817 + depth,
                0.092 if k == "dog" else 0.062,
                0.054,
                0.062,
                K,
            )
        elif k == "poodle":
            egg(0, y - 0.06, 0.38, 0.049, 0.03, 0.03, K)
            smile(y - 0.151, 0.34, 0.085, 0.044, 0.032, 0.014)
        elif not obj and k != "frog":
            egg(0, y - 0.025, a * 0.924, 0.045, 0.046, 0.095, G if k != "clown" else K)
        if is_a("doctor constable captain"):
            for s in [-1, 1]:
                egg(s * 0.076, y - 0.087, 0.24, 0.091, 0.039, 0.047, K, -s * 0.24)
        if i >= 11 and not is_a("bones piano"):
            stroke(
                [
                    (-a * 0.32, y - b * 0.39),
                    (0, y - b * 0.49),
                    (a * 0.32, y - b * 0.34),
                ],
                0.012,
                K,
                z + (a * 0.817 + 0.08 if animal and k != "frog" else a * 0.85),
            )
        if is_a("silver_shoes dancer dresser"):
            egg(0, y + 0.167, 0, 0.26, 0.136, 0.22, K)
            for s in [-1, 1]:
                egg(s * 0.211, y - 0.02, 0, 0.069, 0.194, 0.13, K)
            if k == "dresser":
                egg(-0.166, y + 0.292, 0, 0.114, 0.109, 0.106)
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
        if is_a("captain doctor sleuth tin straw sailor mime constable"):
            tone = W if k == "sailor" else G if k in ["tin", "straw", "sleuth"] else K
            egg(0, y + 0.204, 0, 0.314, 0.041, 0.291, tone)
            egg(
                0,
                y + 0.297,
                0,
                0.214,
                0.131,
                0.209,
                tone,
                0.19 if k == "mime" else 0,
                0.8 if k == "tin" else 0,
            )
            if k == "tin":
                rod(0, y + 0.35, 0, y + 0.55, 0.043, G)
            if k == "constable":
                egg(0, y + 0.293, 0.198, 0.046, 0.061, 0.023, W)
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
        if k == "bird":
            for j in range(3):
                egg(0.068 * j, y + 0.328, 0, 0.055, 0.145, 0.06, G, j * 0.391)
        if k == "goat":
            for s in [-1, 1]:
                hose(
                    (s * 0.148, y + 0.17),
                    (s * 0.33, y + 0.495),
                    (s * 0.166, y + 0.565),
                    0.046,
                    G,
                )
            egg(0, y - 0.277, 0.166, 0.094, 0.224, 0.077, W, 0, -0.59)
        if k == "constable":
            block(0, 0.538, 0.179, 0.349, 0.041, 0.065, G)
            block(0, 0.538, 0.263, 0.072, 0.049, 0.012, W)
            for j in range(3):
                egg(0.058, 0.693 + 0.11 * j, 0.218, 0.031, 0.031, 0.016, W)
            for j in range(5):
                rod(
                    -0.17,
                    0.856,
                    -0.17 + 0.078 * sin(j * 2 * pi / 5),
                    0.856 + 0.078 * cos(j * 2 * pi / 5),
                    0.023,
                    W,
                    0.211,
                )
        if k == "captain":
            rod(-0.226, 0.987, 0, 0.684, 0.043, W, 0.229)
            rod(0.226, 0.987, 0, 0.684, 0.043, W, 0.229)
            egg(0, y + 0.237, 0, 0.317, 0.151, 0.26, W)
        if k == "sailor":
            egg(0, 1.176, 0.113, 0.226, 0.122, 0.19, W)
            for s in [-1, 1]:
                rod(s * 0.223, 1.034, 0, 0.861, 0.027, K, 0.222)
                egg(s * 0.168, 0.371, 0.052, 0.162, 0.134, 0.162, K)
            egg(0.12, y + 0.054, 0.27, 0.091, 0.06, 0.011, W)
            rod(0.067, y + 0.056, 0.167, y + 0.07, 0.013, K, 0.286)
            egg(0, y - 0.013, 0.306, 0.105, 0.066, 0.093, W)
        if k == "tin":
            for j in range(5):
                egg(-0.096, 0.57 + 0.098 * j, 0.193, 0.022, 0.022, 0.019, K)
            rod(0, 1.502, 0.054, 1.81, 0.043, K)
        if k == "straw":
            for s in [-1, 1]:
                for j in range(5):
                    rod(
                        0.17 * s,
                        y + 0.11 + j * 0.018,
                        (0.27 + j * 0.03) * s,
                        y + 0.03 + j * 0.032,
                        0.018,
                        K,
                        0.074,
                    )
        if k == "sleuth":
            egg(0, 0.876, 0, 0.297, 0.273, 0.217, G, 0, 0.58)
            egg(0, y - 0.01, 0.187, 0.044, 0.072, 0.13, W)
        if k == "bones":
            for s in [-1, 1]:
                egg(0.08 * s, y + 0.034, 0.235, 0.063, 0.085, 0.03, K)
            for j in range(5):
                block((j - 2) * 0.039, y - 0.144, 0.215, 0.016, 0.032, 0.031, W)
        if k == "dancer":
            egg(0, y + 0.15, 0, 0.251, 0.148, 0.234, G)
            egg(-0.213, y + 0.235, 0, 0.057, 0.216, 0.041, K, 0.454)
        if k == "strip_cat":
            for j in range(9):
                u = 0.55 + j * 0.055
                rod(-0.069, u, 0.065, u + 0.085, 0.005, W, 0.191 + 0.011 * sin(j))
        if k == "straw":
            for j in range(7):
                rod(0.21, 0.958 + j * 0.024, 0.395, 0.883 + 0.047 * j, 0.015, S)
        if k == "bird":
            egg(0, y - 0.051, 0.317, 0.11, 0.061, 0.146, G)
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
    elif study or k in [
        "mouse",
        "cat",
        "clown",
        "frog",
        "dresser",
        "strip_cat",
        "dinosaur",
    ]:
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
        if k == "doctor":
            stroke(
                [(x, 0.92), (x + 0.1, 0.65), (x - 0.06, 0.35), (0, 1.26)],
                0.014,
                K,
                0.18,
            )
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
    elif is_a("sailor straw"):
        block(x, 0.86, 0.16, 0.14, 0.037, 0.052, W)
        if k == "straw":
            for j in range(3):
                block(x + 0.04 * j, 0.91 + j * 0.037, 0.16, 0.13, 0.013, 0.062, W)
    elif is_a("bear tiger mime tin"):
        block(x, 0.96, 0.16, 0.161, 0.112, 0.092, S)
        oval(1.079, 0.181, 0.036, K)
        oval(0.846, 0.177, 0.032, K)
        if k == "tin":
            rod(x + 0.11, 1.01, x + 0.28, 1.21, 0.025, G, 0.16)
        if k == "bear":
            oval(1.123, 0.047, 0.038)
        if k == "tiger":
            stroke([(x - 0.15, 1.08), (x, 1.29), (x + 0.15, 1.08)], 0.019, K, 0.16)
    elif k == "dresser":
        for s in [-1, 1]:
            egg(x + 0.084 * s, 0.92, 0.16, 0.085, 0.066, 0.057, G)
        rod(x + 0.08, 0.93, x + 0.15, 0.58, 0.022, S, 0.16)
    elif is_a("sleuth silver_shoes"):
        rod(x, 0.8, x, 1.06, 0.028, G, 0.16)
        oval(1.16, 0.173, 0.173, K)
        egg(x, 1.16, 0.255, 0.142, 0.142, 0.034, W)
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
