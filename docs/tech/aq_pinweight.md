# Pinweight (Metal then Size)

Based on the metal subject and size payload in `data/interactions.json` at
`5fc742c4`. This branch adds one order. It makes no change to the pair count
or certification record.

Draw horseshoe then less-than. Flick for a steel rivet, hold through the ring
for a feeding press, or reverse the second glyph to enlarge the target.
Burst splits the impulse across three slugs. Wall hangs a rack, Nova fires
outward at nearby enemies, Rune fires from the floor, Raise chases along the
ground and Imbue grows the wearer until the coat sheds at the attacker.
Orange jaws close and turquoise jaws open. The three quiet cues reuse
blade_air, chunk_marble_m and cast_perfect_bell.

## Contact and limits

A swept 0.8 kg piece reserves one blunt hit per victim. The same piece enters
the ordinary lodge and knock-out cycle after the wound receipt. A wizard
needs surviving flesh at the hub or leading rim. A creature needs the
director's receipt and a surviving cell on the struck section. The iron has
its own frame. Native thin-part breakage can still snap the projecting end.
Lightning bends a flight or frees the victim. Size contact releases the lease.

The shared Size rule scales wizard limb drawings (0.5 or 1.4) and adjusts
mass within its usual bounds. Joints, colliders and camera keep their frames.
Creature skin takes the shared partial scale. Rune uses the shared foot rule
(struck part and available shins, no whole creature skin scale). The pin
applies a 2.4 kg load, brakes movement and pulls the hands towards the weight.
The opposite direction skips that load and brake. Escape uses shared control
and a 1.05 s base window, longer for Burst and Ray, bounded by the powered
lodge duration. Holding Ray feeds more iron without renewing control or damage.
A hard knock, counter or lost anchor can end control early.

## Evidence

Godot 4.7.2 headless at 120 Hz with isolated saves. The seven registered
`test_pairs_pinweight` cases passed in 220.244 s of case time. The physics
gate floor rises from 5028 to 5035. The paid form sweep covered all eight
endings against a duel wizard and a moving alchemy toad. Tests also cover
the second seat, Ward, bot choices, ally and immunity, both counters, reversed
Size, prior control, cooldown, interruption, death and physical removal.
Counter tests inject the school contact through the pair dispatcher. Imbue
uses a director strike and a stray-debris control.

The wizard Bolt took 24 voxels and spent 26 of 42 N s. The held Ray spent
16.9 of 27 N s. A separate Bolt followed the same wounded limb for 12 steps
at unchanged mass and length, then fell free with one wound and no new
solid blow. The real hold signal distinguished Ray from the same flick.
`--probe pair_first_draw pinweight 3` gave 24/24 exact paid launches in
138.177 s, with noise 0.16, 0.28 and 0.40 per ending and no retries.

These are fixed-step simulations. Concurrent cloud runs reached 12.38 ms
per step on Bolt. Live frame rate, audio balance and visual readability
still need human review. No media or full physics-gate claim accompanies
this branch.

The combined Pinweight and Splinter gate passed 13/13 in 425.515 s including
lock wait. Full pure logic ran for 748.185 s. All 528 methods printed OK
but the compile guard failed the run. An isolated `rune_sigil` run on the
clean base reproduced the identical seven diagnostics starting with missing
`Save` in `scripts/ordan/courtyard.gd` line 243. The AP dependency chain
is unchanged here.

With the other suites idle, the wizard sweep passed again in 51.154 s
(76.813 s including startup). Form means ran from 5.25 to 6.35 ms per step.
Bolt averaged 5.84 ms and held Ray 6.35 ms.
