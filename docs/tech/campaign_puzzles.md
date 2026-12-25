# Campaign puzzles

The fourteen campaign puzzles ask a question. The player answers it by looking at the room and thinking about what a spell
physically does. Code: `scripts/creatures/puzzles/`, numbers: `data/creatures/puzzles.json`, tests: `tests/test_puzzles_*.gd`.

## Rules

1. **Chapter 1 teaches, the rest does not** (Guy, 24 Dec: outside the tutorial there is no reason for everything to need an
   explanation). Only `scribe` keeps its riddle on screen, says in a few words what a failed try did, and offers a hint on
   its own (after `hint.idle_s` without progress or `hint.wrong_n` failed tries). From chapter 2 on the screen shows one
   short story line when the scene opens and one small `Tab ?` sign (the hint key of the fights; H works too), which glows once after 90 quiet seconds. Nothing else: no goal, no offer, no comment on a try.
   What is wrong and what changed is said by the room.
2. The text never names a spell. No arrow, highlighted glyph or drawing demo before the third hint. The book (B) keeps its
   neutral list of glyphs.
3. **Hints only on request (H), three steps:** where to look, which property matters, the full next step with its glyph demo and
   a marker. After a revealed step the ladder falls back to two, so the next step can be thought about or asked for again.
   Hints cost nothing and are not counted. Asking for everything always finishes the puzzle.
4. Nothing attacks in a puzzle room and no clock runs out. A state that decays (a floating stone sinks) can be made again.
5. A solution is a property, not a spell: heat, cold, wet, weight, push, cut, charge, growth (`puzzle.gd`, the sets at the top). A mixed
   spell has the properties of both its glyphs. Every form that brings the matter there counts.
6. Every spell that lands does something visible, and a wrong idea fails in a way that says why.
7. All 28 schools are open in the campaign trials (`CreatureDirector.open`), so no puzzle depends on an unowned school.

## The fourteen

