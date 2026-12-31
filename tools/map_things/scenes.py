"""The pictures: four for each map (what it is before, the blow, the second beat, what is left). python3 scenes.py <out dir> [name ...]"""
import sys
from things import *

SHOTS = {}


def shot(f):
    SHOTS[f.__name__] = f
    return f


def yaw_to(a, c):
    return math.degrees(math.atan2(c[0] - a[0], c[2] - a[2]))


def stand(at, face, lean=0, wide=0.17, bend=0.03, turn=0, stride=0.0, y=0.0):
    """On his feet at `at`, facing the point `face`."""
    yw = yaw_to(at, face) + turn
    m = Man((at[0], y + 1.1825 - bend, at[2]), yw, lean)
    F = ry(yw)
    for s, sg in (('R', -1), ('L', 1)):
        g = V([at[0], y, at[2]], float) + F @ V([sg * wide, 0, (stride if s == 'L' else -stride)])
        m.step(s, g, pole=F @ V([sg * 0.25, 0, 1]))
    m.say(stands=True)
    return m


def casting(at, face, aim, lean=6, back=0.35, **k):
    """Maya after the throw: the wand arm out at him, the other hand out for balance."""
    m = stand(at, face, lean=lean, stride=0.20, wide=0.14, bend=0.05, **k)
    sh = m.joint('upperArmR'); d = unit(V(aim, float) - sh)
    m.reach('R', sh + d * 0.70, pole=(0, -1, 0))
    m.arm('L', (0.55, -0.55, -0.35), (0.75, 0.1, 0.35))
    m.look(aim)
    return m


def flying(at, to, pitch=80, roll=0, arms='reach', legs=0.0):
    """Thrown, face down and head first."""
    m = Man(at, yaw_to(at, to), pitch, roll)
    if arms == 'reach':
        m.arm('R', (-0.45, 0.95, 0.35), (-0.15, 1, 0.25)); m.arm('L', (0.55, 0.80, 0.5), (0.35, 1, 0.1))
    elif arms == 'wide':
        m.arm('R', (-1, 0.35, 0.25), (-0.8, 0.75, 0.1)); m.arm('L', (1, 0.5, 0.2), (0.7, 0.9, 0.2))
    m.leg('R', (-0.22, -1, -0.10 + legs), (-0.15, -0.80, -0.75)); m.leg('L', (0.20, -1, 0.30), (0.12, -1, -0.22))
    m.head(0, -48, 0)
    m.say(face=['eyes_wide'], talk=3)
    return m


def sitting(at, face, floor=0.0, lean=-8, knees=0.5, spread=0.22):
    """Sat down on the floor, legs out before him."""
    yw = yaw_to(at, face); F = ry(yw)
    m = Man((at[0], floor + 0.335 + 0.03, at[2]), yw, lean)
    for s, sg in (('R', -1), ('L', 1)):
        m.step(s, V([at[0], floor + 0.10, at[2]]) + F @ V([sg * spread, 0, knees + 0.28]), pole=F @ V([sg * 0.3, 1, 0.1]))
    return m


# ================================================================================================================ courtyard

NIGHT_WARM = 'ffb870'; MOON = 'b9ccff'


@shot
def courtyard_1():
    s = Shot('courtyard_1', 'courtyard', (1.25, 1.55, 5.3), (0.95, 1.45, 0), 46)
    b = s.b
    pedestal(b); bowl(b, T((0, 1.16, 0))); knob(b, T((0, 1.62, 0))); jet(b, 1.76, 1.35)
    dan = flying((1.28, 1.72, 0.12), (0, 1.5, 0), 84, 8)
    maya = casting((3.25, 0, 0.75), (0, 0, 0.1), (1.2, 1.7, 0.1))
    s.men = [dan, maya]
    flight_lines(b, dan, (1, 0.02, 0.03), 7, (0.25, 0.6), gap=0.95)
    s.light((0.6, 3.2, 2.6), NIGHT_WARM, 2.2, 6.0); s.light((-1.6, 2.6, -1.4), MOON, 2.0, 5.0)
    return s


@shot
def courtyard_2():
    s = Shot('courtyard_2', 'courtyard', (0.75, 1.75, 3.9), (0.55, 1.05, 0), 45)
    b = s.b
    pedestal(b, 1.14); m = T((0.05, 1.12, 0.02), rz(-15) @ rx(9)); bowl(b, m, crack=True); knob(b, m @ T((0, 0.46, 0)))
    dan = Man((0.10, 1.66, 0.22), -28, 100, 6)
    dan.arm('R', (-0.45, 0.45, 0.9), (-0.15, 0.10, 1)); dan.arm('L', (0.40, 0.30, 1), (0.10, -0.1, 1))
    dan.leg('R', (-0.22, -0.8, 0.70), (0, -0.2, 1)); dan.leg('L', (0.24, -0.95, 0.4), (0, -0.45, 1)); dan.head(6, -50, 8)
    dan.say(mood=1, wand='none')
    maya = stand((1.98, 0, 0.42), (0, 0, 0), lean=20, stride=0.15)
    maya.look((0.1, 1.1, 0)); maya.arm('R', (-0.25, -0.9, 0.25), (-0.1, -0.7, 0.7)); maya.arm('L', (0.3, -0.9, -0.25), (0.1, -0.8, 0.45)); maya.say(face=['eyes_wide'])
    s.men = [dan, maya]
    for i, (a, y, el, sp) in enumerate([(20, 0.98, 25, 2.2), (95, 0.62, 12, 2.4), (150, 1.05, 40, 1.9), (62, 0.86, 48, 2.0), (118, 0.40, 28, 1.8)]):      # five thin sprays from the joints
        a = math.radians(a); d = V([math.cos(a) * math.cos(math.radians(el)), math.sin(math.radians(el)), math.sin(a) * math.cos(math.radians(el))])
        fall(b, (math.cos(a) * 0.2, y, math.sin(a) * 0.2), d * sp, 0.0, 0.42, 60, 0.03, (0.014, 0.026), 0.03, glow=0.5)
    fall(b, (-0.55, 1.15, 0.45), (-0.05, -0.1, 0.05), 0, 0.33, 16, 0.3, (0.018, 0.03), 0.02, glow=0.3)      # the last drops off its rim
    s.light((0.8, 2.7, 2.4), NIGHT_WARM, 2.2, 5.5); s.light((-1.6, 2.4, -1.4), MOON, 2.0, 5.0)
    return s


