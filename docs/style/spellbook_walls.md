# The spellbook: a piece of the academy's wall

## What makes a picture "Ordan" (read off the game's own pictures, before anything was drawn)

1. It is night. Stone is lavender and blue, never grey and never white; the dark is navy, never black.
2. Small lamps make the warmth: a flame turns the stones next to it to gold, and a few steps away it is night again.
3. Architecture frames everything: an arch on two pale columns, a niche in a wall, courses of stone with dark joints.
4. Things are thick. They are stacked from matte cells, with two or three tones to a material and deep, soft shadows.
5. Magic is the only saturated thing in the picture.
6. Magic is a line of light in the dark: thin, sharp, white-hot inside and coloured outside (the wand's line, the title, the seals).
7. Every such line has a dark rim: it lies in a cut, or hangs before a dark wall.
8. Its light falls on what stands beside it, cell by cell.
9. Small gold signs do the pointing: a star, a diamond, a hairline of brass. Never red, never a box, never a number.
10. Pictures are built round one axis, like a doorway: calm stone outside, one thing that shines in the middle.

## The book this world would have

Its leaves are two slabs of the academy's own wall, bound in night-blue enamel and held together by brass hinges. In each leaf there is
a niche with a stepped arch, two columns, a sill and a candle in either corner, and in the niche hangs the spell: the line the wand
draws, in light, in the dark. The same book lies on the academy's floor and in the wizard's hand.

What the light says, without a legend:

| | |
|---|---|
| where the wand touches down | a gold star on the line |
| which way | chevrons cut into the light, and a comet that runs the line at a hand's speed and waits where the hand waits |
| which part is which word | each school burns in its own fixed colour; the same light, part by part, stands beside its word in the band under the niche |
| the order | that band reads from left to right, a gold diamond between the parts; on the line a gold diamond sits where one sign ends and the next begins |
| the end | the wand's own pale light: a spear (Bolt, Wall, Rune, Raise, Nova, Mark), a ring that closes round an hourglass (Ray: hold), sparks that fly apart (Burst: let go) |

Code: `book_cells.gd` (the wall, the niche, painted lamplight), `light_line.gd` and `light_line.gdshaderinc` (the light), `tools/bake_book.gd`.
The edge of the line is measured per pixel and never stepped; only the light it throws on the wall falls in cells.
