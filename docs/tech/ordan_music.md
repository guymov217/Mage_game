# Ordan music playback • 20 December 2026

The original duel told the inherited player to enter its fight and boss states. The player could pick recordings from the earlier game. Boot and the academy also had a separate placeholder theme. Run this integration to hear the Ordan score.

## Playback rules

- OrdanScore accepts the theme and six cues for each of the courtyard and library. Each key must resolve to its exact file under `res://art/music/ours/` in `data/music.json`. Missing or redirected cues leave silence. Loop points belong to private copies of each stream.
- The historic files remain under `art/audio/music/` for provenance. The directory has a Godot ignore marker. Sfx does not construct a music player and the old state calls cannot start a recording or a synthesizer.
- Language, title, maker and academy share the theme without restarting it. Returning from a duel enters its loop at 118.4 seconds. The session fades out the outgoing piece and cancels pending result cues.
- A duel starts its opening at the end of the bow. The first hit or broken cover moves to the next bar after four full opening bars. Without contact the switch happens after eight bars. The transition into the final test takes one bar. The fight clock determines the final cue even for a shorter film round.
- Win and loss are relative to the first player in offline play. A time verdict plays immediately. A body victory leaves space for the hit. A drawn round has no sting. Untimed practice and trials skip the final test. Room teardown also releases the score.
- The Music bus has no added room reverb. Effects lower the battle music by 4 dB, or 8 dB in the final test. See [the music brief](../style/music_brief.md) and [the manifest](../../data/music.json).

## Verify changes

Import with Godot 4.7.2. Use a fresh user data directory for probes and set the environment variable `ORDAN_MUSIC_TRACE=1` to log each cue and its entry time. The movie commands require a display.

~~~sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 120 -- --test test_title_screen,test_ordan_hub,test_ordan_score,test_ordan_sound,test_ordan_no_wrecksmith
godot --path . --fixed-fps 30 --write-movie tour.avi -- --probe music_tour
godot --path . --fixed-fps 30 --write-movie duel.avi -- --probe duel_vs_bot
~~~

The tour checks the live Music players at seven stops. The observed order was the theme four times, courtyard opening, returning theme, then library opening. All seven checks found exactly one expected piece. The seed 17 film played the courtyard opening, exchange, transition and final test in both rounds, with a loss then a win. Its test clock is 30 seconds with a final test at 20 seconds. The normal match uses a 90-second cap.

The new court and impact demonstrations also use the live courtyard score. For the four-camera edit keep one complete audio stream to avoid quadrupling gain. Captures and contact sheets stay outside the repository. In audio checks, compare each final file with both the 13 current cues and the 16 historic recordings. The previous duel makes a positive control for detecting the legacy score. Prefer the runtime trace and the playback restrictions over a single audio similarity number.
