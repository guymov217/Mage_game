from scenes import *
from things import _weather

SIGNS = [[0, 3.9, 1.6], [0, -3.9, 1.6]]

# ================================================================================================================ the scales

PIN = 3.05


def scales(b, turn=0.0, tilt=0.0, riders=(None, None), swing=0.0):
    """tilt: the +x arm down, degrees; turn: about the post. Gives the frames of both pans (the floor of each)."""
    M = T((0, PIN, 0), ry(turn)); B = M @ T((0, 0, 0), rz(-tilt)); post(b, PIN + 0.12); beam(b, B)
    out = []
    for sg in (1, -1):
        hook = pt(B, (sg * ARM_L, -0.08, 0)); rad = unit(V([hook[0], 0, hook[2]]))
        c = hook + V([0, -2.22, 0]) + rad * swing
        up = unit(hook - c); R = arc((0, 1, 0), up) @ ry(turn if sg > 0 else turn + 180)
        pan(b, c, hook, R); out.append(T(c, R))
    return out


def set_of_weights(b, m):
    ring = [(-0.12, -0.20), (0.33, 0.12), (-0.38, 0.22), (0.05, 0.36), (0.22, -0.38), (-0.12, 0.08), (0.30, -0.14)]
    for r, (x, z) in zip(WEIGHTS, ring):
        weight(b, m @ T((x, -0.06 + 0.16 * (math.hypot(x, z) / 0.75) ** 3, z)), r)


def lab_lights(s, k=1.0):
    s.light((1.6, 3.6, 3.2), 'ffc48a', 2.3 * k, 7.0); s.light((-2.4, 3.2, 1.8), 'ffb070', 1.6 * k, 6.0); s.light((0.5, 3.4, -2.6), 'c9b8ff', 2.2 * k, 6.0)


@shot
def alchemy_1():
    s = Shot('alchemy_1', 'alchemy_lab', (1.25, 1.35, 6.9), (1.15, 1.62, 0), 45); s.hide = SIGNS; b = s.b
    a, c = scales(b, 0, -5.5); set_of_weights(b, c)
    dan = flying((2.62, 1.42, 0.45), (1.6, 0.9, 0.0), 66, -8, arms='wide'); maya = casting((4.15, 0, 1.15), (1.7, 0, 0.1), (2.6, 1.4, 0.4))
    s.men = [dan, maya]; flight_lines(b, dan, unit(V([1, 0.30, 0.40])), 7, (0.2, 0.45), gap=0.95); lab_lights(s); return s


@shot
def alchemy_2():
    s = Shot('alchemy_2', 'alchemy_lab', (-0.55, 1.15, 5.9), (-0.45, 2.02, 0), 47); s.hide = SIGNS; b = s.b
    a, c = scales(b, 0, 16)
    dan = sitting((0, 0, 0), (0, 0, 1), floor=0.0, lean=-10, knees=0.34).turn(a @ T((0, -0.12, -0.10), ry(26)))
    dan.arm('R', (-0.8, 0.5, 0.2), (-0.5, 0.9, 0.1)); dan.arm('L', (0.8, 0.5, 0.2), (0.5, 0.9, 0.1)); dan.head(-18, -14, -4); dan.say(face=['eyes_wide'], talk=2, wand='none')
    spots = [(-1.55, 3.05, 0.35, 20), (-2.35, 3.35, 0.1, -35), (-0.85, 3.65, 0.5, 50), (-1.75, 3.95, 0.2, -60), (-2.75, 2.75, 0.4, 80), (-1.15, 4.10, 0.45, 130), (-0.42, 3.75, 0.75, 30)]
    for r, (x, y, z, an) in zip(WEIGHTS, spots):
        weight(b, T((x, y, z), rz(an) @ rx(an * 0.5)), r)
        for k in range(3):
            q = b.rng.normal(size=2) * r * 0.5; b.bar((x + q[0], y - r * 1.2, z + q[1]), (x + q[0] * 1.2 + 0.05, y - r * 1.2 - 0.25 - r, z + q[1]), 0.012, 'ffdf9e', glow=1.2, group='solid_nosh', edge=0)
    maya = stand((-2.95, 0, 0.85), (0.4, 0, 1.6), lean=-9); maya.look((-1.4, 4.3, 0.9)); maya.arm('R', (-0.35, -0.9, 0.25), (-0.2, -0.75, 0.6)); maya.arm('L', (0.4, -0.85, 0.3), (0.25, -0.5, 0.8)); maya.say(face=['eyes_wide'], talk=1)
    s.men = [dan, maya]; lab_lights(s); s.light((-1.6, 2.6, 1.6), 'ffd39a', 1.6, 3.6); return s


def shadow_disc(b, x, z, r):
    n = 26
    for i in range(-n, n + 1):
        w = math.sqrt(max(0, 1 - (i / n) ** 2)) * r
        if w > 0.01:
            b.box((x, 0.014, z + i / n * r), (2 * w, 0.006, r / n * 1.05), '05050a', group='clear_shadow', a=0.72, edge=0, rough=1)


