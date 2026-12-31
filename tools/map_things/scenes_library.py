from scenes import *

SPINE = (0, 0.80, 0)


def right_half(tilt=0.0):
    return T(SPINE, rz(tilt))


def left_half(lift=0.0):
    return T(SPINE, rz(-lift) @ ry(180))


def carcass(b, right, left, stamp_r=None, stamp_l=None, crack=False):
    oak_beam(b, T((0, 0.60, 0)), crack)
    half_book(b, right, seed=3, stamp=stamp_r); half_book(b, left, seed=8, stamp=stamp_l); spine(b, T(SPINE))


def on_page(m_half):
    """Dan flat on his back across the open page, his head up the page, looking at what stands over him."""
    d = Man((0.68, 0.43, 0.22), 0, R=ry(-7) @ rx(-90))
    d.arm('R', (-1, 0.30, 0.06), (-0.30, 1, 0.10)); d.arm('L', (1, 0.12, 0.06), (0.55, 0.9, 0.10))
    d.leg('R', (-1, -0.42, 0.08), (0.05, -1, -0.05)); d.leg('L', (1, -0.60, 0.10), (0.18, -1, -0.08))
    return d.turn(m_half)


def stamp_of(dan, m_half):
    """Where his own body lies on the page: his outline is taken from it (true to the pose, never drawn by hand)."""
    inv = np.linalg.inv(m_half); out = []
    for k in dan.B:
        h = V(PARTS[k]['dims'], float) * 0.055 / 2; m = inv @ dan.xf(k)
        g = np.stack(np.meshgrid(*[np.linspace(-e, e, max(2, int(2 * e / 0.02))) for e in h]), -1).reshape(-1, 3)
        P = g @ m[:3, :3].T + m[:3, 3]; out.append(P[:, [0, 2]])
        if k == 'head':                                                 # and his hat: a brim and a cone
            for y in np.arange(0.10, 0.62, 0.02):
                w = 0.36 if y < 0.16 else 0.17 * (1 - (y - 0.16) / 0.46)
                for x in np.arange(-w, w + 0.001, 0.02):
                    p = pt(m, (x, y, 0)); out.append(V([[p[0], p[2]]]))
    return np.concatenate(out)


def lib_lights(s, warm=1.6, moon=2.6):
    s.light((1.5, 4.2, 2.6), 'ffc98a', warm, 6.5); s.light((-1.2, 5.6, -4.4), 'c9d8ff', moon * 1.6, 11, to=(0.2, 0.7, 0.2), angle=30, shadow=True)
    s.light((2.8, 1.6, 3.8), 'ffd9b0', warm * 0.5, 5.0)


TAIL = [(0.0, 0.80, 0.90), (0.0, 0.70, 0.98), (0.02, 0.52, 1.02), (0.0, 0.34, 1.05), (0.03, 0.17, 1.12)]


@shot
def library_1():
    s = Shot('library_1', 'library', (1.95, 2.15, 5.3), (1.22, 1.02, 0), 45)
    b = s.b; carcass(b, right_half(0), left_half(0)); ribbon(b, TAIL)
    dan = flying((1.62, 1.66, 0.05), (0, 1.2, 0.1), 74, -10, arms='wide')
    maya = casting((3.45, 0, 0.62), (0.6, 0, 0), (1.7, 1.6, 0))
    s.men = [dan, maya]; flight_lines(b, dan, (1, 0.10, -0.05), 7, (0.25, 0.6), gap=0.95); lib_lights(s)
    return s


@shot
def library_2():
    s = Shot('library_2', 'library', (2.35, 2.75, 3.65), (0.36, 1.05, 0), 45)
    b = s.b; R = right_half(-13); L = left_half(84); carcass(b, R, L, crack=True)
    ribbon(b, [(0.0, 0.84, 0.90), (0.05, 0.66, 1.0), (0.02, 0.48, 1.03), (0.05, 0.3, 1.05), (0.0, 0.14, 1.1)])
    dan = on_page(R); dan.look((-0.1, 2.4, 0.3)); dan.say(face=['eyes_wide'], talk=2)
    maya = stand((2.35, 0, -1.55), (0, 0, 0), lean=-4); maya.look((0, 1.9, 0)); maya.say(face=['eyes_wide'], talk=1)
    maya.arm('R', (-0.3, -0.9, 0.3), (0.0, -0.4, 0.9)); maya.arm('L', (0.4, -0.7, 0.4), (-0.2, 0.7, 0.6))
    s.men = [dan, maya]
    b.drops(V([0.7, 0.45, 0.2]) + b.rng.normal(size=(26, 3)) * V([0.6, 0.1, 0.5]), b.rng.uniform(0.02, 0.05, (26, 1)) * V([1, 0.4, 2.0]), '6b4a32')
    lib_lights(s); return s


