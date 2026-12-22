# Library masterclass input replay

This is a scripted diagnostic. It knows current monster positions, how to aim, where the footprints are and when the ink shutters will lift. It measures whether a full route works using real input. Assess instruction clarity, visual quality, enjoyment and difficulty separately with players.

## Running the replay

Use an imported project copy without `override.cfg`, Python 3, and the project's Godot version. From that project on Windows, run the following with PowerShell.

```powershell
$env:GODOT = (Get-Command godot -CommandType Application).Source
$env:ORDAN_SEMINAR_RUNS = [IO.Path]::GetTempPath().TrimEnd('\')
python tests/seminar_route.py
```

The launcher creates a new `campaign-seminar-*` directory outside the project for each pass, uses it for the engine's profile, cache and temporary files, and prints the path to its UTF-8 `run.log`. The normal `--probe` entry gives the game a process-specific test save. The log remains for review. One invocation starts one headless process with a fixed 120 Hz step. A parser error, timeout, incomplete return or record change fails the run. Normal room defeats use Enter for one rematch per room.

## Evidence

* The controller opens the ordinary hub, sends F4 and M, and verifies the first room contains live foes. Each press unlocks only after the game ends combat.
* During the fight, `campaign_input_early.gd` chooses the attack. `campaign_hand.gd` feeds actual mouse samples, button and WASD events through the viewport. It keeps gesture timing in simulation frames, waits for mana and uses the camera ray for released shots.
* The controller approaches the suggested footprints on foot, clears ink with Fire, and moves each letter by Earth Bolt or Air Burst. At the first moving shutter it waits for a clear shot. At the later shutters it tries the Fire option.
* `CAMPAIGN_ACTION` describes the intended action, `CAMPAIGN_CAST` the spell released and `SEMINAR_BEND` the next rail mark actually reached. A cast does not guarantee a hit. `SEMINAR_STEP` records each attempt. The elapsed simulation time includes combat, walking and restoration.
* `SEMINAR_RESULT` requires three real victories with the completed press in each room, movement, the journal and Rector data unchanged, and a return to the academy courtyard. Entries in this log identify the source as `scripted_controller`. Individual stage numbers start at zero.