@shot
def alchemy_3():
    s = Shot('alchemy_3', 'alchemy_lab', (1.75, 1.95, 6.1), (0.55, 1.22, 0.35), 47); s.hide = SIGNS; b = s.b
    a, c = scales(b, 198, 11, swing=0.42)
    m = a @ T((0, -0.12, 0.0), ry(-90))
    dan = sitting((0, 0, 0), (0, 0, 1), floor=0.0, lean=2, knees=0.30).turn(m); dan.arm('R', (-0.7, -0.35, 0.3), (-0.35, 0.8, 0.3)); dan.arm('L', (0.7, -0.35, 0.3), (0.35, 0.8, 0.3)); dan.head(38, -4, 0); dan.say(face=['eyes_wide'], talk=1, wand='none')
    maya = stand((1.35, 0, 1.55), (0.6, 0, 6), lean=-6, wide=0.2); maya.look((1.7, 0.9, 4)); maya.arm('R', (-0.7, -0.4, 0.2), (-0.5, 0.75, 0.3)); maya.arm('L', (0.7, -0.4, 0.2), (0.5, 0.75, 0.3)); maya.look((2.7, 1.0, 3.2)); maya.say(face=['eyes_wide'], talk=2)
    s.men = [dan, maya]
    weight(b, T((2.35, -0.10, 2.0), rz(7)), WEIGHTS[0])
    for i in range(11):
        an = i / 11 * 6.28; crack_line(b, (2.35 + math.cos(an) * 0.25, 2.0 + math.sin(an) * 0.25), (2.35 + math.cos(an) * 0.6, 2.0 + math.sin(an) * 0.6), 0.03, i, glow=0, col='17161c')
    b.drops(V([2.35, 0.12, 2.0]) + b.rng.normal(size=(60, 3)) * V([0.33, 0.13, 0.33]), b.rng.uniform(0.025, 0.08, (60, 1)) * V([1, 0.7, 1]), '5d5664')
    for (x, z), r, y in zip([(0.40, 2.55), (-0.45, 2.15), (0.55, 3.15), (1.45, 2.75), (-0.35, 2.95), (1.0, 3.35)], WEIGHTS[1:], [1.55, 2.35, 2.9, 3.3, 3.6, 3.9]):
        shadow_disc(b, x, z, r * 1.25)
        if y < 3.0:
            weight(b, T((x, y, z), rz(20 * x) @ rx(15)), r)
    for q in range(26):                                                       # how it came round
        an = math.radians(18 + q * 5.5); r = ARM_L + b.rng.uniform(-0.5, 0.75); y = 0.8 + b.rng.uniform(-0.2, 0.9)
        p = V([-math.cos(an) * r, y, -math.sin(an) * r]); p2 = V([-math.cos(an + 0.16) * r, y, -math.sin(an + 0.16) * r]); b.bar(p, p2, 0.012, 'ffe0a8', glow=0.8, group='solid_nosh', edge=0)
    lab_lights(s); return s


@shot
def alchemy_4():
    s = Shot('alchemy_4', 'alchemy_lab', (0.15, 1.35, 5.9), (0.05, 0.72, 0.5), 44); s.hide = SIGNS; b = s.b
    turned(b, None, (lambda y: 0.44 if y < 0.10 else 0.33 if y < 0.18 else 0.22 if y < 0.26 else 0.085, 0, 1.25, 0.46), 0.04, '3a3d49', metal=0.45, rough=0.5)
    beam(b, T((-0.35, 0.66, 0.55), ry(14) @ rz(-17) @ rx(78)))
    m = T((1.60, 0.30, 1.40), rz(-5) @ rx(20)); pan(b, (1.60, 0.30, 1.40), None, rz(-5) @ rx(20), chains=False); weight(b, m @ T((0.0, -0.07, 0.0), rx(-20)), 0.075); s.light((1.7, 1.3, 2.3), 'ffe0a8', 1.6, 1.8)
    pan(b, (-1.65, 0.42, -0.55), None, rz(52) @ rx(12), chains=False)
    rng = np.random.default_rng(3)
    for p0, p1 in (((1.0, 0.03, 1.0), (0.3, 0.03, 1.75)), ((2.1, 0.03, 1.1), (2.45, 0.03, 0.5)), ((-1.3, 0.03, 0.1), (-0.8, 0.03, 0.9))):
        p = V(p0)
        for k in range(9):
            q = p + (V(p1) - V(p0)) / 9 + V([rng.uniform(-.05, .05), 0, rng.uniform(-.05, .05)]); chain(b, p, q, 0.05, 'a87a45', 0.1); p = q
    xs = [-1.75, -1.15, -0.66, -0.26, 0.07, 0.34]
    for r, x, sink in zip(WEIGHTS, xs, (0.62, 0.5, 0.42, 0.36, 0.3, 0.2)):
        z = 2.05; weight(b, T((x, -r * 2 * sink, z), rz(rng.uniform(-9, 9))), r)
        for i in range(9):
            an = i / 9 * 6.28; crack_line(b, (x + math.cos(an) * r, z + math.sin(an) * r), (x + math.cos(an) * r * 1.9, z + math.sin(an) * r * 1.9), 0.022, i, glow=0, col='131218', branch=False)
        P = V([x, 0.03, z]) + rng.normal(size=(int(90 * r) + 4, 3)) * V([r * 1.0, 0.02, r * 1.0]); P[:, 1] = np.abs(P[:, 1]); P = P[np.hypot(P[:, 0] - x, P[:, 2] - z) > r * 1.05]; b.drops(P, rng.uniform(0.02, 0.06, (len(P), 1)) * np.ones(3), '5d5664')
    dan = stand((1.95, 0, 0.35), (1.4, 0, 2.5), lean=14); dan.look((1.62, 1.0, 1.75)); dan.arm('R', (-0.2, -0.95, 0.3), (0.15, -0.6, 0.8)); dan.arm('L', (0.35, -0.9, 0.0), (0.1, -0.95, 0.3)); dan.say(wand='none')
    maya = sitting((0.72, 0, 0.10), (0.6, 0, 3), lean=-10); maya.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); maya.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1)); maya.look((1.5, 0.3, 1.5))
    s.men = [dan, maya]; lab_lights(s); return s


