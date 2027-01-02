# The bar: what a reworked spell must reach

Measured on `out/wave1/team_b.mp4` (30.7 s) and the code in `/home/user/work/fun5`. Times are seconds in the film.

## Why six are good
**Shared recipe: one whole thing, man-sized or larger, of one material, complete 0.2–0.4 s after the hit; it stays 2–8 s; somebody then DOES something with it; it ends in its own matter.**

- **Rainbow** (0–4.7). Hit at 0.2, arch whole by 0.5: 6 m long, 2.2 m high, the largest thing in the hall. He is carried over, then the caster walks over it after him: a weapon that is also a road. Warm light under one foot, cool under the other. It crumbles from one foot to the other into drops of its own seven colours.
- **Fool's Gold** (4.7–9). The hall's own table turns, gold running out from the hit in 0.4 s with the grain still showing. A 1.2 s wait in which everyone sees the danger. One shot: big gold table pieces, not dust; he is thrown about 2 m with his sleeve on fire; the gold lies there afterwards.
- **Smoke Lid** (9–13.2). A 3 m disc rises through him in 0.4 s and cuts the picture in two: headless robes below, hats afloat above. The caster walks in and his hat lifts too, so it is a rule of the room, not a trick on one man. Nobody is stopped; only what can be seen changes.
- **Amber Statue** (13.2–17). His exact pose and folds, grown from the hem up in 0.22 s. He leans out of himself and the two stand side by side: before and after in one still. Warm light on the floor. It is cover: the next block bursts it and he stands unharmed behind.
- **Late Light** (23.8–26.9). One pearl figure each 0.25 s. His own running draws it, so it is different every time, and it shows his mistake (where he was) as a target.
- **Black Sun** (26.9–30.7). Lamps die one by one, a 2.2 m disc opens, and its rim becomes THE light: all shadows turn. Then a readable threat: for 0.6 s the rim shrinks, the caster turns his back, one ring of white fire. Best arrival, life and end of all.

Their flaws, not to be copied: the rider stands stiff, and a flat block blinks over his head; gold away from light looks like olive plastic, and the false table is never told from the true one; a hat floats exactly over its owner's head, so it looks worn, and the lid's end is not shown; the first pearl figures clump (0.3 m apart is less than a body), one head is burnt out white, the blow to an old figure cannot be followed, and the fold falls into loose bits; the promised black cut-outs never appear, as the sun lights the hall brighter than before.

## Why two fail
- **Pea and Boulders** (20.7–23.8). The joke needs two things compared, one after the other; all arrives within about 0.3 s (16 m/s from 8 m). The pea (6 cm) flies inside a boulder's picture, so nobody sees it. The boulders are under 2 m across, flat pastel balls that burst into white dots. The hat is already on the floor when the camera looks. The shock ring is edge-on: a white stick. The largest solid things are two paving slabs that are not the spell's. From 21.6 on nothing is left to see.
- **Sundial** (17–20.6). Nothing is made: a copper dashed outline lies on top of a larger, darker real shadow. Then he grows from about 200 to 220 pixels, 10%, and has lost his hat, so he looks no taller. The code scales each limb about its own middle (1.4) but leaves the joints, and adds at most 19% weight: he gets fat, not big, and can do nothing new. Nobody beside him to compare; a ring of dots for 2.5 s; no end. And the film had hidden the hall's lamps and brought its own.

## The test (yes or no, on paper)
Questions 1–5 must all be yes, and at least 8 of the 10.

