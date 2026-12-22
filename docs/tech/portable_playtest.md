# Ordan private playtest readiness

This is a local check for Windows and Linux x86-64. The game still starts at
`scenes/main.tscn`. The script does not install anything, contact a distribution
service, publish files or add CI. The stage 9 release decision remains with Guy.

## Check the checkout without launching Godot

From the game root, with Python 3.10 or newer, use these read-only commands.
The unit tests create tiny, temporary text fixtures only.

```text
python -B tools/portable_build.py plan
python -B tools/test_portable_build.py -v
```

The default action is `plan`. Use `--root` to point at a different checkout
and `--templates` to select a local directory containing `version.txt` and the
4.7.2.stable release templates. The default Windows location is
`%APPDATA%/Godot/export_templates/4.7.2.stable`. On Linux it is
`$XDG_DATA_HOME/godot/export_templates/4.7.2.stable`, normally under
`~/.local/share`. The default target is both. `--platform windows` and
`--platform linux` select a single target.

The source checkout must already have its imports. A stale or missing cache
pair fails the check and names the source. Reimport in a controlled editor
session before trying the check again. The checker never repairs the checkout.

| Target | Local template | Required native sidecar |
| --- | --- | --- |
| Windows | `windows_release_x86_64.exe` | `libvoxelcore.windows.template_release.x86_64.dll` |
| Linux | `linux_release.x86_64` | `libvoxelcore.linux.template_release.x86_64.so` |

The checked-in extension descriptor is `native/voxel_core.gdextension`. The
build host needs its own library even when targeting the other operating system.
The tool checks PE or ELF architecture and the presence of `voxel_core_init`
without loading either library. For the inspected files the highest GLIBC
version tags were 2.28 in the Linux template and 2.29 in voxel_core. The
Windows library referenced KERNEL32 and msvcrt. These checks cannot validate
display drivers, audio devices, native symbol resolution or host compatibility.

## How the opt-in export works

For a separately approved build, the `build` action also needs `--godot` with the
local editor executable and `--out` with a **new** folder outside the checkout.
Its parent must exist. Keep the working tree stable and leave several GiB free.
The tool creates a temporary sibling of that folder, prepares an isolated
project, regenerates its script cache via headless import, writes release
presets in the temporary project, and uses Godot's export pipeline. It only
moves the completed platform folders into place after every check succeeds.
The original project, editor profile and player saves remain separate.

- Only runtime directories and the chosen native modules enter the project.
  Editor state, test runners, captures, external helpers, local overrides,
  profiling logs and unrelated import caches stay out.
- JSON and VOX resources are read directly by gameplay code. The generated
  presets include these plus shader includes explicitly. Scene and shader
  scripts, audio, fonts, voxel models and translation catalogs are checked
  against the pack after export. The check mounts the PCK in a fresh blank
  project. It neither boots the game nor loads the target's native library.
- The title reads `title.theme` from tuning. `OrdanScore` reads
  `data/music.json` and accepts `theme_own` plus six cues each for the
  courtyard and library. The tool checks those exact 13 paths, original
  recording hashes in `tools/portable_music.json`, source and import cache
  digests and the packed music bytes. Unused stems, legacy soundtrack
  folders, previews and undeclared imported audio are excluded. Voice and
  impact samples are independent of the music bus. If a recording changes,
  review the new recording and update its pin deliberately.
- Each platform folder contains the executable, a separate `Ordan.pck`,
  voxel_core, art credits, font notices and `Ordan.playtest.json`. Copy the
  entire folder. A Linux transfer from Windows can lose the executable bit
  on `Ordan.x86_64`. The playtest contains readable scripts and game assets.

## Verify an existing clean copy

```text
python -B tools/portable_build.py verify --out PATH_TO_ONE_PLATFORM_FOLDER
```

This check uses just Python and the delivered folder. It compares all files
with the manifest created after the pack audit. Run it before first launch,
as generated logs also count as unexpected files. A matching manifest
detects transfer errors. It does not authenticate the sender or prove
bit-for-bit reproducibility between independent Godot exports.

## Remaining human checks

1. Launch on each target from a path containing spaces, outside the checkout,
   without an installed editor. Confirm the title, a new wizard and a
   returning save. Check the startup log for voxel_core and shader failures.
2. Visit Practice Spells, cast with both hands configured in turn, play a bot
   duel and enter a creature trial. Inspect text and glyphs in another locale.
3. Check actual audio output with music enabled. The optional environment
   variable `ORDAN_MUSIC_TRACE=1` prints the selected cue keys. Check the
   title, both duel maps, the result transition and return to the academy.
4. Recheck the phase 4 and 5 human playtests, crash handling, distribution
   notices and release approvals separately. Planning, exporting or mounting
   a PCK alone cannot establish those results.