# ================================================================================================================ the cactus

SUN = 'ffdca8'


def glass_lights(s, k=1.0):
    s.light((2.0, 3.6, 3.4), SUN, 2.2 * k, 7.5); s.light((-2.6, 3.0, 1.8), 'bfe6d8', 1.5 * k, 6.5); s.light((0.6, 3.8, -2.8), 'ffe9c4', 2.4 * k, 6.5)


def prickles(b, man, parts, n=34, front=True, seed=1, back=False):
    """Needles standing in him: base at his robe, straight out."""
    rng = np.random.default_rng(seed)
    for i in range(n):
        k = parts[i % len(parts)]; h = V(PARTS[k]['dims'], float) * 0.055 / 2; m = man.xf(k); sg = -1 if back else 1
        if k == 'head' or rng.random() < 0.72:
            p = V([rng.uniform(-0.8, 0.8) * h[0], rng.uniform(-0.85, 0.85) * h[1], sg * h[2] * (1.0 if k != 'head' else 1.05)]); d = V([rng.normal() * 0.25, rng.normal() * 0.25, sg])
        else:
            sx = rng.choice([-1, 1]); p = V([sx * h[0], rng.uniform(-0.8, 0.8) * h[1], rng.uniform(-0.2, 0.8) * h[2] * sg]); d = V([sx, rng.normal() * 0.25, 0.4 * sg])
        a = pt(m, p); z = a + m[:3, :3] @ unit(d) * rng.uniform(0.13, 0.20); b.bar(a, z, 0.014, SPINE, glow=0.12, edge=0)


def hug(bend, y=1.16, r=0.36):
    """He sticks to it chest first, arms and legs round it, on its +x side."""
    d = Man((r + 0.13, y, -0.10), -72, 0)
    d.arm('R', (-0.75, 0.35, 0.65), (0.15, 0.35, 1)); d.arm('L', (0.80, -0.45, 0.62), (0.05, -0.12, 1))
    d.leg('R', (-0.55, -0.85, 0.30), (0.05, -1, -0.25)); d.leg('L', (0.55, -0.7, 0.40), (0.10, -1, -0.35)); d.head(66, -10, 0)
    f = bend.at(y); return d.turn(f @ T((0, -y, 0)))


@shot
def greenhouse_1():
    s = Shot('greenhouse_1', 'greenhouse', (1.45, 1.35, 6.8), (1.25, 2.05, 0), 45); s.hide = SIGNS; b = s.b
    B = Bend(0); tub(b); cactus(b, B)
    dan = flying((1.95, 1.36, 0.05), (0, 1.3, 0), 80, 5, arms='wide'); maya = casting((3.95, 0, 0.10), (0, 0, 0), (2.0, 1.35, 0)); maya.head(30, -2, 0)
    s.men = [dan, maya]; flight_lines(b, dan, (1, 0.02, 0), 7, (0.25, 0.6), gap=0.95); glass_lights(s); return s


@shot
def greenhouse_2():
    s = Shot('greenhouse_2', 'greenhouse', (0.40, 1.25, 5.6), (0.22, 1.50, 0), 46); s.hide = SIGNS; b = s.b
    B = Bend(62, (-1, 0, 0), tilt=11, edge=0.42); tub(b, B.m); cactus(b, B)
    dan = hug(B); dan.say(face=['eyes_wide'], talk=1, wand='none', hat=hat_at((1.15, 0.12, 0.75), rz(14) @ ry(50)))
    maya = stand((2.15, 0, 0.75), (0, 0, 0), lean=-3); maya.look((-0.6, 1.9, 0)); maya.arm('R', (-0.25, -0.9, 0.35), (-0.1, -0.5, 0.85)); maya.arm('L', (0.3, -0.95, 0), (0.1, -0.95, 0.25)); maya.say(face=['eyes_wide'])
    s.men = [dan, maya]
    b.drops(V([-0.3, 0.03, 0.3]) + b.rng.normal(size=(40, 3)) * V([0.6, 0.0, 0.5]), b.rng.uniform(0.02, 0.06, (40, 1)) * np.ones(3), '4a3527')
    glass_lights(s); return s


def rounds(b, spots, seed=4):
    """Thick wet rounds of it: green rind, pale flesh."""
    rng = np.random.default_rng(seed)
    for at, R, h, r in spots:
        v = Vol((-r - 0.05, 0, -r - 0.05), (r + 0.05, h, r + 0.05), 0.05); q = np.hypot(v.x, v.z); ribs = np.abs(np.sin(np.arctan2(v.z, v.x) * 6)); e = r * (0.86 + 0.14 * ribs)
        v.put(q < e, GREEN); v.paint((q < e) & (ribs < 0.42), GREEN_D); v.paint((q < e) & (ribs > 0.93), GREEN_L)
        face = (v.y < 0.05) | (v.y > h - 0.05)
        v.paint((q < e - 0.06) & face, 'cfe39a', rough=0.15); v.paint((q < 0.12) & face, 'a9c96e', rough=0.15); v.paint((np.abs(q - 0.2) < 0.03) & face & (np.sin(np.arctan2(v.z, v.x) * 9) > 0.5), 'eef5c4', rough=0.15)
        m = T(at, R); v.out(b, m)
        for i in range(12):
            a = (i + 0.5) / 12 * 6.28
            for y in np.arange(0.08, h, 0.16):
                p = V([math.cos(a) * r, y, math.sin(a) * r]); d = V([math.cos(a), rng.normal() * 0.3, math.sin(a)]); b.bar(pt(m, p), pt(m, p + d * 0.13), 0.012, SPINE, edge=0)


