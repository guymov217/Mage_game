#!/usr/bin/env python3
"""ElevenLabs Music request bodies for Ordan (docs/style/music_brief.md, section 7).

One definition per piece -> tools/music/elevenlabs/<piece>.json, each holding:
  - "composition_plan": the chunk plan (sections, durations, styles to include and exclude),
  - "prompt": the plain-prompt fallback (used with force_instrumental=true and music_length_ms),
  - "music_length_ms": the total length,
  - "loop": the bar grid the loops are cut on (bpm, beats per bar, bars per loop, section starts).
The request wrapper (endpoint, model, output format) is in the brief; CREDITS.md records what was sent.
Run: python3 tools/music/el_plans.py   (writes the JSON files and prints a summary)
"""
import json
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "elevenlabs")

# Excluded everywhere (brief 2.4 and 7.1). No voices at all: a sung or hummed human voice from a
# generator would be an AI human voice, which Ordan never ships.
NEG = [
    "vocals", "lyrics", "singing", "choir", "humming", "spoken word", "voice",
    "epic trailer", "braams", "hybrid trailer percussion", "taiko ensemble", "cymbal crashes",
    "cymbal swells", "risers", "orchestral hits", "drum kit", "rock drums", "EDM", "dubstep",
    "synth lead", "electric guitar", "chiptune", "8-bit", "cartoon", "comedic", "celesta",
    "music box", "glockenspiel", "sleigh bells", "whimsical waltz", "fairy tale", "Christmas",
    "Celtic jig", "tavern", "bagpipes", "new age", "lo-fi",
]

PALETTE = [
    "instrumental", "modal chamber folk orchestra", "handcrafted", "nocturnal",
    "dry intimate stone hall", "great production quality",
]

BATTLE_NEG = NEG + ["busy high strings", "bright shimmering pads", "constant snare", "fade out"]


def chunk(name, ms, styles, neg_extra=(), directions="", adherence="high"):
    text = "[" + name + "]"
    if directions:
        text += "\n{" + directions + "}"
    return {
        "text": text,
        "duration_ms": int(round(ms)),
        "positive_styles": list(styles),
        "negative_styles": list(neg_extra),
        "context_adherence": adherence,
    }


MAPS = []   # (piece, bpm, key_a, key_f): each map's stings are made in its own key and tempo


def battle(piece, bpm, beats, beat_ms, key_a, key_f, sec_bars, end_bars, loop_bars,
           first, a_dir, b_styles, b_dir, f_styles, f_dir, end_dir, prompt):
    MAPS.append((piece, bpm, key_a, key_f))
    bar_ms = beats * beat_ms
    sec_ms = sec_bars * bar_ms
    end_ms = max(3000, end_bars * bar_ms)
    neg = BATTLE_NEG
    chunks = [
        chunk("Layer A: probing", sec_ms, PALETTE + [key_a, "%g BPM" % bpm] + first, neg, a_dir),
        chunk("Layer B: exchange", sec_ms, [key_a, "%g BPM" % bpm] + b_styles, neg, b_dir),
        chunk("Final Test: the ward goes out", sec_ms, [key_f, "%g BPM" % bpm] + f_styles, neg, f_dir),
        chunk("Ending", end_ms, [key_f, "short decisive final cadence", "clean stop"], neg, end_dir),
    ]
    total = sum(c["duration_ms"] for c in chunks)
    return piece, {
        "composition_plan": {"chunks": chunks},
        "prompt": prompt,
        "music_length_ms": int(total),
        "loop": {
            "bpm": bpm, "beats_per_bar": beats, "bar_ms": bar_ms, "loop_bars": loop_bars,
            "section_bars": sec_bars,
            "sections_start_ms": {"A": 0, "B": sec_ms, "final": 2 * sec_ms, "ending": 3 * sec_ms},
        },
    }


PIECES = []