@shot
def library_2b():
    """The moment between: shut, very dignified, and too small for him."""
    s = Shot('library_2b', 'library', (2.05, 1.55, 3.0), (0.62, 0.84, 0.12), 40)
    b = s.b; oak_beam(b, T((0, 0.60, 0)), True)
    R = right_half(-6); half_book(b, R, seed=3)
    L = T((0, 0.585, 0)) @ T(SPINE, rz(-187) @ ry(180))
    half_book(b, L, seed=8)
    for y in np.arange(-0.02, 0.58, 0.08):
        for z in np.arange(-BD / 2, BD / 2 + .01, 0.09):
            b.box((-0.05, 0.80 + y, z), (0.10, 0.082, 0.092), LEATHER_D if abs((z + 9) % 0.48 - 0.24) > 0.05 else BRASS)
    dan = on_page(R); dan.move((-0.06, -0.17, 0.06)); dan.arm('R', (0.02, 1, -0.1), (0.3, 1, -0.1)); dan.arm('L', (-0.02, 1, -0.1), (-0.3, 1, -0.1))
    dan.leg('R', (-0.30, -1, 0.02), (-0.10, -1, 0.05)); dan.leg('L', (0.34, -1, 0.02), (0.35, -1, 0.35))
    dan.say(wand='none', hat='none')
    s.men = [dan, None]
    dust(b, (0.7, 0.1, 0.9), (0.9, 0.10, 0.7), 60, 'cbbf9f', 0.12, (0.08, 0.2)); lib_lights(s)
    return s


@shot
def library_3():
    s = Shot('library_3', 'library', (1.15, 1.45, 5.0), (0.55, 1.75, 0), 54)
    b = s.b; R = right_half(-10); L = left_half(28)
    st = stamp_of(on_page(R), R); mir = st.copy(); mir[:, 1] *= -1
    carcass(b, R, L, st, mir, crack=True)
    dan = Man((0.66, 1.22, 0.05), 24, -6)
    dan.leg('R', (-0.24, -0.25, 1), (-0.2, -0.45, 0.9)); dan.leg('L', (0.28, -0.18, 1), (0.2, -0.75, 0.75))
    dan.arm('R', (-0.8, 0.9, 0.25), (-0.4, 1, 0.2)); dan.arm('L', (0.8, 0.8, 0.3), (0.35, 1, 0.1)); dan.head(0, -26, 4)
    dan.say(face=['eyes_wide'], talk=2, wand='none', hat='none')
    maya = sitting((2.45, 0, 1.0), (0.3, 0, 2.2), lean=-16); maya.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); maya.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1))
    maya.look((0.6, 2.9, 0.4)); maya.say(hat=hat_at((3.15, 0.14, 1.65), rz(-28) @ ry(40)), face=['eyes_wide'], talk=1)
    s.men = [dan, maya]
    rng = b.rng
    for i in range(120):                       # the leaves: a spout over him, then snow
        t = rng.random(); up = i < 70
        r = (0.25 + 1.5 * t ** 1.5) if up else rng.uniform(0.6, 3.0); a = rng.random() * 6.28
        p = V([0.5 + math.cos(a) * r, (1.7 + 2.6 * t) if up else rng.uniform(0.3, 3.6), math.sin(a) * r * 0.8 - 0.1])
        if np.hypot(p[0] - 0.66, p[2]) < 0.55 and p[1] < 2.3 or p[2] > 2.6 or (abs(p[0] - 0.75) < 0.55 and p[2] > 0.1 and p[1] < 2.4) or (p[0] > 1.7 and p[2] > 0.6 and p[1] < 1.8):
            continue
        leaf(b, p, ry(rng.uniform(0, 360)) @ rx(rng.uniform(-70, 70)) @ rz(rng.uniform(-60, 60)), rng.uniform(0.7, 1.05), ink=i % 2 == 0)
    for i in range(16):
        leaf(b, (rng.uniform(-2.2, 3.3), 0.012, rng.uniform(1.5, 2.9)), ry(rng.uniform(0, 360)), 0.9)
    lib_lights(s, 1.6, 3.4); return s


@shot
def library_4():
    s = Shot('library_4', 'library', (0.05, 3.15, 2.72), (0.0, 0.92, -0.22), 47)
    b = s.b; R = right_half(-3); L = left_half(-3)
    R0 = right_half(-13); st = stamp_of(on_page(R0), R0); mir = st.copy(); mir[:, 1] *= -1
    carcass(b, R, L, st, mir, crack=True)
    ribbon(b, [(0.0, 1.0, -0.86), (0.10, 1.12, -0.55), (0.02, 1.10, -0.20), (0.12, 1.11, 0.15), (0.03, 1.10, 0.5), (0.08, 1.10, 0.86), (0.06, 0.9, 1.0), (0.09, 0.62, 1.04)], 0.09)
    dan = stand((0.60, 0, -1.42), (0.55, 0, 1.0), lean=16); dan.look((0.45, 1.0, 0.0)); dan.arm('R', (-0.25, -0.9, 0.35), (0.35, 0.35, 0.8)); dan.arm('L', (0.35, -0.95, 0.0), (0.1, -0.9, 0.3))
    dan.say(face=['eyes_wide'], wand='none', hat='none')
    maya = stand((-0.85, 0, -1.45), (-0.4, 0, 1.0), lean=12); maya.look((-0.55, 1.0, 0.0)); maya.say(hat='none')
    s.men = [dan, maya]
    for i in range(26):
        x, z = b.rng.uniform(-2.6, 2.6), b.rng.uniform(-2.2, 1.6)
        if abs(x) < 1.5 and abs(z) < 1.1 or math.hypot(x - 0.6, z + 1.4) < 0.4 or math.hypot(x + 0.85, z + 1.45) < 0.4:
            continue
        leaf(b, (x, 0.012, z), ry(b.rng.uniform(0, 360)), 0.9)
    lib_lights(s, 1.8, 2.2); return s
