# Earth Tether in practice

## Drawing and aiming

Choose Earth alone in the offline school laboratory, or enter free spell practice. Hold the wand button (left by default), draw a clockwise square from its upper left corner, continue with a quick straight line roughly half the square's diagonal, and curl a small closed loop at the far tip. Release, aim and click. A larger drawing gives the head more reach. Small, medium and large reach 8, 12 and 16 m respectively.

The golden ring starts shrinking when the head lands. Tap the same button within 1.5 seconds to pin the other end under the reticle. Try the wizard first, then the floor a few metres in front of him. The tap consumes neither mana nor an Echo. Moving the pen beyond the tap threshold starts a new spell and leaves the second end on your belt. With no tap, a valid self-pull costs one available dash charge. Try hooking the oak target and waiting for the ring to close.

## What can stop it

The first body or surface stops the swept hook. A facing Ward blocks it. Endpoints follow the actual struck part, prop, floor or loose block. The chain reels along the ground by applying capped impulses to the bodies. A wall between the anchors, a broken anchor, excessive tension or a hard blunt Bolt crossing the chain can break it. Dash tears a small or medium chain. A large one can survive one dash. The opponent keeps movement, casting and Ward. Shared control immunity starts on release, including early breaks.

## Current limits

One clean, normal Earth glyph only. No copies, reversed Strut, mixtures or Echo. Two fixed anchors give no pull. A broken fixed anchor releases the chain. Debris can be hooked while loose, with no automatic transfer from a fractured block. The chain checks crossing solid blunt Bolts and intervening cover, with no body wrapping or structural joint simulation. There is no dedicated controller gesture in this version. The guided lesson, ranked matches and network games do not enable this form.

The integration tests are in `tests/test_school_tether.gd`. The gesture uses the same recognizer and the same release and aim path as ordinary spells.