# ---- Main theme: D dorian, 75 BPM, 4/4, bar 3200 ms, 44 bars = 140.8 s ----
BAR = 3200
theme_chunks = [
    chunk("Intro: night court", 4 * BAR, PALETTE + [
        "D dorian", "75 BPM", "solo tuned stone chimes", "low bowed drone on D and A",
        "sparse", "spacious", "mysterious but warm"],
        NEG, "single stone chime notes far apart, a low bowed drone fades in, no melody yet"),
    chunk("Theme A1", 8 * BAR, [
        "D dorian", "75 BPM", "solo bowed nyckelharpa melody", "hammered dulcimer ostinato",
        "low strings drone", "memorable original folk-like melody", "the melody leaps up a fifth "
        "then leans on the bright sixth"], NEG,
        "the main melody enters on a bowed folk fiddle with sympathetic strings, gentle plucked "
        "ostinato in a 3+3+2 pulse"),
    chunk("Theme A2", 8 * BAR, [
        "D dorian", "alto flute answers the melody", "bass clarinet counter-line",
        "frame drum enters softly", "3+3+2 rhythm", "warmer, fuller"], NEG,
        "the melody repeats on alto flute with a low woodwind counter-line, a hand frame drum "
        "walks in"),
    chunk("Theme B: the duel", 8 * BAR, [
        "D minor", "tension", "col legno low strings", "muted horn calls",
        "driving 3+3+2 ostinato", "rising energy", "restrained, not epic"], NEG,
        "the mode darkens, rhythm tightens, short muted horn calls answer each other like two "
        "duellists"),
    chunk("Theme A3: the academy", 8 * BAR, [
        "D dorian", "full chamber orchestra", "melody in horns and cellos in unison",
        "hammered dulcimer running eighths", "noble", "proud", "forte but intimate"], NEG,
        "the main melody returns in full, horns and cellos together, the dulcimer runs underneath"),
    chunk("Tail: loopable night", 8 * BAR, [
        "D dorian", "calm", "low bowed drone", "solo stone chimes", "fragments of the melody on "
        "nyckelharpa", "seamless loop", "steady level", "no fade out"], NEG + ["fade out"],
        "return to the night court texture, fragments of the melody, ends where it began so it "
        "can loop"),
]
PIECES.append(("theme", {
    "composition_plan": {"chunks": theme_chunks},
    "prompt": (
        "Instrumental main theme for Ordan, a night academy of duelling wizards in a handcrafted "
        "voxel world of stone courtyards, wood and paper libraries and candlelit towers. D dorian, "
        "75 BPM, 4/4, about 2 minutes 20 seconds. A chamber folk orchestra, crafted and "
        "characterful: a bowed nyckelharpa (folk fiddle with sympathetic strings) carries an "
        "original, memorable modal melody that leaps up a fifth and leans on the bright dorian "
        "sixth before falling back; hammered dulcimer ostinato in a 3+3+2 pulse; low strings and "
        "a soft drone; alto flute and bass clarinet; a hand frame drum; tuned stone chimes. Form: "
        "a sparse night intro of stone chimes and drone; the melody on nyckelharpa; the melody "
        "on alto flute with a bass clarinet counter-line; a darker, tighter middle where muted "
        "horn calls answer each other like two duellists; the melody in full on horns and "
        "cellos, noble and proud but intimate; then a calm loopable tail of drone, stone chimes "
        "and melody fragments with no fade out. Dry, close stone-hall sound. No vocals, no choir, "
        "no humming, no lyrics. Not an epic trailer: no braams, no taiko, no cymbal crashes, no "
        "risers. No celesta, music box or whimsical waltz, no fairy-tale twinkle, no Celtic jig "
        "or tavern feel, no synths, no chiptune."),
    "music_length_ms": 44 * BAR,
    "loop": {"bpm": 75, "beats_per_bar": 4, "bar_ms": BAR, "loop_start_bar": 37, "loop_bars": 8},
}))

