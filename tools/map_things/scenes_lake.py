from scenes import *

ICEBLUE = '9fd6ff'
DIRS = [i * 45 + 12 for i in range(8)]


def sky_light(s, k=1.0):
    s.light((2.2, 3.4, 3.2), 'cfe2ff', 1.7 * k, 7.5); s.light((-2.6, 2.6, 1.6), 'a9c8ff', 1.2 * k, 6.0)


def rig(b, block_m, star=None, slip=False, light=1.0):
    feet = tripod(b)
    chain(b, (0, 4.40, 0), (0, 3.42, 0), 0.07)
    if not slip:
        tongs(b, (0, 3.42, 0), pt(block_m, (-0.6, 0.35, 0)), pt(block_m, (0.6, 0.35, 0)))
    else:
        g = pt(block_m, (-0.6, 0.45, 0)); top = V([0, 3.42, 0]); piv = top + V([0, -0.32, 0])
        chain(b, top, piv, 0.06); b.box(piv, (0.13, 0.13, 0.16), '2e303b', metal=0.7, rough=0.4)
        k = V([g[0] - 0.22, (piv[1] + g[1]) / 2 + 0.12, 0]); b.bar(piv, k, 0.085, '3b3e4a', metal=0.7, rough=0.4); b.bar(k, g + V([-0.14, 0, 0]), 0.085, '3b3e4a', metal=0.7, rough=0.4); b.bar(g + V([-0.18, 0, 0]), g + V([0.05, -0.02, 0]), 0.06, '5a5e6c', metal=0.7)
        b.bar(piv, (0.62, 2.72, 0.10), 0.085, '3b3e4a', metal=0.7, rough=0.4); b.bar((0.62, 2.72, 0.10), (1.02, 2.22, 0.2), 0.085, '3b3e4a', metal=0.7, rough=0.4); b.bar((1.02, 2.22, 0.2), (0.84, 2.16, 0.18), 0.06, '5a5e6c', metal=0.7)
    ice_block(b, block_m, star, light)
    b.bar((-0.55, 0, -1.30), (-0.55, 2.1, -1.30), 0.07, TIMBER); b.bar((-0.55, 2.05, -1.30), (-0.18, 2.05, -1.30), 0.06, TIMBER)
    lantern(b, (-0.18, 1.70, -1.28), 1.3, 7.0)


@shot
def lake_1():
    s = Shot('lake_1', 'lake', (1.75, 1.05, 6.2), (1.15, 1.98, 0), 46, players=4)
    b = s.b; rig(b, T((0, 1.47, 0), ry(8)))
    dan = flying((1.95, 1.66, 0.15), (0, 1.5, 0), 82, 6); maya = casting((3.75, 0, 0.75), (0, 0, 0), (2.0, 1.6, 0.2))
    s.men = [dan, maya, None, None]; flight_lines(b, dan, (1, 0.03, 0.08), 7, (0.3, 0.7), gap=0.95)
    s.light((-0.18, 1.75, -1.1), 'ffc27a', 4.5, 4.5); sky_light(s); return s