@shot
def greenhouse_3():
    s = Shot('greenhouse_3', 'greenhouse', (0.85, 1.25, 5.7), (0.62, 1.48, 0), 46); s.hide = SIGNS; b = s.b
    B = Bend(-34, (-1, 0, 0)); B = Bend(46, (-1, 0, 0), tilt=4); tub(b, B.m); cactus(b, B, cut=2.15, only='foot', flower=False)
    m = T((-0.62, -0.28, 0.05)) @ about(pt(B.at(2.15), (0, 0, 0)), rz(50)); cactus(b, B, cut=2.15, only='top', m=m, flower=False)
    b.drops(V([-0.85, 2.0, 0]) + b.rng.normal(size=(80, 3)) * V([0.35, 0.35, 0.3]), b.rng.uniform(0.03, 0.09, (80, 1)) * np.ones(3), 'b9d77f', rough=0.2)
    dan = Man((1.68, 1.30, 0.40), 78, 16); dan.arm('R', (-0.32, -1, 0.02), (-0.28, -1, 0.05)); dan.arm('L', (0.32, -1, 0.02), (0.28, -1, 0.05)); dan.leg('R', (-0.42, -1, -0.05), (-0.30, -1, -0.12)); dan.leg('L', (0.42, -1, -0.15), (0.30, -1, -0.2)); dan.head(-58, -6, 0)
    prickles(b, dan, ['torso', 'thighR', 'thighL', 'upperArmL', 'upperArmR', 'shinL', 'shinR'], 60, seed=2)
    dan.say(face=['eyes_wide'], talk=3, wand='none', hat='none')
    maya = Man((2.38, 1.12, 0.42), -76, -26); maya.arm('R', (-0.95, 0.3, 0.45), (-0.8, 0.8, 0.3)); maya.arm('L', (0.95, 0.3, 0.45), (0.8, 0.8, 0.3)); maya.leg('R', (-0.25, -1, 0.25), (-0.1, -1, 0.05)); maya.leg('L', (0.25, -0.8, 0.6), (0.1, -1, 0.1)); maya.head(30, 8, 0)
    maya.say(face=['eyes_wide'], talk=3, hat=hat_at((3.05, 2.40, 0.3), rz(-50)), wand=T((3.15, 1.75, 0.7), rz(60)))
    s.men = [dan, maya]; flight_lines(b, dan, (-1, 0.0, 0), 8, (0.4, 0.9), color='fff0c8', gap=0.35)
    glass_lights(s); return s


@shot
def greenhouse_4():
    s = Shot('greenhouse_4', 'greenhouse', (0.75, 1.35, 4.6), (0.55, 0.98, 0.3), 46); s.hide = SIGNS; b = s.b
    tub(b); v = 0
    cactus(b, Bend(0), cut=0.98, only='foot', flower=False)
    rounds(b, [((-0.95, 0.36, 1.25), rx(86) @ rz(14), 0.34, 0.37), ((-1.55, 0.0, 0.55), ry(20), 0.36, 0.38), ((-1.45, 0.36, 0.50), ry(50) @ rz(4), 0.32, 0.35), ((-0.15, 0.0, 1.85), ry(10), 0.22, 0.33), ((1.55, 0.20, -0.75), rz(80), 0.5, 0.2), ((-2.2, 0.36, 1.35), rx(88) @ rz(40), 0.3, 0.36)])
    dan = stand((0.78, 0, 0.95), (0.85, 0, 5), lean=-3, wide=0.16, bend=0.0); dan.arm('R', (-0.30, -1, 0.02), (-0.26, -1, 0.05)); dan.arm('L', (0.30, -1, 0.02), (0.26, -1, 0.05)); dan.head(-6, -7, 0); dan.say(wand='none', hat='none')
    prickles(b, dan, ['torso', 'thighR', 'thighL', 'upperArmL', 'upperArmR', 'shinL', 'shinR', 'forearmL', 'forearmR'], 74, seed=2)
    bloom(b, dan.xf('head') @ T((0.0, 0.165, -0.01), rz(-7)), 1.25)
    maya = sitting((1.95, 0, 0.85), (1.35, 0, 3.4), lean=-10); maya.arm('R', (-0.5, -0.8, 0.4), (-0.2, -0.4, 0.9)); maya.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1)); maya.look((0.85, 2.0, 1.15)); prickles(b, maya, ['torso', 'thighR', 'thighL', 'upperArmR'], 38, seed=5); maya.say(wand='none', face=['eyes_wide'])
    s.men = [dan, maya]; b.drops(V([-0.4, 0.03, 1.2]) + b.rng.normal(size=(90, 3)) * V([1.1, 0.0, 0.6]), b.rng.uniform(0.02, 0.07, (90, 1)) * np.ones(3), 'a8c86a', rough=0.2)
    glass_lights(s); return s


# ================================================================================================================ the angel

