# Earth Tether and Strut in practice

## Drawing and aiming

Choose Earth alone in the offline school laboratory. F2 shows the two lasso drawings in turn. In free practice, press G once from the Fire Mark example to see the Tether, or three times to see the Strut. Both guides draw the same sampled strokes used by the recognizer tests. For a direct comparison in the courtyard, face the practice wizard from the starting position.

1. Hold the wand button (left by default). Start at the upper left of a large square. Move right first for a clockwise **Tether**. Move down first for a counterclockwise **Strut**.
2. Continue with a quick straight line roughly half the square’s diagonal and curl a small closed loop at its far tip. Only the direction of the square decides the polarity. Keep holding until you finish the loop.
3. Release, aim at the wizard’s chest and click. The timer starts when the hook lands. The golden arrows point inward for a pull. The turquoise arrows point outward for a push.
4. Click the ground a few metres between you and the wizard with the same button within 1.5 seconds. The second point costs no extra mana or Echo. The Tether pulls the wizard toward the pin. The Strut extends a rigid stone piston and pushes the wizard away.

For a different use, hook the oak board and wait for the timer to run out. A valid link to your belt spends one dash charge. The Tether reels you toward the board. The Strut pushes you back. Starting a new drawing in the window also selects the belt. With no dash available the link ends.

## What can stop it

The first body or surface stops the swept hook. A facing Ward blocks it. Endpoints follow the actual struck part, prop, floor or loose block. The chain reels along the ground by applying capped impulses to the bodies. A wall between the anchors, a broken anchor, excessive tension or a hard blunt Bolt crossing the chain can break it. Dash tears a small or medium chain. A large one can survive one dash. The opponent keeps movement, casting and Ward. Shared control immunity starts on release, including early breaks.

## Polarity and limits

Both directions use the existing grammar price, size, speed and charge. Small, medium and large hooks reach 8, 12 and 16 m. The Strut extends toward the same maximum length using the Earth reel speed and the ordinary force cap. Only a compressed Strut can push. The pressure is horizontal. It never lifts a body, teleports it or adds a second damaging hit. Moving sideways can buckle a Strut. Transverse spring load is measured from the original axis at engagement. A crossing blunt shot can also buckle it when its sideways impulse over one physics step reaches the same threshold, half the axial breaking load. A link involving a wizard lasts at most one second after the second anchor is set, including the attachment animation. The control reservation ends on break and leaves the usual immunity. The effect uses the existing voxel batch and light budget. Amber seams warn of excessive load.

One clean Earth glyph only, clockwise or counterclockwise. No copies, mixtures or Echo. Two fixed anchors give no movement. A broken fixed anchor releases the chain. Debris can be hooked while loose, with no automatic transfer from a fractured block. The chain checks crossing solid blunt Bolts and intervening cover, with no body wrapping or structural joint simulation. There is no dedicated controller gesture in this version. The guided lesson, ranked matches and network games do not enable this form.

The integration tests are in `tests/test_school_tether.gd`. Run `--headless --path . --fixed-fps 120 -- --test test_school_tether,test_spell_practice,test_atlas_coach` in a development checkout. Coverage includes a real guide stroke, a paid release, movement relative to the second anchor, the control timeout, a crossing blow, a Ward, a dodge and rejected story casts. The spellbook retains one recipe per combination of schools and ending, with the latest successful drawing’s direction.
