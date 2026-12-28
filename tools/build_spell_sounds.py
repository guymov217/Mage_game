"""Make the Ordan spell palette using the shipped Ordan material recordings.

Run from the project root with Python, NumPy and ffmpeg. No download, music,
voices of the wizards or Wrecksmith effects. All timing is in seconds.
"""
import argparse
import json
import subprocess
import wave
from functools import lru_cache
from pathlib import Path

import numpy as np

AUDIO = Path("art/audio")
OUT = AUDIO / "spells"
SR = 44100
# A school leads with its motion, answers with its contact, and leaves a
# quieter, continuous texture only for as long as a Ray is actually held.
# Format: source, rate, offset, level relative to the main layer, duration.
# A negative rate turns a take round. Each row is hand voiced.
SCHOOL = {
    "fire": ("flame catching",
             "flare 1.22;torch 1.1 .025 -3 .36;gust .89 0 -7",
             "flare .96;burn 1 .035 -5 .41", "burn 1.1;torch .89 0 -4"),
    "water": ("stream and falling drops",
              "splash 1.18 0 0 .33;silk 1.22 0 -6;drop 1.34 .09 -7 .22",
              "splash .88 0 0 .41;drop 1.13 .056 -5 .34;hollow 1.14 0 -8", "splash .96;drop 1.32 0 -5"),
    "earth": ("sliding stone and settling gravel",
              "rock .85;stonefall .95 .025 -3;stonegroan 1.3 0 -9",
              "rubble .85;rock .76 0 -4;pebble 1.15 .115 -10", "rumble .72;wind .64 0 -8"),
    "air": ("a gust crossing the wand",
            "gust 1.04;wind 1.24 .012 -3 .26",
            "silk .87;wind 1.13 0 -4 .31;gust -1.14 .07 -10", "wind 1.12;air .8 0 -5"),
    "ice": ("a stressed crystal splits",
            "splinter 1.04;icegroan 1.42 .014 -5;frost 1.2 .062 -8",
            "icefall .91;splinter 1.4 .042 -7;shard .82 .105 -8", "shimmer 1.3;drop 1.72 0 -6"),
    "lightning": ("a dry electric snap and a short roll",
                  "snap 1.35;arc 1.58 .008 -4 .17;spark 1.06 .049 -6;rumble 1.27 .035 -6 .21",
                  "snap 1.02;arc 1.39 .02 -5 .25;rumble 1.06 .017 -4 .33", "current 1.66;shimmer 1.51 0 -5"),
    "telekinesis": ("a grip tightening around a weight",
                    "wardgroan -1.29;lock .72 .09 -4;core .86 0 -6 .27",
                    "hollow .74;wardgroan 1.15 0 -3;lock .77 .071 -8", "core .89;current .72 0 -7"),
    "levitation": ("air lifting a light veil",
                   "silk -1.1;shimmer 1.14 .042 -4 .5;wind 1.49 0 -6 .31",
                   "swish -.87;air 1.21 .07 -6 .42;glass 1.26 .08 -9", "wind 1.48;shimmer 1.07 0 -3"),
    "metal": ("plate and short anvil resonance",
              "plate .86;anvil 1.19 .016 -4 .41;swish .89 0 -9",
              "rock .86;anvil .88 .004 -2 .5;plate 1.09 .042 -8", "current .73;shimmer .61 0 -6"),
    "psychic": ("pressure closing from both sides",
                "current -.91 0 0 .32;veil -.74 .004 -3;core .93 .046 -6 .34",
                "core .73 0 -3 .39;current -.78 0 -5 .36;hollow .81", "current .91;core .94 0 -4"),
    "shadow": ("a cloth fold swallowing the rush",
               "veil -.75;air -.64 0 -3 .28;silk .82 .11 -5",
               "veil .76;gust -.81 .026 -6;shade .73 0 -6 .38", "air .63;shade .78 0 -5"),
    "necromancy": ("dry bone ratchet with a hollow tail",
                   "bone .85;twig 1.25 .046 -6;bone 1.25 .112 -5;shade .69 .02 -4 .37",
                   "bone .72;timber 1.21 .02 -7;bone 1.3 .076 -6;core .67 0 -9 .41", "shade .71;current .61 0 -5"),
    "life": ("two soft opening pulses",
             "hollow .94;hollow 1.18 .124 -4;shimmer .96 .05 -7 .42",
             "silk .98;hollow .79 .045 -4;shimmer .89 .04 -5 .47", "shimmer .92;core 1.14 0 -3"),
    "blood": ("a low wet double pulse",
              "thud .83;splash .7 .019 -4 .18;thud .92 .156 -5",
              "thud .69;drop .75 .025 -3 .25;thud 1.02 .111 -5", "splash .62;core .68 0 -2"),
    "arcane": ("resonant faceted glass",
               "glass .93;core 1.17 0 -4 .31;crystal 1.23 .029 -7",
               "crystal .9;glass .82 .012 -3;shimmer 1.15 .006 -7 .48", "core 1.18;shimmer 1.09 0 -3"),
    "time": ("an escapement unwinding into a reverse tail",
             "timber 1.18;wood -1.22 .012 -7;peg .93 .136 -3;glass -.97 .092 -9",
             "wood 1.19;glass -1.27 .016 -6;peg 1.3 .16 -3", "current 1.19;core 1.06 0 -5"),
    "blades": ("edge whistle with a metal draw",
               "blade 1.12;draw 1.28 .015 -5 .32",
               "cut 1.04;edge .96 .002 -5 .24;blade 1.34 0 -9 .19", "wind 1.82;current 1.43 0 -7"),
    "gravity": ("stone pulled down into a deep pocket",
                "rumble .69 0 0 .45;marblegroan -.83 0 -4;rock .61 .134 -6",
                "marble .64;rumble .68 0 -3 .46;rock .79 .05 -6", "core .54;rumble .6 0 -3"),
    "space": ("a seam tearing inward then outward",
              "swish -1.42;veil 1.14 .119 -2;crystal -.86 .052 -6",
              "gust -.98;glass 1.15 .112 -4;swish .95 .16 -4", "air .83;shimmer .77 0 -3"),
    "alchemy": ("a glass rim over a wet plop",
                "shard .85;drop .79 .038 -2 .28;glass 1.34 .091 -7",
                "drop .89 0 0 .31;shard 1.25 .015 -3;icegroan 1.25 .058 -9", "drop 1.19;shimmer .73 0 -6"),
    "size": ("a small tap swelling into weight",
             "pebble 1.32;marblegroan -.85 .013 -2;veil .89 .092 -5;hollow .68 .148 -5",
             "hollow .55;marblegroan .88 .007 -3;pebble .84 .11 -9", "core .79;air .73 0 -3"),
    "illusion": ("a reflected swish with a fading double",
                 "silk 1.35;silk -1.14 .112 -4;shimmer 1.18 .045 -7 .42",
                 "crystal 1.24;crystal -.96 .125 -5;air 1.19 .017 -6 .39", "shimmer 1.16;air 1.04 0 -5"),
    "sound": ("the widening resonance of a struck bowl",
              "glass .71;current .75 .012 -5 .42;glass .66 .072 -8",
              "hollow .91;glass .62 0 -1;current .91 .018 -5 .49", "current .81;current .827 0 -4"),
    "nature": ("bark flexing and twigs sprouting",
               "twig .94;woodgroan 1.15 .012 -4;leaf 1.21 .046 -6 .36",
               "timber .91;twig 1.11 .068 -4;woodgroan 1.09 .023 -7", "leaf 1.06;wind .87 0 -6"),
    "light": ("a clear high glint with a soft bright tail",
              "crystal 1.48;shimmer 1.36 .004 -3 .44;shard 1.16 .028 -9",
              "shard 1.34;crystal 1.24 .007 -3;shimmer 1.42 .034 -6 .34", "shimmer 1.47;air 1.5 0 -7"),
    "animation": ("a hinge and two articulated wooden joints",
                  "wood .93;woodgroan 1.36 .018 -6;peg 1.19 .082 -3;twig 1.08 .139 -6",
                  "peg .84;timber 1.21 .042 -2;wood 1.12 .115 -5", "leaf .72;current .98 0 -6"),
    "beasts": ("a short bear snort with a heavy paw",
               "bear .99 0 0 .37;gust .86 .018 -5;thud .83 .042 -9",
               "thud .75;bear .84 .025 -5 .33;rock .9 .008 -9", "air .65;core .71 0 -5"),
    "chaos": ("a tumbling, off-balance crack",
              "arc -1.05 0 -3 .22;peg 1.45 .022 -5;icefall .79 .066 -3;swish .88 .153 -6",
              "rock 1.22;twig .93 .038 -5;glass -1.25 .059 -5;drop .77 .137 -6 .23", "burn 1.36;current .68 0 -3"),
}