MOONL = 'b8d0ff'


def grave_lights(s, back=(-0.8, 6.0, -5.5), k=1.0):
    s.light(back, MOONL, 9.0 * k, 16, to=(0.3, 1.2, 0.8), angle=36, shadow=True); s.light((2.6, 2.6, 4.0), 'ffcf9c', 1.7 * k, 7.0); s.light((-2.8, 2.4, 3.2), '9fb8f0', 1.5 * k, 7.0)


_angel = None


def angel(b, m, only=None):
    global _angel
    if _angel is None:
        _angel = angel_vol(); _weather(_angel, 21)
    _angel.out(b, m, only(_angel) if only else None)


def wing_shadow(b, yaw, L, W, k=0.62):
    """The shadow of the wings on the ground, along yaw from the tomb."""
    m = T((0, 0, 0), ry(yaw)); s = 0.09
    for z in np.arange(1.2, L, s):
        t = (z - 1.2) / (L - 1.2)
        for sg in (-1, 1):
            for x in np.arange(0, W, s):
                u = x / W; top = 0.60 + 0.38 * math.sin(min(1, u) * PI * 0.62); low = top - (0.55 * (0.62 + 0.38 * math.sin(min(1, u) * PI * 0.85 + 0.35))) - 0.03 * (int(u * 11) % 2)
                body = x < 0.42 + 0.15 * (1 - t) and t < 0.80; hd = math.hypot(x, z - (1.2 + 0.86 * (L - 1.2))) < 0.36
                if (low < t < top and x < W) or body or hd:
                    b.cells([pt(m, (sg * (x + s / 2), 0.013, z))], (s, 0.006, s), '04050c', R=ry(yaw), group='clear_shadow', a=k, edge=0, rough=1, jitter=0)


@shot
def graveyard_1():
    s = Shot('graveyard_1', 'graveyard', (1.55, 0.95, 8.3), (1.05, 2.50, 0), 46); s.hide = SIGNS; b = s.b
    tomb(b); angel(b, T((0, 1.36, 0), ry(12)))
    dan = flying((2.25, 0.98, 1.05), (0, 0.8, 0), 84, 5); maya = casting((3.75, 0, 2.05), (0, 0, 0), (2.3, 1.0, 1.1))
    s.men = [dan, maya]; flight_lines(b, dan, (1, 0.02, 0.05), 7, (0.25, 0.6), gap=0.95); grave_lights(s); return s


@shot
def graveyard_2():
    s = Shot('graveyard_2', 'graveyard', (2.3, 0.85, 8.0), (1.15, 2.45, 0.2), 49); s.hide = SIGNS; b = s.b
    tomb(b, hole=45); m = about((0.55, 1.36, 0.55), axis((1, 0, -1), 25)) @ T((0, 1.36, 0), ry(35)); angel(b, m)
    rng = b.rng; p = V([0.05, 1.45, 0.42])                                            # the white crack up her
    for k in range(17):
        q = p + V([rng.uniform(-0.10, 0.10), 0.17, 0]); a = pt(m, (p[0], p[1] - 1.36, 0.60 - 0.12 * min(1, k / 9))); z = pt(m, (q[0], q[1] - 1.36, 0.60 - 0.12 * min(1, (k + 1) / 9))); b.bar(a, z, 0.05, 'f4f8ff', glow=0.8, edge=0, group='solid_nosh'); p = q
    P = V([1.05, 0.35, 1.05]) + rng.normal(size=(90, 3)) * V([0.4, 0.28, 0.4]); P[:, 1] = np.abs(P[:, 1]); b.drops(P, rng.uniform(0.03, 0.12, (90, 1)) * V([1, 0.6, 1]), MARBLE_L)
    wing_shadow(b, 45, 5.6, 2.3)
    maya = Man((3.35, 1.12, 2.35), 62, 16)
    maya.arm('R', (-0.3, -0.7, 0.8), (-0.1, 0.3, 1)); maya.arm('L', (0.35, -0.7, -0.7), (0.2, -0.3, 0.2)); maya.leg('R', (-0.05, -0.8, -0.45), (0, -0.6, -0.9)); maya.leg('L', (0.05, -0.75, 0.8), (0, -1, 0.05)); maya.drop(0.0); maya.look((0.6, 4.2, 0.6)); maya.say(face=['eyes_wide'], talk=3)
    s.men = [None, maya]; dust(b, (1.0, 0.2, 1.0), (0.4, 0.3, 0.4), 30, 'b9bfcc', 0.12, (0.1, 0.25)); grave_lights(s); return s


def fallen_angel(b, off=-0.75):
    """She lies along the way he came (45 degrees), in pieces: her gown, her trunk with one wing; the other wing stands stuck in the ground."""
    f = T((0, 0, 0), ry(45))
    down = lambda z, y, tw=0, off=0, dip=0: f @ T((off, y, z), ry(tw) @ rx(90 + dip))
    legs = lambda v: v.y < 1.25 + 0.12 * noise(v.x, 0 * v.y, v.z, 7, 1)
    far = lambda v: v.x >= 0.55 + 0.1 * noise(0 * v.x, v.y, v.z, 9, 2)
    trunk = lambda v: ~legs(v) & (v.y < 2.62) & ~far(v)
    wing = lambda v: ~legs(v) & far(v) & (np.abs(v.z + 0.35) < 0.35)
    angel(b, down(2.15, 0.50, 14, off + 0.35), legs); angel(b, down(2.0, 0.42, -14, off), trunk)
    angel(b, T((2.05, -0.95, -0.35), ry(24) @ rz(16)) @ T((-0.4, 0, 0)), wing)
    P = pt(f, (-0.3, 0, 3.1)) + b.rng.normal(size=(130, 3)) * V([1.0, 0.10, 1.0]); P[:, 1] = np.abs(P[:, 1]) + 0.03; b.drops(P, b.rng.uniform(0.04, 0.14, (130, 1)) * V([1, 0.7, 1]), MARBLE)