| Beat | Puzzle | Kind | Question | Clues in the room | Insight | A wrong idea, and what it shows | What counts |
|---|---|---|---|---|---|---|---|
| 1 | `scribe` The missing page | property of a material | Why does the page not show itself? | A dead lamp with a dry wick beside the book. A brass clasp with a crack across it | Light needs heat first. Cracked metal gives way to a blow, not to heat | Water on the lamp drowns the wick. Heat makes the clasp glow and it holds. Clasp broken in the dark: the book opens on a black page, and waits | Lamp: fire, lightning, light (a light spell also lights the page itself). Clasp: any hard blow, or hot and then cold. Either order; the book always opens again |
| 5 | `canal` The dry canal | cause traced upstream | Why does the seedling die beside a full canal? | Clear water leaves the spring, a side pipe turns it violet, a still wheel would lift it to a gutter over the seedling | Stop the ink at its source, then let the wheel water the plant | Water on the plant: it lifts its head, then droops again. Wheel first: ink runs down the gutter, the leaves blacken, the wheel clogs. Wall across the canal: the bed runs dry | Pipe: a solid wall across it, ice, stone or metal in its mouth. Wheel: anything that pushes |
| 8 | `frost` The frozen dial | an open circuit | The rod is alive, why is the dial dead? | Every few seconds a spark leaves the rod, runs down the copper rail and dies at a dry trough between two plates | The trough has to conduct. Then the rod needs a real charge | Charge first: a big spark dies in the same gap. Ice in the trough: the spark skids over it. Heat turns that ice into the water that was missing | Trough: water, blood, metal, or ice then heat. Rod: lightning |
| 10 | `prism` The weather jar | a route for light | How does the moonlight reach the jar? | The beam is visible all the way: from the roof to the left mirror and on to wherever it lands. The jar is plated in front and open on the right | Both mirrors turn when they are pushed. Left to right, right to the window | A shot at the jar: the cloud rolls over and sleeps on. A heavy blow turns a mirror two notches | Any push on a mirror. Or walk round and put Light through the window |
| 12 | `lift` The floating type | weight and direction | How does a stone that heavy get into that frame? | The letter has sunk into its cracked plinth. The frame is as high as a man's head, open on the letter's side, with a letter-shaped hollow | Take its weight away, then push it from the far side | Pushing it as it stands: it grinds and settles. Pushing from the front: it drifts off and comes back | Up: levitation, or a stone pillar raised under it. Across: any push whose direction meets the frame |
| 14 | `seal` The sealed atlas | order read from a knot | Which ribbon goes first? | Four ribbons cross four times, and each crossing shows what lies on top. The top ribbon's ends hang loose | What lies on top of everything comes off first | Cutting a covered ribbon: the one above it tightens and holds the cut ends | Any edge, or fire (silk burns) |
| 17 | `bones` The bone bird | what is missing | Why can it not fly? | The bones twitch, almost make a bird and fall apart. The chamber's cloths hang still | Something to hold it together, something to catch the air, then air | Growth on loose bones: moss. Wind through bare ribs: it tumbles. Feathered it spreads its wings and waits in dead air | Bones: necromancy, animation, telekinesis. Feathers: life, nature. Lift: air, levitation |
| 19 | `sluice` The ink sluice | a balance | What outweighs the gate? | The gate hangs from a chain over a wheel, a pierced pan hangs from the other end, and a pointer shows the balance | Weight that stays in the pan, or a lighter gate | Water: the pan dips, drains through its holes and rises again. A push only swings it | Stone, metal, ice in the pan (heat melts the ice out). Gravity on the pan, levitation on the gate. A pillar under the gate |
| 22 | `eyes` The dreaming eye | leading an animal | How do you make the moth land on the eye's bowl? | The brightest lamp gutters every few seconds, and the moth leaves it for the next brightest and returns. The bowl below the eye bears a moth and is dark | It goes to the brightest light. Make the bowl that | Lighting the bowl alone: the moth looks at it and stays. Everything out: it circles in the dark | Out: water, air, shadow, ice, earth. Lit: heat. Light in the bowl outshines every lamp |
| 24 | `loom` The silk loom | what may pass | How does fire get behind the silk? | Small moths pass through the veils, falling dust does not. The threads part for the wizard | The silk stops what is thrown and lets the living in. Carry the fire in | A bolt from outside: the threads close on it and fling it back | A mantle or nova of heat at the bowl, or any heat cast from inside the veil |
| 26 | `pulse` The clockwork heart | seen only in reflection | Which of three equal hearts is real, and where does it belong? | Each stand has one, two or three candles. The mirror shows all three stands, the order turned round, and one heart. A figure behind them has a heart-shaped hollow and slack tubes | The mirror shows only what is there. The candles say which stand it is | A spell goes through a false heart, rings run over it and the hearts change stands. Heat or water makes the real glass ring and hold | Two hard blows (or edges) on the real one, then anything that pushes, lifts or enlivens the loose heart. The tubes fill by themselves |
| 28 | `chimes` The missing hour | heard, seen and repeated | How do you undo a song? | Three bells ring four notes, each swings and glows. The clock hand steps forward with every note and falls back. Four lamps under the clock count the notes undone | Ring them from the end | A wrong bell: the hand springs back and the bells shudder. A flame only makes a bell shiver | Anything that strikes a bell. Time on the pendulum plays the song backwards |
| 31 | `pipes` The silent organ | tuning | Which pipe disagrees with its bell? | Water stands in three glass pipes on copper kettle feet, under open funnels. With each sigh of the bellows wide rings leave an empty pipe and narrow ones a full pipe, and the bells rock in rings of their own width. One pair already agrees: it swings and glows | The fuller the pipe, the smaller the bell it wakes | One cast is one clear step, up or down, so a wrong one is seen and undone. A full pipe spills, an empty kettle rattles, a stone only knocks | Up: water, blood, ice. Down: heat, or lifting the water out. Wind makes the bellows sigh at once |
| 33 | `quill` The enchanted quill | making something | What do you write with when the ink is gone? | The quill dips into a bowl of dry twigs with charred tips, draws a line that leaves nothing, and shakes itself. The bowl is stained black | Burn the twigs, wet the soot: ink | Water first: a shining line that dries, and fire then only dries the twigs, which can burn next. Soot alone: black dust slides off the page. Wind blows the soot away and leaves twigs | Heat, then water, in two casts or in one. Blood is ink as it is. The quill does the writing |

## Two blind solvers

Before the rooms were built, a solver (an AI agent, not a player) got only a description of what stands in each room: no spell names, no
answers. It ran twice. The first run changed the clasp, the pipes, the hearts and the quill, and added these rules:

- No silent failure. Every sensible wrong try has its own visible answer: wrong object, wrong matter or wrong moment.
- Accept what physics accepts: metal across the gap in `frost`, a light spell through the jar's window in `prism`, gravity or a raised pillar
  in `lift`, metal or ice in the pan of `sluice`, both readings of the silk in `loom`.
- Never require a form unless the room shows why (only `loom` does: the silk stops what is thrown).
- What is heard is also seen: bells and pipes move and glow with every note.

The second run found the four changed rooms fair.

## Adding or changing a puzzle

A puzzle extends `puzzle.gd` and fills in `_build` (targets), `_strike` / `_barrier` / `_field` (what matter does), `answer()` (the next correct
step from any state: the third hint and the campaign bot both use it), `clues()` and the look (`_paint_room`, `_show`). `tests/test_puzzles_hints.gd`
runs the rules above over every activity in `tests/puzzle_kit.gd`. `-- --probe puzzle_shots` photographs the rooms from the player's camera.
The room opens closer than a fight (`stage` in `data/creatures/puzzles.json`, `from_x` per room), so the instrument fills the view.
`-- --probe puzzle_film` films a wrong idea, a hint and the answer in three rooms.