@shot
def courtyard_3():
    s = Shot('courtyard_3', 'courtyard', (2.2, 0.85, 6.7), (0.70, 2.30, 0), 49)
    b = s.b
    pedestal(b, broken=True); column(b, 3.0)
    m = T((0.04, 3.05, 0.0), rz(9) @ rx(-7)); bowl(b, m, crack=True, water=False)
    dan = Man((0.04, 3.80, 0.05), 22, -10, 8)
    dan.arm('R', (-1, 0.45, 0.2), (-0.6, 1, 0.2)); dan.arm('L', (1, 0.15, 0.3), (0.9, 0.7, 0.2))
    dan.leg('R', (-0.45, 0.05, 1), (-0.25, -0.9, 0.55)); dan.leg('L', (0.5, 0.25, 1), (0.25, -0.2, 1)); dan.head(0, 12, -6)
    dan.say(face=['eyes_wide'], talk=3, wand='none')
    ring_wave(b, 2.45, 0.46)
    maya = Man((2.62, 0.86, 0.95), -78, -47, -10)
    maya.arm('R', (-1, 0.5, 0.3), (-0.6, 0.9, 0.5)); maya.arm('L', (1, 0.55, 0.3), (0.5, 0.9, 0.7))
    maya.leg('R', (-0.25, -0.75, 0.75), (-0.1, -1, 0.35)); maya.leg('L', (0.3, -0.45, 1), (0.1, -0.9, 0.5)); maya.head(0, 25, 0)
    maya.say(face=['eyes_wide'], talk=3)
    s.men = [dan, maya]
    s.light((1.2, 2.6, 2.6), 'cfe0ff', 2.6, 6.5); s.light((-1.4, 3.4, -1.6), MOON, 3.0, 6.0); s.light((2.6, 2.4, 3.0), NIGHT_WARM, 1.4, 5.0)
    return s


@shot
def courtyard_4():
    s = Shot('courtyard_4', 'courtyard', (0.95, 1.45, 4.6), (0.72, 0.66, 0), 45)
    b = s.b
    pedestal(b, broken=True)
    fall(b, (0, 0.78, 0), (-0.62, 3.15, 1.35), 0.0, 0.43, 90, 0.022, (0.018, 0.032), 0.035, glow=0.4)                 # one thin crooked jet, onto his hat
    m = T((1.05, 0.90, -0.50), rx(180) @ rz(-12) @ rx(-6))
    bowl(b, m, knob=False, water=False, crack=True); knob(b, T((1.10, 1.09, -0.52)))
    dan = sitting((-0.40, 0, 0.62), (-0.1, 0, 3.6), floor=0.20, lean=-3, knees=0.40)
    for q, x in (('R', -0.62), ('L', -0.16)):                 # his boots hang out over the rim
        dan.step(q, V([x, 0.62, 1.52]), pole=(0, 1, 0.2))
    dan.arm('R', (-0.3, -0.9, 0.2), (0.1, -0.75, 0.6)); dan.arm('L', (0.3, -0.9, 0.2), (-0.1, -0.75, 0.6)); dan.head(0, 4, 0)
    dan.say(wand='none', face=['eyes_wide'])
    maya = sitting((2.15, 0, 0.95), (0.2, 0, 2.4), lean=-14)
    maya.arm('R', (-0.45, -0.9, -0.5), (-0.2, -1, -0.1)); maya.arm('L', (0.45, -0.9, -0.5), (0.2, -1, -0.1)); maya.look((-0.4, 1.0, 0.7))
    s.men = [dan, maya]
    puddle(b, (2.0, 0, 1.3), 0.95, 2); puddle(b, (0.4, 0, 2.1), 0.75, 5); puddle(b, (-1.9, 0, 1.4), 0.7, 8)
    b.drops(V([0.4, 0.05, 1.8]) + b.rng.normal(size=(60, 3)) * V([1.3, 0.0, 0.5]), b.rng.uniform(0.015, 0.035, (60, 1)) * np.ones(3), WHITE, glow=0.3, group='solid_nosh')
    for g, n in ((dan, 24), (maya, 20)):                                                                            # dripping
        P = g.O['torso'] + b.rng.normal(size=(n, 3)) * V([0.22, 0.25, 0.16]) + V([0, 0.05, 0.1])
        streaks(b, P, (0, -1, 0), 0.05, 0.014, glow=0.5)
    s.light((0.6, 2.7, 2.6), NIGHT_WARM, 2.2, 5.5); s.light((-1.6, 2.4, -1.4), MOON, 2.0, 5.0)
    return s


if __name__ == '__main__':
    out = sys.argv[1]; names = sys.argv[2:]; os.makedirs(out, exist_ok=True)
    import scenes, scenes_library, scenes_lake, scenes_college
    for n, f in scenes.SHOTS.items():
        if not names or any(n.startswith(q) for q in names):
            print(n, f().save(out))