def stone_head(b, at, R):
    v = Vol((-0.34, -0.42, -0.36), (0.34, 0.36, 0.36), 0.032); head(v, V([0, 0, 0.0]), 1.0); v.cut(v.y < -0.27 + 0.05 * noise(v.x, v.y, v.z, 14, 1)); _weather(v, 9); v.out(b, T(at, R))


@shot
def graveyard_3():
    s = Shot('graveyard_3', 'graveyard', (3.0, 1.35, 2.35), (1.0, 0.62, 0.95), 42); s.hide = SIGNS; b = s.b
    tomb(b, hole=45); fallen_angel(b, -1.55)
    hd = V([1.04, 0.45, 1.12]); H = ry(66) @ rx(-40) @ rz(12); stone_head(b, hd, H)
    dan = Man((0.66, 0.66, 0.26), 45, 28)
    nose = hd + H @ V([0, 0.02, 0.33]); dan.reach('R', nose, pole=(0, 1, 0.2)); dan.arm('L', (-0.15, -0.5, -0.9), (-0.3, -0.6, -0.8)); dan.head(0, 20, 0); dan.say(wand='none', hat='none')
    s.men = [dan, None]; dust(b, (0.9, 0.1, 1.2), (0.9, 0.18, 0.8), 40, 'b9bfcc', 0.10, (0.1, 0.25)); grave_lights(s, k=0.9); s.light((2.2, 1.3, 2.4), 'ffd9ae', 1.8, 2.8); return s


@shot
def graveyard_4():
    s = Shot('graveyard_4', 'graveyard', (3.4, 2.9, 7.0), (0.70, 0.72, 1.0), 42); s.hide = SIGNS; b = s.b
    tomb(b, hole=45, lid_m=T((-1.75, -0.42, 0.35), rz(58) @ ry(10))); fallen_angel(b, -1.35); stone_head(b, (1.30, 0.30, 1.15), ry(70) @ rx(-10) @ rz(12))
    dan = stand((-0.10, 0, -0.25), (2, 0, 3), lean=4, y=0.52); dan.look((2.4, 1.0, 4.0)); dan.arm('R', (-0.35, -0.9, 0.1), (-0.1, -0.9, 0.4)); dan.arm('L', (0.35, -0.9, 0.1), (0.1, -0.9, 0.4)); dan.say(wand='none', hat='none', face=['eyes_wide'])
    maya = sitting((2.62, 0, 0.95), (2.9, 0, 4.4), lean=-8); maya.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); maya.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1)); maya.look((3.3, 1.3, 5)); maya.say(face=['eyes_wide'])
    s.men = [dan, maya]; grave_lights(s); return s


# ================================================================================================================ the boiler (the spare)

COPPER = 'b8683c'; COPPER_L = 'e09a63'; COPPER_D = '7c4128'; IRON = '34363f'


def him_flat(u, w):
    """A wizard's outline, seen from the front: u across, w up, his belly at 0."""
    a = np.abs(u); torso = (a < 0.21) & (np.abs(w) < 0.32); hd = (a < 0.15) & (w > 0.30) & (w < 0.60); brim = (a < 0.27) & (np.abs(w - 0.60) < 0.045); hat = (w > 0.6) & (w < 0.95) & (a < 0.17 * (0.95 - w) / 0.35)
    arm = (np.abs(w - 0.18 - (a - 0.2) * 0.75) < 0.085) & (a > 0.15) & (a < 0.66); leg = (np.abs(a - 0.11 - (-w - 0.3) * 0.36) < 0.095) & (w < -0.25) & (w > -0.86)
    return torso | hd | brim | hat | arm | leg