# ---- Battle music, one per map (brief section 6) ----
PIECES.append(battle(
    "courtyard", 128, 4, 468.75, "D dorian", "D minor", 16, 4, 8,
    ["fencing duel", "half-time feel", "plucked hammered dulcimer ostinato in 3+3+2",
     "pizzicato cellos and basses", "low bassoon", "tense", "poised", "sparse middle register"],
    "deliberate and poised like two fencers circling, half-time feel, a plucked 3+3+2 ostinato, "
    "every fourth bar the ostinato stops for a beat",
    ["full-time feel", "frame drum in 3+3+2", "cellos spiccato", "melody in low cellos",
     "bassoon counter-line", "focused", "rhythmic exchange"],
    "spell exchange, the rhythm locks in, the melody moves to the low cellos, quick answers "
    "between plucked strings and low winds",
    ["darker", "relentless", "sixteenth-note low string ostinato", "low trombones",
     "short timpani strokes", "no pauses", "exposed", "intense but uncluttered"],
    "the protective ward goes out, the music darkens and drives without pause, low brass "
    "states the melody slowly underneath",
    "two decisive low chords",
    "Instrumental battle music for a wizard duel in a moonlit marble courtyard with a fountain, "
    "Ordan night academy, handcrafted voxel world. D dorian, 128 BPM, 4/4, 3+3+2 accents. "
    "Chamber folk orchestra: plucked hammered dulcimer ostinato, pizzicato cellos and basses, "
    "low bassoon, frame drum, low trombones. Three parts of 30 seconds that share tempo and "
    "key: (1) probing, half-time feel, poised like circling fencers, the ostinato stops for a "
    "beat every fourth bar; (2) exchange, full-time, cellos spiccato carry a modal melody that "
    "leaps a fifth and leans on the sixth, frame drum in 3+3+2; (3) the final test, D minor, "
    "relentless sixteenth-note low strings, low trombones state the melody slowly, short "
    "timpani strokes. Ends with two decisive low chords. Keep the middle register sparse and "
    "leave room for sound effects. No vocals, no choir, no cymbals, no drum kit, no trailer "
    "braams or risers, no celesta, no synth leads, no chiptune, no Celtic jig.",
))
PIECES.append(battle(
    "library", 96, 4, 625, "G dorian", "G minor", 12, 2, 8,
    ["scholarly suspense", "two-voice fugato", "bassoon and bass recorder", "staccato low piano",
     "pizzicato strings", "soft brushed frame drum like turning pages", "wood and paper",
     "sparse middle register"],
    "a hushed library at night, a bassoon states a modal subject and a bass recorder answers it "
    "in canon, staccato low piano and brushed frame drum like pages",
    ["fugato gains a third voice in cellos", "rising stepwise ladder figures in pizzicato",
     "low marimba", "nervous energy", "focused"],
    "the fugato thickens, ladder-like rising pizzicato lines climb one step each bar, low "
    "marimba ticks like a scholar's pen",
    ["G minor", "the library burns", "stretto entries", "tremolo low strings", "low trombone pedal",
     "short timpani strokes", "urgent", "intense but uncluttered"],
    "fire in the stacks, the subject enters every bar in stretto over tremolo low strings and a "
    "low brass pedal",
    "the subject one last time in octaves, a final stop",
    "Instrumental battle music for a wizard duel in a great night library of wooden shelves, "
    "paper, balconies and ladders, Ordan academy, handcrafted voxel world. G dorian, 96 BPM, "
    "4/4. Woody chamber ensemble: bassoon, bass recorder, staccato low upright piano, pizzicato "
    "strings, low marimba, a brushed frame drum like turning pages. Three 30-second parts in "
    "the same tempo and key: (1) hushed scholarly suspense, a two-voice fugato on an original "
    "modal subject; (2) the fugato gains cellos, rising pizzicato ladder figures, nervous "
    "energy; (3) the final test, G minor, the library burns: stretto entries every bar over "
    "tremolo low strings and a low trombone pedal, short timpani strokes. Ends with the subject "
    "in octaves and a clean stop. Keep the middle register sparse for sound effects. No vocals, "
    "no choir, no cymbals, no drum kit, no harpsichord baroque pastiche, no trailer braams, no "
    "celesta, no synths, no chiptune.",
))
PIECES.append(battle(
    "frozen_lake", 64, 4, 937.5, "A minor", "A phrygian", 8, 1, 4,
    ["cold", "wide", "static frozen pedal tones", "harp low sixteenth arpeggios", "bowed psaltery",
     "contrabass harmonics", "still air", "sparse middle register"],
    "frozen stillness, long low pedals, a quiet low harp arpeggio in sixteenths, a bowed "
    "psaltery holds the melody",
    ["the pedal cracks into repeated short notes", "pizzicato", "low clarinet", "thaw",
     "slowly building motion"],
    "the ice begins to crack: held notes break into repeated short notes, motion grows",
    ["A phrygian", "melting into flowing water", "flowing low harp and pizzicato sixteenths",
     "low brass swells", "urgent", "intense but uncluttered"],
    "the lake breaks: flowing sixteenths in low harp and pizzicato strings, low brass swells, "
    "the dark flat second",
    "one low held chord, cut clean",
    "Instrumental battle music for a wizard duel on a frozen lake at night, Ordan academy, "
    "handcrafted voxel world. A minor, 64 BPM, 4/4. Sparse and wide: low harp arpeggios in "
    "sixteenths, bowed psaltery melody, contrabass harmonics, low clarinet, pizzicato strings. "
    "Three 30-second parts in one tempo and key: (1) frozen stillness, long low pedal tones; "
    "(2) the ice cracks, held notes break into repeated short notes; (3) the final test, A "
    "phrygian, the lake melts into flowing sixteenths with low brass swells. Keep the high and "
    "middle registers sparse, no glassy shimmer, no high bells. No vocals, no choir, no "
    "cymbals, no trailer braams, no celesta, no synths, no chiptune.",
))
PIECES.append(battle(
    "alchemy_lab", 72, 2, 833.333, "C mixolydian", "C dorian", 18, 3, 12,
    ["6/8 bubbling", "staccato bassoon arpeggios", "pizzicato cellos", "plucked kalimba accents",
     "low clarinet", "mischievous danger", "hemiola", "sparse middle register"],
    "bubbling 6/8 figures in staccato bassoon and pizzicato cellos, rare plucked kalimba "
    "accents, mischievous and careful",
    ["hemiola 3 against 2", "contrabass doubling", "frame drum", "reaction building",
     "focused"],
    "the reaction builds, hemiola against the 6/8, the bass doubles the bubbling line",
    ["C dorian", "boiling over", "off-beat low trombone stabs", "driving 6/8", "acrid",
     "intense but uncluttered"],
    "the mixture boils over: driving 6/8, off-beat low trombone stabs, darker mode",
    "a final pop and stop",
    "Instrumental battle music for a wizard duel in a night alchemy laboratory of bottles, oil "
    "and acid, Ordan academy, handcrafted voxel world. C mixolydian, 6/8 at 72 dotted-quarter "
    "beats per minute. Staccato bassoon arpeggios, pizzicato cellos, low clarinet, rare plucked "
    "kalimba accents, frame drum, low trombones. Three 30-second parts in one tempo and key: (1) "
    "bubbling and mischievous; (2) the reaction builds with hemiola; (3) the final test, C "
    "dorian, boiling over with off-beat low trombone stabs. Keep the middle register sparse. No "
    "vocals, no choir, no cymbals, no flamenco, no trailer braams, no celesta, no synths, no "
    "chiptune, no comedy.",
))
PIECES.append(battle(
    "greenhouse", 120, 4, 500, "F lydian", "F major", 15, 2, 10,
    ["organic growth", "additive ostinato growing one note per bar", "low marimba", "folk harp",
     "clarinet melody", "warm humid night", "pizzicato", "sparse middle register"],
    "a growing ostinato that adds one note each bar on low marimba and folk harp, a clarinet "
    "melody, warm and humid",
    ["strumstick", "cellos", "the growth speeds up", "vines climbing", "focused"],
    "the vines climb: the ostinato thickens, plucked strumstick and cellos join",
    ["F major", "overgrown", "driving sixteenth plucks", "horn calls", "urgent",
     "intense but uncluttered"],
    "everything overgrows: driving plucked sixteenths, horn calls state the melody",
    "a final open chord, cut clean",
    "Instrumental battle music for a wizard duel in a night greenhouse full of plants under a "
    "glass roof, Ordan academy, handcrafted voxel world. F lydian, 120 BPM, 4/4. Low marimba, "
    "folk harp, clarinet, plucked strumstick, cellos, horns. Three 30-second parts in one tempo "
    "and key: (1) an additive ostinato that grows one note each bar, warm and humid; (2) the "
    "growth speeds up, vines climbing; (3) the final test, F major, overgrown, driving plucked "
    "sixteenths and horn calls. No glass or bell shimmer (the roof must be heard breaking), no "
    "vocals, no choir, no cymbals, no trailer braams, no celesta, no synths, no chiptune.",
))
PIECES.append(battle(
    "graveyard", 80, 4, 750, "D minor", "D phrygian", 12, 1, 8,
    ["fog", "dread", "low heartbeat timpani", "contrabass sul tasto", "slow low cello clusters",
     "distant bass recorder", "sparse", "sparse middle register"],
    "fog over old graves, a soft low heartbeat on timpani, slow low cello clusters, a distant "
    "bass recorder melody fragment",
    ["pizzicato eighths", "the heartbeat quickens", "low bassoons", "creeping"],
    "the dead stir: pizzicato eighths creep in, the heartbeat quickens",
    ["D phrygian", "the flat second", "low trombones", "insistent pulse", "dark",
     "intense but uncluttered"],
    "the fog lifts and everything is seen: the heartbeat moves between D and E flat, low "
    "trombones",
    "one low toll, cut clean",
    "Instrumental battle music for a wizard duel in the founders' graveyard in fog at night, "
    "Ordan academy, handcrafted voxel world. D minor, 80 BPM, 4/4. A soft low timpani "
    "heartbeat, contrabass sul tasto, slow low cello clusters, distant bass recorder, low "
    "bassoons, low trombones. Three 30-second parts in one tempo and key: (1) fog and dread; (2) "
    "the dead stir, pizzicato eighths and a quickening heartbeat; (3) the final test, D "
    "phrygian, the heartbeat moves between D and E flat, low trombones. No xylophone bones, no "
    "horror stingers, no organ, no vocals, no choir, no cymbals, no trailer braams, no synths.",
))
PIECES.append(battle(
    "observatory", 120, 4, 500, "B flat lydian", "B flat major", 15, 2, 10,
    ["open night sky", "vertigo", "horns in open fifths", "floating without bass",
     "low harp", "wind-like bowed strings", "starry but restrained", "sparse middle register"],
    "an open roof under the stars, horns in open fifths, the music floats with no bass, low harp "
    "figures",
    ["the bass enters", "3+3+2 low strings", "frame drum", "storm gathering", "focused"],
    "the bass enters, 3+3+2 low strings, a storm gathers",
    ["B flat major", "storm", "driving low strings", "low trombones", "short timpani strokes",
     "intense but uncluttered"],
    "the storm breaks over the dome: driving low strings, the melody in low brass",
    "a final open fifth, cut clean",
    "Instrumental battle music for a wizard duel on an observatory roof under a night storm, "
    "Ordan academy, handcrafted voxel world. B flat lydian, 120 BPM, 4/4. Horns in open fifths, "
    "low harp, low strings, frame drum, low trombones. Three 30-second parts in one tempo and "
    "key: (1) open sky and vertigo, floating with no bass; (2) the bass enters, 3+3+2 low "
    "strings, a storm gathers; (3) the final test, B flat major, the storm breaks, driving low "
    "strings. No thunder sounds, no cymbals, no vocals, no choir, no trailer braams, no "
    "celesta, no synths, no chiptune.",
))
PIECES.append(battle(
    "upside_hall", 128, 4, 468.75, "D dorian", "D minor", 16, 2, 8,
    ["disorienting", "mirror counterpoint", "melody and its upside-down inversion together",
     "bassoon and cellos in contrary motion", "pizzicato", "reversed swells", "playful danger",
     "sparse middle register"],
    "a hall where gravity flips: a melody and its mirror image move in contrary motion, "
    "bassoon up while cellos go down",
    ["the voices swap registers", "spiccato strings", "frame drum", "focused"],
    "the voices swap registers as if turned upside down, spiccato strings",
    ["D minor", "relentless", "contrary-motion sixteenths", "low trombones", "intense but "
     "uncluttered"],
    "the final test: contrary-motion sixteenths, low trombones",
    "a mirrored final cadence",
    "Instrumental battle music for a wizard duel in a hall where gravity flips upside down "
    "every 30 seconds, Ordan academy, handcrafted voxel world. D dorian, 128 BPM, 4/4. Mirror "
    "counterpoint: a melody and its upside-down inversion together, bassoon and cellos in "
    "contrary motion, pizzicato, reversed swells. Three 30-second parts in one tempo and key: "
    "(1) disorienting and playful-dangerous; (2) the voices swap registers; (3) the final test, "
    "D minor, relentless contrary-motion sixteenths and low trombones. No vocals, no choir, no "
    "cymbals, no trailer braams, no celesta, no synths, no chiptune, no comedy.",
))
PIECES.append(battle(
    "clock_room", 60, 5, 1000, "G mixolydian", "G dorian", 8, 1, 6,
    ["5/4", "interlocking mechanical ostinati", "gears of 3, 4 and 5 notes", "pizzicato",
     "low harpsichord", "plucked psaltery", "pendulum bass", "sparse middle register"],
    "a clock room of gears, 5/4 at one beat per second, interlocking plucked ostinati of 3, 4 "
    "and 5 notes, a pendulum bass swinging",
    ["more gears engage", "bassoon", "cellos spiccato", "focused"],
    "more gears engage, the interlocking grows denser",
    ["G dorian", "gears at double speed", "low trombones on downbeats", "urgent",
     "intense but uncluttered"],
    "the gears run at double speed, low trombones on the downbeats",
    "all gears stop on one beat",
    "Instrumental battle music for a wizard duel in a giant clock room with turning gears and a "
    "huge pendulum, Ordan academy, handcrafted voxel world. G mixolydian, 5/4 at 60 BPM. "
    "Interlocking plucked ostinati of 3, 4 and 5 notes (pizzicato, low harpsichord, plucked "
    "psaltery), a pendulum bass, bassoon, cellos, low trombones. Three 40-second parts in one "
    "tempo and key: (1) the gears turn; (2) more gears engage; (3) the final test, G dorian, "
    "double speed. No ticking woodblocks, no cuckoo or toy sounds, no vocals, no choir, no "
    "cymbals, no trailer braams, no celesta, no synths, no chiptune.",
))
PIECES.append(battle(
    "abyss_bridge", 96, 4, 625, "A phrygian", "A locrian", 12, 2, 8,
    ["vast depth", "vertigo", "deep tuba and contrabass pedal", "echo canon between left and "
     "right", "harp and psaltery", "solo violin low register", "wind-like", "sparse middle register"],
    "a wooden bridge over an abyss, a deep low pedal, a harp figure echoed three eighths later "
    "on the other side like a portal",
    ["the echoes multiply", "low strings ostinato", "frame drum", "focused"],
    "the echoes multiply between the portals, low strings join",
    ["A locrian", "the floor drops", "driving low strings", "low trombones", "urgent",
     "intense but uncluttered"],
    "the floor drops: the fifth falls, driving low strings and low trombones",
    "a final low unison, cut clean",
    "Instrumental battle music for a wizard duel on a wooden bridge over an abyss between two "
    "portals, Ordan academy, handcrafted voxel world. A phrygian, 96 BPM, 4/4. A deep tuba and "
    "contrabass pedal, harp and psaltery figures echoed three eighths later on the other side, "
    "a solo violin in its low register, low strings, frame drum, low trombones. Three 30-second "
    "parts in one tempo and key: (1) vast depth and vertigo; (2) the echoes multiply; (3) the "
    "final test, A locrian, the floor drops. No vocals, no choir, no cymbals, no trailer "
    "braams, no celesta, no synths, no chiptune.",
))