@shot
def lake_2():
    s = Shot('lake_2', 'lake', (0.95, 1.05, 5.3), (0.66, 1.50, 0), 46, players=4)
    b = s.b; m = T((-0.05, 1.72, 0.0), rz(-17) @ rx(3) @ ry(6)); rig(b, m, star=(0.05, 0.12, 0.56), slip=True, light=1.5)
    dan = Man((0.80, 0.30, 1.05), 20, -24)
    dan.leg('R', (-0.35, 0.10, 1), (-0.2, -0.55, 1)); dan.leg('L', (0.4, 0.42, 1), (0.25, -0.95, 0.7)); dan.arm('R', (-0.7, -0.8, 0.1), (-0.5, -0.9, 0.35)); dan.arm('L', (0.7, -0.8, 0.0), (0.4, -0.95, 0.3))
    dan.head(-4, 14, 12); dan.say(mood=1)
    maya = stand((2.55, 0, 0.35), (0, 0, 0), lean=-7, stride=-0.12); maya.look((0.2, 2.2, 0.3)); maya.arm('R', (-0.6, -0.7, 0.1), (-0.5, -0.5, 0.6)); maya.arm('L', (0.6, -0.7, 0.1), (0.5, -0.4, 0.6)); maya.say(face=['eyes_wide'], talk=1)
    s.men = [dan, maya, None, None]
    b.drops(V([0.45, 0.35, 0.5]) + b.rng.normal(size=(70, 3)) * V([0.65, 0.35, 0.22]), b.rng.uniform(0.02, 0.07, (70, 1)) * np.ones(3), 'e8f7ff', glow=0.35, group='solid_nosh')
    s.light((-0.18, 1.75, -1.1), 'ffc27a', 6.0, 4.5); s.light((0.1, 1.5, 0.9), 'e6f6ff', 1.6, 2.6); sky_light(s, 0.9); return s


def fallen_block(b, m):
    ice_block(b, m, (0.05, 0.05, 0.4), 1.0)


def star_of_slabs(b, reach, high=1.12, pour=True, seed=0, skip=(), lines=True):
    """The slabs along the eight fixed ways: from the middle outward, a gap of open water beside each."""
    rng = np.random.default_rng(seed)
    for i, d in enumerate(DIRS):
        u = V([math.cos(math.radians(d)), 0, math.sin(math.radians(d))]); n = V([-u[2], 0, u[0]])
        for k in range(3):
            r = 1.95 + 1.45 * k
            if (i, k) in skip:
                continue
            up = np.clip((reach - r) / 1.2, 0, 1)
            if up <= 0:
                continue
            h = high * (1.0 - 0.10 * k) * (0.45 + 0.55 * up); w = 1.42 - 0.12 * k + rng.uniform(-0.1, 0.1)
            side = 1 if (i + k) % 2 else -1
            foot = u * r + n * side * 0.10
            face = math.degrees(math.atan2(n[0] * side, n[2] * side))
            slab(b, foot, face + rng.uniform(-14, 14), rng.uniform(16, 30) + (1 - up) * 40, w, h, 0.22, pour, seed=i * 7 + k)
            c = foot + n * side * 0.42                                         # where it lay: black water
            for q in range(12):
                b.box((c[0] + rng.uniform(-0.5, 0.5) * 0.9 * abs(u[0]) + rng.uniform(-.2, .2), 0.008, c[2] + rng.uniform(-0.5, 0.5) * 0.9 * abs(u[2]) + rng.uniform(-.2, .2)), (0.5, 0.014, 0.42), '0f2c44', R=ry(-d), group='solid_nosh', rough=0.04, metal=0.4, edge=0)
        if lines:
            crack_line(b, (u[0] * 0.7, u[2] * 0.7), (u[0] * 7.4, u[2] * 7.4), 0.13, seed=i, glow=1.3)


