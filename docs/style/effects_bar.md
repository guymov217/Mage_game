# Ordan effects bar

What the effects critic judges every visual and sound effect against. An effect ships when it passes every line, or
when Guy accepts a written exception.

## Read
- Readable in 0.5 s at duel distance (12 m) from the foe's own camera, and from the caster's magister view.
- One school = one shape language and one hue family (data/schools.json colours, colourblind-safe). Fire flickers and
  rises, water arcs and splashes, earth is heavy and chunky, air is thin streaks and distortion, ice is crisp shards
  and sparkle, telekinesis is smooth violet ripples and bending. Two schools must never be confused at a glance.
- Value contrast first, hue second: the effect separates from the night-blue stone by brightness; the core is the
  brightest point, the falloff is soft but bounded. Magic is the only saturated thing on screen.

## Shape and motion
- Every cast has anticipation (gather), release (a clear frame where it leaves the wand), travel, impact (a peak frame,
  hitstop where the doc asks), and dissipation (a tail that tells what happened: smoke, steam, frost, dust, embers).
- No muddy additive blobs, no uniform round particles, no flat billboards facing the camera from the side, no popping
  in or out (fade or scale over a few frames), no noise-only "sparkle soup".
- Size and charge read: a Great spell is visibly bigger, brighter and slower to build than a small one.
- Effects light the world (a bounded number of lights) and leave marks where the doc says (scorch, wet, frost, cracks).

## Sound
- Every effect has a sound in sync with its key frame (release, impact) within 1-2 frames.
- Sound shape matches the picture (a heavy earth impact is low and dry, ice is bright and crisp, fire breathes).
- Levels sit in the mix: voices (the quiet mumble) remain audible over the drawing hum; nothing clips.

## Performance and correctness
- Within the frame budget with two fine-look wizards (the phase's perf test); deterministic where it touches physics.
- Works for the left-handed caster, under the foe's camera, at night lighting, and at low graphics without turning ugly.

## How the critic works
- It never built the effect. It looks at stills, contact sheets of the videos (5-10 fps through the key moments),
  crops at 2x, and spectrograms, from the caster's, the foe's and a side camera.
- It scores each effect 1-5 on: readability, school identity, shape/motion, timing, contrast, polish, sound sync.
  Anything under 4 is a finding with a concrete fix (what to change, by how much).
- Builder fixes, critic re-judges, until every score is 4+ or the remaining gap is reported to Guy.
