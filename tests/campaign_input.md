# Scripted Academy input replay

This diagnostic runs the story in an imported project copy through the regular Academy hub. It is an automated route with access to creature poses, velocities, puzzle goals and timers. It cannot measure how a person learns the controls, reads the room, aims under pressure or enjoys a fight.

## Run with a private save

Use Python 3 and the project's Godot version on Windows. In PowerShell, start from the imported project directory. Set `GODOT` to the engine executable if it is not already available as `godot`. Choose a new, nonexistent `campaign-*` directory outside the project for every independent traversal.

```powershell
$env:GODOT = (Get-Command godot -CommandType Application).Source
$env:ORDAN_CAMPAIGN_HOME = Join-Path ([IO.Path]::GetTempPath()) ("campaign-" + [guid]::NewGuid().ToString("N"))
python tests/campaign_runner.py --through 34 --checkpoint-after 3
if ($LASTEXITCODE -eq 0) {
    python tests/campaign_runner.py --through 34 --resume
}
```

The first process plays chapter 1 and presses Enter into chapter 2. The second opens the hub with the same game-written save and presses F5 to continue at beat 4. Keep the profile path to resume later. The launcher redirects the child process's data, cache and temporary directories to this profile. It keeps a launcher marker and a timestamped text log per invocation. The game writes character progress. The runner checks the saved journal and graduation stamp. No save is copied, seeded or patched. Use one process per profile. A graduated profile is complete.

For a quick, disposable pass, choose another new directory and run `python tests/campaign_runner.py --probe --through 0`. This uses the existing `--probe campaign_input` entry point and the game's process-specific test save, which the game removes at normal exit. Persistent sessions use the direct scene `res://tests/campaign_input.tscn` because the ordinary probe entry point cannot persist across restarts.

| Option | Meaning |
|---|---|
| `--through N` | Last beat, inclusive. Default 15. Chapter ends are 3, 6, 10, 15, 20, 24, 29, 33. Beat 34 is the Rector. |
| `--checkpoint-after N` | Exit after verifying the victory, disk bookmark and next room. Requires a persistent run and N below 34. |
| `--resume` | Continue from a launcher-created persistent profile with at least one victory. Use a new directory if no bookmark was earned. |
| `--retries N` | Retry a lost story encounter via Enter up to N times. Default 1, maximum 5. A loss to the Rector ends the run. Use `--resume --through 34` to try again. |
| `--beat-seconds N` | Physics seconds per story attempt, 15 to 600. Default 100. Loading and the Rector have separate timeouts. |

## Evidence

Each log contains `CAMPAIGN_*` records. `ACTION` is an intended target before drawing, `CAST` is an actual release from the game's Caster, and `MISS` is a gesture without a release. A lock point is where the camera ray met a surface. A projectile can still miss or hit something else before reaching it. `STEP` records elapsed game seconds, victory, gestures, casts, walks and total policy turns including waits. The Rector has separate `EXAM_STROKE`, `ROUND` and `EXAM` records. `RESULT` distinguishes checkpoint, range completion and graduation. The launcher returns nonzero on timeout, missing result, engine error or failed run.

## Scope

* In story rooms the controller sends key presses, mouse buttons and relative pointer motions to the viewport. StrokeSynth samples glyphs at 120 Hz. For the Rector it feeds presses and stroke deltas to CasterInput and uses BotAim to turn. Both routes use the game's recognizer, targeting, collision, mana costs, blood debt and victory checks.
* The scripts wait for mana, approach targets on foot and can react to a telegraph. They never restore health, grant equipment or call an encounter's completion function. Real movement, interruptions and varying opponents can change outcomes between runs.
* These are headless simulations. Headless Ward capture can differ from a visible window, and the bestiary and victory effects may be skipped. The script checks story bookmarks and the earned seal. Rendering, audio, difficulty for a beginner, network play and independent playtesting require separate assessment.
