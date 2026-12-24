# Reading and fighting in the campaign

The complaint: the instructions stood at the top right, and nobody can read there while something attacks.
The decision that followed (24 December 2026): **explanations belong to the tutorial. After it, the player learns by watching.**

## Before (checkpoint BW, measured in real rooms at 1600x900)

| Fight | words on screen, mean / most | different lines in 11 s |
|---|---|---|
| Ink and paper together | 54 / 58 | 18 |
| Heart of the Pot | 55 / 62 | 63 |
| The Open Tome | 50 / 64 | 80 |

They stood in six places: the title block, a line at the top, three glyph cards at the top right, the mouse legend under them,
a panel of two lines at the bottom and the key legend. The first attack came before a slow reader could finish.

## Who explains

| | Tutorial | Every later fight | Puzzle rooms |
|---|---|---|---|
| Opening | a card that waits for the player | the name and one line of story, for its reading time | as before |
| A new glyph | told once, the world stands still | nothing | as before |
| During the fight | the glyph's name beside the creature until it was cast once | nothing | the task and the glyph together at the bottom |
| Tab, held | the hint, the room is paused | the hint, the room is paused | the hint |

**The tutorial is the first story chapter, the library** (`tutorial_chapters` in `data/creatures/trial_guidance.json`). It has no
boss of its own: its exam is the fight against ink and paper together, and that fight opens like a later one. The
first boss, the Heart of the Pot, closes the second chapter and is already met without words.

It fades inside the chapter. The first two fights open on a card. The exam does not. A glyph that has been cast cleanly once is
never explained again, in any fight, and a retry shows the short card (only the glyph) or none.

The academy trials outside the story, the Master trials, the side classes and the duels never wait and never explain.

## The rules a line must keep

1. The opening line of a later fight is story. It never says what to cast, where to aim or what to avoid. `STORY` in
   `trial_view.gd` and the captions of the illustrated corridor (`travel_screen.gd`) follow it.
2. No text in the fight. If a fight cannot be read without text, the creature or the room is changed, not the HUD.
3. A boss keeps a row of small lozenges when its body cannot show how far the fight has come. No digits and no words.
4. When the weak place leaves the screen an edge mark points at it. On the screen there is no mark.
5. One line may answer the player's own act: a form that cannot be cast in the academy says so.
6. The hint is offered in one place: on the defeat page, after `offer_after` defeats in a row in the same fight.

## The wait

`TrialGuide` (`scripts/creatures/trial_guide.gd`) decides, `TrialView` draws. `CreatureDirector._physics_process` asks the guide
first. While it waits the fight clock does not advance, so no creature decides, no shot flies and nothing expires.
Bodies in the air stop and go on with the same speed, and burning spells hold in the picture too. The creatures breathe. The
player may look, walk and hold the Ward.

- Reading time: `notice_s` + words / `words_per_s` + `glyph_s` when a glyph is shown, never more than `wait_max_s`. The pace is
  slower than three words a second. Chinese and Japanese count signs, Thai counts letters.
- Beginning a line ends any wait: whoever draws has read enough.
- The card ignores everything for `arm_s`, then a line of `pen_share` of the screen height or Enter begins the fight. The first
  line is already the first glyph. A stray click is cancelled for free.
- No random numbers and no wall clock: the same hand meets the same fight.
- Solo rooms only. A room opened without the course (tests, practice, duels) is not touched.

## Tests

- `test_campaign_calm`: the card, the retry, one explanation per glyph, the stillness, the layout of the plate, and a reader of three
  words a second driven by real mouse input who is never hit while a line is unread, twice with the same result.
- `test_campaign_quiet`: every later fight of the story, four trials and their Master versions are played while the view paints.
  Any word painted during the fight fails the suite. Tab, the offer and the rooms that must not wait.
- `tests/campaign_frames.gd` photographs real rooms and counts their words (`BEATS`, `SHOTS`, `TELLS`, `IDLE`, `LANG_CODE`).