@shot
def lake_3():
    s = Shot('lake_3', 'lake', (3.7, 4.6, 8.6), (0.35, 0.55, 0.1), 46, players=4)
    b = s.b; tripod(b, [V([1.9, 0, 0.7]), V([-1.8, 0, 0.55]), V([0.2, 0, -2.1])], (0.1, 4.3, 0.1)); chain(b, (0.1, 4.3, 0.1), (0.12, 2.6, 0.1), 0.07)
    fallen_block(b, T((0.05, 0.60, 0.0), rz(-9) @ rx(7) @ ry(20)))
    star_of_slabs(b, 4.4, 1.12)
    P = b.rng.normal(size=(150, 3)) * V([0.7, 0.25, 0.7]); P[:, 1] = np.abs(P[:, 1]); q = np.hypot(P[:, 0], P[:, 2]); b.drops(P[q > 0.75], 0.05, 'f0faff', glow=0.3, group='solid_nosh')
    dust(b, (0, 0.1, 0), (1.5, 0.25, 1.5), 60, 'e4f2fb', 0.10, (0.15, 0.45), glow=0.1)
    def u(d, r): return (math.cos(math.radians(d)) * r, 0, math.sin(math.radians(d)) * r)
    maya = stand(u(35, 4.2), (0, 0, 0), lean=-6); maya.arm('R', (-0.9, -0.35, 0.2), (-0.8, 0.1, 0.4)); maya.arm('L', (0.9, -0.35, 0.2), (0.8, 0.1, 0.4)); maya.look((0.5, 0.8, 0.6)); maya.say(face=['eyes_wide'])
    dan = Man((0, 0, 0), 0).move((0, 0, 0)); p = u(80, 2.35); dan = sitting(p, (p[0] * 3, 0, p[2] * 3), lean=-12); dan.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); dan.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1)); dan.say(face=['eyes_wide'], talk=2)
    w3 = stand(u(169, 4.4), (0, 0, 0)); w3.look((-1, 0.8, 0.4)); w3.arm('L', (0.9, -0.2, 0.2), (0.8, 0.3, 0.3)); w4 = stand(u(-10, 4.9), (0, 0, 0), lean=-5); w4.look((1, 0.7, 0))
    s.men = [dan, maya, w3, w4]
    s.light((0.5, 3.2, 1.5), 'dff0ff', 2.4, 7.5); s.light((-3, 3, -3), 'a9c8ff', 2.4, 8); s.light((0, 0.5, 0), '7fd0ff', 2.0, 3.0); return s


@shot
def lake_4():
    s = Shot('lake_4', 'lake', (3.25, 0.95, 6.35), (0.75, 0.98, 0.6), 48, players=4)
    b = s.b
    for p, q in (((-1.7, 0.1, 0.5), (0.9, 1.25, -0.6)), ((1.9, 0.12, -0.9), (-1.0, 1.05, 0.2)), ((0.1, 0.1, -2.1), (0.2, 1.5, 0.9))):
        timber(b, p, q); snow_on(b, p, q)
    fallen_block(b, T((-0.1, 0.45, -0.1), rz(-24) @ rx(12) @ ry(20)))
    star_of_slabs(b, 9, 1.12, pour=False, skip=((1, 0), (1, 1), (1, 2)))
    a, c = V([1.0, 0.9]), V([2.05, 3.2])                                      # the piece slid here
    d = (c - a) / np.linalg.norm(c - a)
    for k in range(16):
        q = a + (c - a) * k / 16; b.box((q[0], 0.012, q[1]), (0.5 - 0.02 * (k % 3), 0.012, 0.20), 'dff2fb', R=ry(-24), group='solid_nosh', glow=0.12, edge=0, rough=0.15)
    m = T((2.15, 0.28, 3.42), ry(34) @ rx(-7)) @ np.diag([0.46, 0.36, 0.36, 1])
    ice_block(b, m, (0.0, 0.05, 0.5), 2.2)
    maya = stand((2.95, 0, 2.85), (2.15, 0, 3.5), lean=11); maya.look((2.15, 0.25, 3.5)); maya.arm('R', (-0.2, -0.95, 0.2), (0.1, -0.7, 0.7)); maya.arm('L', (0.3, -0.95, 0.1), (0.1, -0.8, 0.5))
    dan = stand((-0.75, 0, 2.0), (1.4, 0, 3.2), lean=8); dan.look((2.0, 0.5, 3.2)); dan.arm('L', (0.3, -0.9, 0.3), (-0.35, 0.65, 0.75)); dan.say(wand='none')
    s.men = [dan, maya, None, None]
    s.light((2.15, 0.6, 3.9), 'bdeaff', 2.6, 2.4); s.light((-2.5, 3.0, -2.5), 'bcd4ff', 3.4, 8); s.light((2.6, 3, 5), 'cfe2ff', 1.8, 6); return s