FORM = {
    "bolt": "gust 1.36;swish 1.58 .022 -6",
    "beam": "current 1.14 0 -2 .38;air 1.38 0 0 .27",
    "burst": "swish .86;gust 1.28 .042 -4;silk .83 .099 -6",
    "nova": "rumble 1.23 0 -1 .31;gust .72;air .93 .075 -5 .31",
    "wall": "hollow .75;hollow .96 .058 -4;air .79 .029 -5 .32",
    "rune": "peg 1.13;swish -.93 .004 -6;lock .87 .106 -4",
    "raise": "stonegroan 1.03;air -1.2 .012 -3 .34;rumble 1.14 .033 -4 .39",
    "imbue": "veil .97;silk -.98 .053 -4;core 1.05 .04 -6 .41",
}


# @ means take number. The loop offsets pick different moments of a
# recording, not three copies of the same transient transposed.
SOURCES = {
    "flare": "sfx_ladder/cast_fire_impact_1_L1_chosen.wav",
    "torch":"world_torch_loop", "burn":"world_wood_burn_loop",
    "wind":"cast_draw_air_loop", "air":"cast_draw_air_loop", "leaf":"world_night_bed_loop",
    "current":"cast_ward_hum_loop", "core":"cast_draw_core_loop",
    "shimmer":"cast_draw_shimmer_loop", "shade":"world_night_bed_loop",
    "splash":"world_fountain_loop", "drop":"world_fountain_loop",
    "gust":"world_robe_sudden_@", "veil":"world_robe_move_@", "silk":"world_robe_turn_@",
    "swish":"world_robe_sudden_@", "blade":"blade_air", "cut":"body_cut_@",
    "wood":"world_wood_hit_@", "peg":"chunk_wood_s_@", "twig":"chunk_wood_m_@",
    "timber":"chunk_wood_l_@", "snap":"world_column_crack_@", "arc":"cast_ward_crack_@",
    "stonefall":"chunk_stone_l_@", "rock":"chunk_stone_m_@", "rubble":"world_rubble_@",
    "pebble":"chunk_stone_s_@", "hollow":"world_wood_hit_@", "marble":"chunk_marble_l_@",
    "rumble":"world_column_groan_@", "frost":"chunk_ice_m_@", "icefall":"chunk_ice_l_@",
    "splinter":"chunk_ice_s_@", "shard":"chunk_ice_m_@", "glass":"chunk_ward_l_@",
    "crystal":"chunk_ward_m_@", "spark":"cast_spark_@", "lock":"cast_lock_@",
    "wardgroan":"chunk_groan_ward_250", "woodgroan":"chunk_groan_wood_500",
    "icegroan":"chunk_groan_ice_250", "stonegroan":"chunk_groan_stone_500",
    "marblegroan":"chunk_groan_marble_500", "thud":"body_flesh_hit_@", "bone":"body_bone_crack_@",
    "bear":"voices/bear_call_@.ogg", "plate":"clash/blunt_plate_@.ogg",
    "draw":"clash/slide_shing_@.ogg", "edge":"clash/dagger_@.ogg", "anvil":"clash/anvil_@.ogg"
}
OFFSETS = {"splash":(2.26,6.57,10.14),"drop":(15.4,4.67,8.14),
           "wind":(.18,1.11,1.83),"air":(.77,1.64,2.11),"leaf":(2.1,10.3,17.8),
           "shade":(4.3,7.8,12.7),"torch":(.2,3.46,6.41),"burn":(1.2,4.84,11.93),
           "core":(.22,.76,1.27),"current":(.46,1.41,2.79),"shimmer":(.61,1.11,1.83)}