def boiler(b, m=None, dent=None, needle=20, shake=False, hot=0.0):
    """A pot-bellied copper boiler on three iron feet; dent: the way (degrees from +z to +x) he went into it."""
    s = 0.05; v = Vol((-1.0, 0.25, -1.0), (1.0, 2.75, 1.0), s); q = np.hypot(v.x, v.z); an = np.arctan2(v.x, v.z)
    r = np.where(v.y < 2.05, 0.93 * np.sqrt(np.clip(1 - ((v.y - 1.22) / 1.02) ** 2, 0, 1)) ** 0.75, 0.0); r = np.maximum(r, np.where((v.y > 1.9) & (v.y < 2.12), 0.42, 0)); r = np.maximum(r, np.where((v.y >= 2.1) & (v.y < 2.7), 0.13, 0))
    v.put(q < r, COPPER, metal=0.6, rough=0.32, edge=0.3)
    for y in (0.62, 1.22, 1.80):
        k = np.abs(v.y - y) < 0.05; v.put(k & (q < r + 0.045), COPPER_D, metal=0.55, rough=0.4, edge=0.3); v.put(k & (q < r + 0.075) & (np.sin(an * 14) > 0.75), COPPER_L, metal=0.6, rough=0.25, edge=0.3)
    v.paint((noise(v.x, v.y, v.z, 6, 3) > 0.62) & (v.y > 1.5), '4c8a78', metal=0.2, rough=0.6)
    v.put((np.abs(v.y - 2.08) < 0.05) & (q < 0.48), BRASS, metal=0.65, rough=0.3)
    if dent is not None:
        c, z = math.cos(math.radians(dent)), math.sin(math.radians(dent)); u = v.x * c - v.z * z; d = v.x * z + v.z * c
        M = him_flat(u, v.y - 1.17); surf = np.sqrt(np.clip(np.maximum(r + 0.08, 0) ** 2 - u ** 2, 0, None)); cut = M & (d > surf - 0.24) & (d > 0) & (v.y < 2.12)
        v.cut(cut); v.paint(M & (d > surf - 0.33) & (d > 0), COPPER_D, metal=0.4, rough=0.5)
        near = him_flat(u * 0.9, (v.y - 1.17) * 0.94) & ~M & (d > surf - 0.16) & (d > 0); v.paint(near, 'f0b27c', metal=0.6, rough=0.2)
    v.out(b, m)
    for a in (30, 150, 270):
        t = T((0, 0, 0), ry(a)) if m is None else m @ T((0, 0, 0), ry(a)); b.bar((0, 0.48, 0.55), (0, 0.0, 0.80), 0.10, IRON, m=t, metal=0.5, rough=0.5)
    g = T((0, 0, 0), ry(-24)) @ T((0, 1.90, 0.68), rx(-16)); g = g if m is None else m @ g                                   # the dial: green, yellow, red
    for i in range(40):
        a = i / 40 * 2 * PI
        for rr in np.arange(0, 0.235, 0.045):
            b.box((math.cos(a) * rr, math.sin(a) * rr, 0), (0.05, 0.05, 0.05), 'f3ead2', m=g, glow=0.25, edge=0)
        b.box((math.cos(a) * 0.26, math.sin(a) * 0.26, 0.01), (0.05, 0.05, 0.09), BRASS, m=g, metal=0.6, rough=0.3)
        t = (a - PI / 6 * 0) % (2 * PI)
    for i in range(15):
        a = math.radians(210 - i * 17); col = '4a9a58' if i < 7 else 'e0b23c' if i < 11 else 'd8322a'; b.box((math.cos(a) * 0.18, math.sin(a) * 0.18, 0.03), (0.05, 0.05, 0.02), col, m=g, glow=0.4, edge=0)
    a = math.radians(210 - needle); b.bar((0, 0, 0.05), (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.05), 0.035, '1a1a22', d=0.02, m=g, edge=0); b.box((0, 0, 0.055), (0.06, 0.06, 0.03), BRASS, m=g, metal=0.6)


def coals(b, k=1.0):
    P = b.rng.normal(size=(110, 3)) * V([0.26, 0.04, 0.26]) + V([0, 0.08, 0]); P[:, 1] = np.abs(P[:, 1]); b.drops(P[:60], b.rng.uniform(0.05, 0.12, (60, 1)) * np.ones(3), '241c1e'); b.drops(P[60:], b.rng.uniform(0.04, 0.09, (50, 1)) * np.ones(3), 'ff7a2e', glow=3.0 * k, group='solid_nosh', edge=0)


def steam(b, at, size, n, s=(0.12, 0.36), a=0.20):
    dust(b, at, size, n, 'eef0f4', a, s, glow=0.12)


@shot
def boiler_1():
    s = Shot('boiler_1', 'alchemy_lab', (1.55, 1.30, 6.2), (1.28, 1.42, 0), 45); s.hide = SIGNS; b = s.b
    boiler(b, needle=30); coals(b); dan = flying((2.0, 1.45, 0.35), (0, 1.2, 0), 82, 5, arms='wide'); maya = casting((3.75, 0, 0.95), (0, 0, 0), (2.1, 1.4, 0.4)); s.men = [dan, maya]
    flight_lines(b, dan, (1, 0.02, 0.15), 7, (0.25, 0.6), gap=0.95); steam(b, (0, 2.8, 0), (0.12, 0.12, 0.12), 14, (0.08, 0.2)); lab_lights(s); s.light((0, 0.4, 0.9), 'ff8a3c', 2.2, 2.6); return s


@shot
def boiler_2():
    s = Shot('boiler_2', 'alchemy_lab', (1.05, 1.45, 5.3), (0.72, 1.22, 0), 45); s.hide = SIGNS; b = s.b
    boiler(b, T((0, 0.0, 0), ry(-6) @ rz(3)), dent=24, needle=205); coals(b, 1.6)
    dan = sitting((1.45, 0, 1.15), (1.9, 0, 4.5), lean=-14); dan.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); dan.arm('L', (0.3, 0.2, 0.6), (-0.5, 1, 0.2)); dan.look((0.3, 1.7, 1.6)); dan.say(wand='none', mood=0, face=['eyes_wide'])
    maya = stand((2.65, 0, 0.10), (0.3, 0, 0.7), lean=14, stride=0.12); maya.look((0.25, 1.95, 0.7)); maya.arm('R', (-0.25, -0.9, 0.25), (-0.1, -0.6, 0.8)); maya.arm('L', (0.3, -0.9, -0.2), (0.1, -0.8, 0.4)); maya.say(face=['eyes_wide']); s.men = [dan, maya]
    for i in range(7):                                                      # steam out of every seam
        a = b.rng.uniform(-0.6, 2.2); y = b.rng.choice([0.62, 1.22, 1.8]); d = V([math.sin(a), 0.25, math.cos(a)]); R0 = 0.9 if y == 1.22 else 0.74
        for t in np.linspace(0.05, 0.75, 9):
            b.drops([V([d[0] * R0, y, d[2] * R0]) + d * t + b.rng.normal(size=3) * 0.05 * t], 0.05 + 0.16 * t, 'eef0f4', group='clear', a=0.30 * (1 - t), glow=0.15, edge=0)
    steam(b, (0, 2.95, 0), (0.18, 0.3, 0.18), 26, (0.1, 0.26)); lab_lights(s); s.light((0, 0.4, 0.9), 'ff8a3c', 3.0, 2.8); return s