1. **Thing.** Is there ONE thing, as large as a man or larger, that you can point at from 15 m and name in two words?
2. **Still.** Would a silent still from its middle say which spell it is by shape and material, not by tint?
3. **Time.** Is it recognisable within 0.5 s of the hit, and there for 2 s or more?
4. **Order.** One cause, then one result, at least 0.5 s apart, both in one picture, nothing else competing?
5. **Both men.** Can you write one sentence for each wizard: "now he can / cannot …", true only while it lives?
6. **Next act.** Does something a player then does (run, shoot, step in, look away) get a large, visible answer from it?
7. **End.** Does it end by itself and also when broken, in one beat, in its own matter?
8. **Matter.** Is it a full body of one material (or a real thing or man of the hall changed) that lights, darkens or blocks the hall, with no outlines, dots or arrows doing the work?
9. **Size of change.** Is the change twice, a metre, or a whole body, beside something of known size?
10. **Counter.** Can the foe see from the thing itself what to do, at least 0.4 s before it costs him anything?

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| Rainbow, Gold, Amber, Black Sun | y | y | y | y | y | y | y | y | y | y |
| Smoke Lid | y | y | y | y | y | y | not shown | y | y | y |
| Late Light | y | y | y | y | y | unclear | y | y | y | y |
| Pea and Boulders | n | n | n | n | n | n | n | n | y | n |
| Sundial | n | n | y | n | n | y | n | n | n | y |

Then name its kind. Impressive: the thing itself is the event, no gag added. Funny: the joke is the rule of the thing (hats float), seen twice. "His hat flies off" is never the moment.

## Ready blocks (in `scripts/duel/pairs/` unless a path is given)
- **Solid thing laid in pieces, waits for free room, can be ridden and broken:** `rainbow_arch.gd` `lay`, `_free`, `_ride`, `struck`, `drop`.
- **Exact figure of a wizard in any glass:** `light_print.gd` `place`, `show_as`, `thin`. Solid, breakable: `amber_statue.gd` `stand`, `struck`, `burst`. A trail whose hits reach him: `late_image.gd` `follow`, `meets`, with `stale_light.gd` `cross_piece`, `intercept` (catches any flying shot).
- **A real thing of the hall in a new skin, then blown up:** `gilt.gd` `gild`, `_answer`; finder `fool_plate.gd` `_things`; `scripts/game/breakable.gd` `collapse`; the spell's own things: `_cast_metal`.
- **Blast that burns, throws and spares whoever has cover:** `fool_plate.gd` `_fan`. **True throw:** `true_push.gd` `launch`, `drive` (ceiling 9 m/s).
- **The hall's light as material:** `snuffer_lamps.gd` `fixtures`, `claim`, `release`; `black_sun.gd` `open`, `step`, one shadow-casting light; fair dazzle `dark_adapt.gd` `look_at_me`, `_dazzle`.
- **Sheet that hides sight, and hats as boats:** `smoke_lid.gd` `_cuts`, `obscures`, `_lift_hats`, `_sail`; `scripts/ordan/wizard_hat.gd` `fly`.
- **Basics:** `pair_forms.gd` `throw_body`, `blow`, `carry`, `spot_ahead`, `fling`, `splash` (160 bits), `glows` (3 lights); `RuneTrap.claim_control` for the one control.
- **Missing:** a wizard who truly grows. `measure_body.gd` `begin` only fattens limbs; build that first for every size spell.

## Cheap tricks that looked poor
Dashed outlines and rings of dots at the feet. Rings seen edge-on. Flat pastel balls with no light or shade. A tiny shot as the star. Three things at once. Confetti as the only result. Floor slabs jumping up by themselves. A small change held for a long time. Two seconds of a man getting up. A cause outside the picture or moved by nobody. A moment that works only with a prop or lamp the film brought.

## What the independent mute judge taught us (wave 1, 24 pairs)
- The man struck must REACT (hands, head, feet, stagger) in the second after the blow; a fine picture over a man who stands still is half a spell.
- Every film ends on a consequence, not on empty rings or a man lying still; no second with nothing in it.
- Copies of one idea beside each other (see-through figures: Amber Statue, Late Light, Frozen Dead) weaken all of them.
- A spell that cannot find its place says so (small fizzle) and first tries the other side and a higher place.
- A raised Ward holds everything, pushes and Runes included, unless the spell's own text says otherwise.
- From one cast nobody is out of the fight longer than 3.4 s, and no single cast kills a healthy man: try 17 casts, not two.
- The best of the 24, as the bar: Time Crown, Wall Wrestler, Effigy, Frozen Dead, Pure Edge, the fish in Carousel.