# ---- Round-end stings: one pair per map, in that map's key and tempo (a shared pair would be out of key and
# tempo on most maps: the library is G dorian at 96 BPM, the courtyard D dorian at 128) ----
for piece, bpm, key_a, key_f in MAPS:
    for name, styles, direction, prompt in [
        ("sting_win_" + piece,
         ["instrumental", key_a, "%g BPM" % bpm, "short victory sting", "plucked dulcimer and cellos",
          "rising fifth then the sixth", "open luminous final chord", "handcrafted", "great production quality"],
         "a quick rising flourish that lands on a bright open chord and rings briefly",
         "Instrumental 6-second victory sting for a wizard duel, %s, %g BPM: a quick plucked rising flourish on "
         "dulcimer and cellos, a leap up a fifth to the sixth, landing on an open luminous chord on the tonic that "
         "rings briefly. No vocals, no cymbals, no trailer hit, no fanfare cliche, no synths." % (key_a, bpm)),
        ("sting_lose_" + piece,
         ["instrumental", key_f, "%g BPM" % bpm, "short defeat sting", "low cellos and bassoon",
          "falling line", "dark unresolved final chord", "handcrafted", "great production quality"],
         "the same flourish turned downward, ending on a dark unresolved low chord",
         "Instrumental 6-second defeat sting for a wizard duel, %s, %g BPM: the flourish turned downward on low "
         "cellos and bassoon, ending on a dark unresolved low chord on the tonic with the flat sixth. No vocals, "
         "no cymbals, no trailer hit, no comedy trombone, no synths." % (key_f, bpm)),
    ]:
        PIECES.append((name, {
            "composition_plan": {"chunks": [chunk("Sting", 6000, styles, NEG, direction)]},
            "prompt": prompt,
            "music_length_ms": 6000,
        }))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, body in PIECES:
        path = os.path.join(OUT, name + ".json")
        with open(path, "w") as f:
            json.dump(body, f, indent=1)
            f.write("\n")
        n = len(body["composition_plan"]["chunks"])
        print("%-14s %6.1f s  %d chunks  prompt %d chars" % (
            name, body["music_length_ms"] / 1000.0, n, len(body["prompt"])))
    total = sum(b["music_length_ms"] for _, b in PIECES) / 1000.0
    print("total %.1f s (%.1f min)" % (total, total / 60.0))


if __name__ == "__main__":
    main()