@shot
def boiler_3():
    s = Shot('boiler_3', 'alchemy_lab', (0.55, 0.62, 5.9), (0.25, 2.45, 0), 58); s.hide = SIGNS; b = s.b
    boiler(b, T((0.05, 2.75, 0), rz(-7) @ ry(-6)), dent=24, needle=260); rng = b.rng
    n = 330; y = rng.random(n); r = 0.16 + 0.5 * (1 - y) ** 1.6; a = rng.random(n) * 6.28; q = np.sqrt(rng.random(n)) * r
    b.drops(np.stack([np.cos(a) * q, 0.1 + y * 2.95, np.sin(a) * q], 1), rng.uniform(0.10, 0.28, (n, 1)) * np.ones(3), 'f2f2f5', group='solid_nosh', glow=0.22, edge=0, rough=1)
    for i in range(170):                                                    # and out along the floor
        a = rng.random() * 6.28; r = 0.5 + 2.4 * rng.random() ** 0.8; b.drops([(math.cos(a) * r, 0.06 + 0.35 * rng.random() * r / 2.2, math.sin(a) * r)], rng.uniform(0.12, 0.34), 'e4e6ec', group='clear', a=0.42 * (1 - r / 3.2), glow=0.12, edge=0)
    P = rng.normal(size=(60, 3)) * V([0.22, 0.4, 0.22]) + V([0, 2.7, 0]); b.drops(P, rng.uniform(0.04, 0.09, (60, 1)) * np.ones(3), 'ff9a3c', glow=3, group='solid_nosh', edge=0)
    dan = stand((-1.75, 0, 0.95), (0, 0, 0.6), lean=-10); dan.look((0, 4.2, 0.2)); dan.arm('R', (-0.8, -0.35, 0.2), (-0.7, 0.2, 0.4)); dan.arm('L', (0.8, -0.35, 0.2), (0.7, 0.2, 0.4)); dan.say(face=['eyes_wide'], talk=2, wand='none')
    maya = stand((1.95, 0, 0.85), (0, 0, 0.6), lean=-10); maya.look((0, 4.2, 0.2)); maya.arm('R', (-0.45, -0.8, 0.2), (-0.35, -0.4, 0.6)); maya.arm('L', (0.4, 0.3, 0.6), (-0.35, 1, 0.1)); maya.say(face=['eyes_wide'], talk=2); s.men = [dan, maya]
    lab_lights(s); s.light((0, 2.2, 0.6), 'ffb070', 4.0, 5.0); return s


@shot
def boiler_4():
    s = Shot('boiler_4', 'alchemy_lab', (0.35, 1.45, 5.6), (0.08, 1.12, 0), 45); s.hide = SIGNS; b = s.b; rng = b.rng
    boiler(b, T((0.0, -0.62, 0.0), rz(-9) @ ry(-22)), dent=24, needle=0)
    for i in range(14):
        a = i / 14 * 6.28; crack_line(b, (math.cos(a) * 0.85, math.sin(a) * 0.85), (math.cos(a) * rng.uniform(1.6, 2.6), math.sin(a) * rng.uniform(1.6, 2.6)), 0.07, i, glow=0, col='120f14')
    for i in range(26):                                                     # the floor stands up round it
        a = i / 26 * 6.28 + rng.uniform(-.1, .1); r = rng.uniform(0.95, 1.2); b.box((math.cos(a) * r, 0.05, math.sin(a) * r), (0.34, 0.10, 0.30), '5d5664', R=ry(-math.degrees(a)) @ rz(rng.uniform(18, 46)))
    P = rng.normal(size=(120, 3)) * V([0.9, 0, 0.9]) + V([0, 0.04, 0]); P = P[np.hypot(P[:, 0], P[:, 2]) > 0.95]; b.drops(P, rng.uniform(0.03, 0.10, (len(P), 1)) * np.ones(3), '5d5664')
    def frozen(at, sg):
        g = stand(at, (0, 0, 2.6), lean=-9, wide=0.13); g.arm('R', (-0.45, 0.35, 0.6), (0.45, 0.8, 0.25)); g.arm('L', (0.45, 0.35, 0.6), (-0.45, 0.8, 0.25)); g.leg('L' if sg > 0 else 'R', (0.1 * sg, -0.55, 0.75), (0, -1, -0.35)); g.look((at[0] * 0.3, 1.3, 2.4)); g.say(face=['eyes_wide'], talk=0); return g
    dan = frozen((-1.55, 0, 0.75), 1); dan.say(wand='none'); maya = frozen((1.60, 0, 0.72), -1); s.men = [dan, maya]
    steam(b, (0, 1.9, 0), (0.35, 0.3, 0.3), 26, (0.1, 0.26)); lab_lights(s); return s