RAY_LEN = 1.37


@lru_cache(None)
def samples(path):
    if path.suffix == ".ogg":
        raw = subprocess.check_output([ffmpeg, "-v", "error", "-i", str(path), "-ac", "1",
                                      "-ar", str(SR), "-f", "f32le", "-"])
        return np.frombuffer(raw, "<f4").astype(float)
    with wave.open(str(path)) as w:
        assert w.getsampwidth() == 2
        out = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1)/32768
        return resample(out, w.getframerate()/SR)


def resample(x, rate):
    if rate == 1.0:
        return x
    return np.interp(np.arange(0, len(x)-1, rate), np.arange(len(x)), x)


def smooth(x, cutoff):
    # Roll off rumble and brittle high-frequency transients with padding
    # on both sides. Do this before and after playback-rate conversion.
    pad = SR//15
    v = np.pad(x, pad)
    f = np.fft.rfftfreq(len(v), 1/SR)
    eq = (f*f/(f*f + 53**2)) / (1+(f/cutoff)**6)
    return np.fft.irfft(np.fft.rfft(v)*eq, len(v))[pad:-pad]


def ramp(n):
    return np.sin(np.linspace(0, np.pi/2, n))**2


def tapered(x, first, last):
    m = min(len(x)//3, int(SR*first))
    n = min(len(x)//2, int(SR*last))
    x[:m] *= ramp(m)
    x[-n:] *= ramp(n)[::-1]
    return x


def level(x):
    length = min(len(x), int(.04*SR))
    s = np.cumsum(np.r_[0.,x*x])
    return np.sqrt(np.max(s[length:]-s[:-length])/length)


def voice(name, rate, duration, take, ray):
    path = SOURCES[name].replace("@",str(1+take))
    if "/" not in path:
        path = "sfx/"+path+".wav"
    third_groan = path=="sfx/world_column_groan_3.wav"
    if third_groan:
        path="sfx/world_column_groan_1.wav"
    x = samples(AUDIO / path)
    start = OFFSETS.get(name,(0,0,0))[take]
    if third_groan:
        start = .052
    if name=="bear":
        # Keep the snort rather than the leading silence of each field take.
        start = max(0, np.flatnonzero(np.abs(x)>.035)[0]/SR-.006)
    if name=="flare":
        start = [0.,.017,.032][take]
    j = int(start*SR)
    length = int(SR*(duration if duration else .56)*abs(rate))
    if ray and name=="rumble":
        # The column has a finite tail. Feed it back into the wind bed
        # without putting a continuous motor under the falling stone.
        x = np.r_[x,x[::-1],x]
    if ray:
        j = min(j, max(0,len(x)-length))
    clip = x[j:j+length]
    if len(clip)<int(SR*.018):
        raise ValueError(path+" too short")
    clip = smooth(clip, min(7400,7700/abs(rate)))
    y = resample(clip,abs(rate))
    if rate < 0:
        y = y[::-1].copy()
    if not ray:
        y = tapered(y,.008 if name in OFFSETS else .0017,.075)
    return y/max(.00001,level(y))


def make(recipe, role, take):
    ray = role=="ray"
    n = int(RAY_LEN*SR)
    fade = int(.21*SR)
    layers = []
    for i,row in enumerate(recipe.split(";")):
        name, *values = row.split()
        rate, delay, db, duration = (list(map(float,values))+[0.0]*4)[:4]
        if ray:
            duration = (n+fade+10)/SR
        index = (take+i+(1 if role=="impact" else 0))%3
        a = voice(name,rate,duration,index,ray)
        if ray:
            assert len(a)>=n+fade, (name,len(a))
            a = a[:n+fade].copy()
            u = ramp(fade)
            a[:fade] = a[:fade]*u+a[n:]*(1-u)
            a = a[:n]
        layers.append(np.pad(a * 10**(db/20),(int(SR*delay),0)))
    mix = np.zeros(max(map(len,layers)))
    for layer in layers:
        mix[:len(layer)] += layer
    if ray:
        # Circular filtering keeps the crossfade smooth through sample 0.
        mix = smooth(np.tile(mix,3),3450)[n:2*n]
    else:
        mix = tapered(smooth(mix,3750 if recipe.startswith("splinter ") else 3970),.0014,.044)
    target = {"cast":-18,"impact":-20,"ray":-28,"form":-24}[role]
    mix *= 10**(target/20)/level(mix)
    # A single splinter should not set the level of the whole take.
    # Attenuate excessive crests smoothly with lookahead, never hard clip.
    ceiling = 10**(-8.7/20)
    if not ray:
        radius = 53
        cut = np.minimum(1.,ceiling/np.maximum(1.e-7,np.abs(mix)))
        nearby = np.lib.stride_tricks.sliding_window_view(np.pad(cut,radius,constant_values=1),2*radius+1).min(1)
        window = np.hanning(2*radius+1)
        mix *= np.convolve(np.pad(nearby,radius,constant_values=1),window/window.sum(),mode="valid")
    mix *= min(1.,ceiling/np.max(np.abs(mix)))
    return np.rint(32767*mix).astype("<i2")


def write(name,recipe,role,take):
    pcm = make(recipe,role,take)
    file = "spells/"+name+".wav"
    with wave.open(str(AUDIO/file),"wb") as f:
        f.setparams((1,2,SR,len(pcm),"NONE","not compressed"))
        f.writeframes(pcm.tobytes())
    if role == "ray":
        options = Path(str(AUDIO/file)+".import")
        if options.exists():
            import re
            text=options.read_text("utf8")
            text=re.sub(r"edit/loop_mode=.+", "edit/loop_mode=2", text)
            text=re.sub(r"edit/loop_end=.+", f"edit/loop_end={len(pcm)}", text)
            options.write_text(text,"utf8",newline="\n")
    return file


def event(doc,files,role):
    return dict(doc=doc, files=files, bus="SFX", space="3d", db={"cast":0.0,"impact":0.0,"ray":-1.0,"form":-1.0}[role],
                ref_m=3.5,max_m=36.,max_instances=8 if role=="ray" else 5,cooldown_s=.12 if role=="impact" else .035,
                status="ready",pitch_jitter=.026,db_jitter=.6,loop=role=="ray")


def build():
    OUT.mkdir(exist_ok=True)
    schools = json.loads(Path("data/schools.json").read_text("utf8"))["schools"]
    assert list(SCHOOL)==[r["id"] for r in schools]
    table={}
    for key,(desc,cast,hit,bed) in SCHOOL.items():
        for role,recipe in [("cast",cast),("impact",hit),("ray",bed)]:
            name=key+"_"+role
            files=([write(name,recipe,role,0)] if role=="ray" else
                   [write(name+"_"+str(i+1),recipe,role,i) for i in range(3)])
            table[f"spell.{key}.{role}"]=event(key.title()+" "+role+" with "+desc,files,role)
    for key,recipe in FORM.items():
        files=[write(f"form_{key}_{i+1}",recipe,"form",i) for i in range(3)]
        table[f"form.{key}"]=event("Wand movement for "+key,files,"form")
    path = Path("data/sounds.json")
    old = path.read_text("utf8")
    first, end = old.index('  "spell.fire.cast":'), old.index('  "cast.held":')
    rows = ["  "+json.dumps(k)+": "+json.dumps(v,ensure_ascii=False) for k,v in table.items()]
    new = old[:first]+",\n".join(rows)+",\n"+old[end:]
    manifest=json.loads(new)
    assert all(manifest["events"][k]==v for k,v in table.items())
    path.write_text(new,"utf8",newline="\n")
    print(len(table),"events",sum(len(e["files"]) for e in table.values()),"files")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--ffmpeg",default="ffmpeg")
    ffmpeg=p.parse_args().ffmpeg
    build()
