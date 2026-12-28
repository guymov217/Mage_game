"""Small fixtures only. No Godot process, real export, executable or large art needed."""
import hashlib
import io
from contextlib import redirect_stdout
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import portable_build as cli


class PortableTests(unittest.TestCase):
    def setUp(self):
        home = tempfile.TemporaryDirectory()
        self.addCleanup(home.cleanup)
        self.root = Path(home.name).resolve()
        for name in cli.ROOTS:
            (self.root / name).mkdir()

    def file(self, rel, data="fixture\n"):
        f = self.root / rel
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(data, encoding="utf-8")
        return f

    def test_read_only_by_default(self):
        with patch.object(cli, "plan") as plan, patch.object(cli, "engine_call") as engine:
            self.assertEqual(cli.main(["--templates", str(self.root), "--root", str(self.root)]), 0)
        plan.assert_called_once_with(self.root, self.root, ["windows", "linux"])
        engine.assert_not_called()
        self.assertEqual(len(list(self.root.iterdir())), len(cli.ROOTS))

    def test_source_filter_rejects_private_and_foreign_assets(self):
        allowed = ["project.godot", "default_bus_layout.tres", cli.NATIVE, cli.NATIVE + ".uid",
                   "scripts/hero.gd", "scripts/hero.gd.uid", "art/creatures/voxels/wyrm.vox",
                   "art/music/ours/theme_own.ogg", "art/audio/sfx/step.wav"]
        for rel in allowed + ["override.cfg", "hitches.txt", "art/audio/music/yard.ogg", "art/legacy.ogg",
                              "art/music/ours/unknown_own.ogg", "art/music/ours/stems/split.ogg",
                              "art/old/.gdignore", "art/old/test.json", "tools/check.gd", "tests/probe.gd",
                              ".godot/editor/path.cfg", "native/bin/~held.dll", "data/.scratch.json"]:
            self.file(rel)
        clip = "spells/fire_cast_1.wav"
        cli.write_json(self.root / "data/sounds.json", {"events": {"spell.fire.cast": {"files": [clip]}}})
        with self.assertRaisesRegex(ValueError, "Missing or unlisted spell"):
            cli.sources(self.root)
        self.file("art/audio/" + clip)
        self.assertEqual(cli.sources(self.root), set(allowed) | {"data/sounds.json", "art/audio/" + clip})
        self.file("art/audio/spells/unlisted.wav")
        with self.assertRaisesRegex(ValueError, "Missing or unlisted spell"):
            cli.sources(self.root)
        self.file("art/model.glb.import")
        with self.assertRaisesRegex(ValueError, "orphaned"):
            cli.sources(self.root)

    def test_exact_score_handles_redirected_and_renamed_recordings(self):
        rows = {"courtyard_round": {}, "library_round": {}}
        pins = {}
        for cue, rel in cli.TRACKS.items():
            f = self.file(rel, cue)
            rows[cue] = dict(path="res://" + rel, source="ours: fixture", bpm=90, bar_beats=4, beat_count=8,
                             loop=True, loop_offset=0)
            pins[f.name] = cli.digest(f)
        cli.write_json(self.root / "data/tuning.json", {"title.theme": {"value": "theme_own"}})
        cli.write_json(self.root / "portable_music.json", pins)
        score = self.root / "data/music.json"
        cli.write_json(score, {"files": rows})
        with patch.object(cli, "HERE", self.root):
            cli.score(self.root)
            rows["theme_own"]["path"] = "res://art/audio/music/menu.ogg"
            cli.write_json(score, {"files": rows})
            with self.assertRaisesRegex(ValueError, "redirected"):
                cli.score(self.root)
            rows["theme_own"]["path"] = "res://" + cli.TRACKS["theme_own"]
            cli.write_json(score, {"files": rows})
            self.file(cli.TRACKS["theme_own"], "something else")
            with self.assertRaisesRegex(ValueError, "recording changed"):
                cli.score(self.root)

    def test_import_cache_pair_source_and_destination_are_checked(self):
        rel = "art/music/ours/theme_own.ogg"
        src = self.file(rel, "tiny synthetic recording")
        md5 = hashlib.md5(("res://" + rel).encode(), usedforsecurity=False).hexdigest()
        prefix = f".godot/imported/{src.name}-{md5}"
        dst = self.file(prefix + ".oggvorbisstr", "tiny imported data")
        config = self.file(rel + ".import", f'path="res://{prefix}.oggvorbisstr"\nsource_file="res://{rel}"')
        self.file(prefix + ".md5", f'source_md5="{cli.digest(src, "md5")}"\ndest_md5="{cli.digest(dst, "md5")}"')
        self.assertEqual(cli.import_files(self.root, rel), (prefix + ".oggvorbisstr", prefix + ".md5"))
        dst.write_text("stale", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "dest_md5"):
            cli.import_files(self.root, rel)
        src.write_text("replacement", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "source_md5"):
            cli.import_files(self.root, rel)
        config.write_text('path="res://.godot/imported/legacy.oggvorbisstr"', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "redirected"):
            cli.import_files(self.root, rel)

    def test_windows_and_linux_release_presets_include_dynamic_data(self):
        cfg = cli.presets(self.root, list(cli.ENGINE))
        for name, (platform, template, _, _) in cli.ENGINE.items():
            self.assertIn(f'name="Ordan {name}"', cfg)
            self.assertIn(f'platform="{platform}"', cfg)
            self.assertIn(template, cfg)
        self.assertEqual(cfg.count('include_filter="*.json,*.vox,*.gdshaderinc"'), 2)
        self.assertEqual(cfg.count("binary_format/embed_pck=false"), 2)

    def test_no_overwrite_or_export_inside_project(self):
        placeholder = self.file("fixture.txt")
        for target in [self.root, self.root / "reports"]:
            with self.assertRaisesRegex(ValueError, "new output path"):
                cli.build(self.root, self.root, ["windows"], placeholder, target)
        for platform in cli.ENGINE:
            with self.assertRaisesRegex(ValueError, "x86-64"):
                cli.binary(placeholder, platform)

    def test_manifest_verification_detects_modifications_and_extras(self):
        # Binary layout is checked separately. Exercise the file manifest on plain text only.
        plain = self.file("example.txt", "original")
        probe = dict(format=1, engine=cli.VERSION, platform="linux",
                     music=sorted(cli.TRACKS.values()), files=cli.file_hashes(self.root))
        cli.write_json(self.root / cli.MANIFEST, probe)
        with patch.object(cli, "check_layout"), redirect_stdout(io.StringIO()):
            cli.verify(self.root)
            plain.write_text("replacement", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "example.txt"):
                cli.verify(self.root)
            self.file("extra.txt")
            with self.assertRaisesRegex(ValueError, "extra.txt"):
                cli.verify(self.root)

    def test_reject_new_tracks_even_if_declared_after_delivery(self):
        with self.assertRaisesRegex(ValueError, "Unexpected output"):
            cli.check_layout(self.root, "linux", {"old.ogg": "x"})

    def test_command_failure_or_missing_godot_version_cannot_pass(self):
        # A process may exit successfully even though the Godot parser rejected an autoload.
        response = cli.subprocess.CompletedProcess([], 0, stdout=cli.VERSION + "\nSCRIPT ERROR: failed")
        with patch.object(cli.subprocess, "run", return_value=response):
            with self.assertRaisesRegex(ValueError, "Godot"):
                cli.engine_call("fixture", self.root, {}, "--import")
            response.stdout = "different version"
            with self.assertRaisesRegex(ValueError, "Godot"):
                cli.engine_call("fixture", self.root, {}, "--import")


if __name__ == "__main__":
    unittest.main()
