#!/usr/bin/env python3
"""Ordan private x86-64 playtests. Read-only by default. Python 3.10+, no downloads."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import mmap
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile

VERSION = "4.7.2.stable"
ENGINE = {
    "windows": ("Windows Desktop", "windows_release_x86_64.exe", "Ordan.exe", "dll"),
    "linux": ("Linux", "linux_release.x86_64", "Ordan.x86_64", "so"),
}
PARTS = ("a", "b", "prefinal", "final", "win", "lose")
MUSIC = {"theme_own"} | {f"{room}_{part}_own" for room in ("courtyard", "library") for part in PARTS}
TRACKS = {k: f"art/music/ours/{k}.ogg" for k in MUSIC}
LANGS = "catalog de es es_419 fr it ja ko pl pt_BR ru th tr uk zh_CN zh_TW".split()
IMPORTS = {".glb": "scn", ".ogg": "oggvorbisstr", ".ttf": "fontdata", ".wav": "sample"}
RAW = {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".res", ".vox"}
CREDITS = ("art/CREDITS.md", "art/fonts/OFL-AlegreyaSans.txt", "art/fonts/OFL-Cinzel.txt")
ROOTS = ("art", "scripts", "scenes", "shaders", "data", "i18n")
NATIVE = "native/voxel_core.gdextension"
MANIFEST = "Ordan.playtest.json"
HERE = Path(__file__).resolve().parent


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path, algorithm="sha256"):
    h = hashlib.new(algorithm, usedforsecurity=False)
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def regular(path):
    require(not path.is_symlink() and path.is_file() and path.stat().st_size > 0, f"Missing or invalid file: {path}")
    return path


def read_json(path):
    return json.loads(regular(path).read_text(encoding="utf-8-sig"))


def write_json(path, data):
    path.write_text(json.dumps(data, sort_keys=True, indent=2) + "\n", encoding="utf-8", newline="\n")


def default_templates():
    if sys.platform == "win32":
        base = Path(os.environ["APPDATA"]) / "Godot"
    elif sys.platform == "darwin":
        base = Path.home() / "Library/Application Support/Godot"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    return base / "export_templates" / VERSION


def native_name(platform):
    return f"libvoxelcore.{platform}.template_release.x86_64.{ENGINE[platform][3]}"


def binary(path, platform, extension=False):
    """Check ABI and entry point without loading or running any binary."""
    with regular(path).open("rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as b:
        if platform == "linux":
            ok = b[:6] == b"\x7fELF\x02\x01" and b[18:20] == b"\x3e\x00"
        else:
            start = struct.unpack_from("<I", b, 60)[0] if len(b) >= 64 else 0
            ok = b[:2] == b"MZ" and b[start:start + 6] == b"PE\0\0\x64\x86"
        require(ok, f"Expected {platform} x86-64 binary: {path}")
        require(not extension or b.find(b"voxel_core_init\0") != -1, f"Missing voxel_core_init: {path}")
        versions = re.findall(rb"GLIBC_([0-9]+)\.([0-9]+)\x00", b) if platform == "linux" else []
        return max(((int(a), int(v)) for a, v in versions), default=(0, 0))


def score(root):
    entries = read_json(root / "data/music.json")["files"]
    require(set(entries) == MUSIC | {"courtyard_round", "library_round"}, "Unexpected score entry")
    require(read_json(root / "data/tuning.json")["title.theme"]["value"] == "theme_own", "Wrong title cue")
    pins = read_json(HERE / "portable_music.json")
    require(set(pins) == {Path(p).name for p in TRACKS.values()}, "Incomplete recording pins")
    for key, path in TRACKS.items():
        item = entries[key]
        require(item.get("path") == "res://" + path and item.get("source", "").startswith("ours:"),
                f"Missing or redirected Ordan track: {key}")
        require(all(k in item for k in ("bpm", "bar_beats", "beat_count", "loop", "loop_offset")), f"Incomplete cue: {key}")
        require(digest(regular(root / path)) == pins.get(Path(path).name), f"Ordan recording changed: {key}")
    for key in ("courtyard_round", "library_round"):
        require("path" not in entries[key], f"Unexpected playable cue: {key}")


def asset_allowed(rel):
    """Positive selection, independent of the checkout's editor and ignore state."""
    if rel.startswith("art/music/"):
        return rel in TRACKS.values()
    if rel.startswith("art/audio/"):
        return rel.split("/")[2] in {"clash", "pots", "sfx", "spells", "voices", "wizard_voices"}
    return Path(rel).suffix.lower() not in {".wav", ".ogg", ".mp3"}


def sources(root):
    result = {"project.godot", "default_bus_layout.tres", NATIVE, NATIVE + ".uid"}
    for folder in ROOTS:
        require((root / folder).is_dir(), f"Missing runtime folder: {folder}")
        for base, dirs, files in os.walk(root / folder):
            base = Path(base)
            if ".gdignore" in files:
                dirs.clear()
                continue
            dirs[:] = [d for d in dirs if not d.startswith(".")]
            for name in files:
                path = base / name
                rel = path.relative_to(root).as_posix()
                if name.startswith((".", "~")):
                    continue
                if path.suffix == ".import" and asset_allowed(rel[:-7]):
                    owner = path.with_suffix("")
                    require(owner.suffix in IMPORTS and owner.is_file(), f"Unknown or orphaned import: {rel}")
                if not asset_allowed(rel):
                    continue
                if path.suffix in RAW or path.suffix in IMPORTS:
                    result.add(rel)
                    if (root / (rel + ".uid")).is_file():
                        result.add(rel + ".uid")
    spells = {"art/audio/" + file for event in read_json(root / "data/sounds.json")["events"].values()
              for file in event.get("files", []) if file.startswith("spells/")}
    require(spells and spells == {p for p in result if p.startswith("art/audio/spells/")},
            "Missing or unlisted spell sound in portable files")
    require(len(result) == len({p.casefold() for p in result}), "Case collision in portable files")
    for rel in result:
        file = regular(root / rel)
        require(file.resolve().is_relative_to(root), f"Path escapes project: {rel}")
    return result


def import_files(root, rel):
    """Only include an import's own remap and verified cache pair. Ignore stale editor assets."""
    text = regular(root / (rel + ".import")).read_text(encoding="utf-8")
    src = "res://" + rel
    file = Path(rel)
    key = hashlib.md5(src.encode(), usedforsecurity=False).hexdigest()
    stem = f".godot/imported/{file.name}-{key}"
    target = f"{stem}.{IMPORTS[file.suffix]}"
    paths = re.findall(r'^path[^=]*="([^"]+)"', text, re.M)
    require(paths == ["res://" + target] and re.findall(r'^source_file="([^"]+)"', text, re.M) == [src],
            f"Stale or redirected import metadata: {rel}")
    checksum = stem + ".md5"
    values = dict(re.findall(r'(\w+)="([0-9a-f]+)"', regular(root / checksum).read_text(encoding="utf-8")))
    for name, key in ((rel, "source_md5"), (target, "dest_md5")):
        require(digest(regular(root / name), "md5") == values.get(key), f"Stale Godot import ({key}): {rel}")
    return target, checksum


def plan(root, templates, platforms):
    require('run/main_scene="res://scenes/main.tscn"' in regular(root / "project.godot").read_text(encoding="utf-8"),
            "Unexpected main scene")
    require(regular(templates / "version.txt").read_text().strip() == VERSION, f"Need templates {VERSION}")
    score(root)
    assets = sources(root)
    required = {"scripts/main.gd", "scenes/main.tscn", "scripts/ordan/ordan_score.gd",
                "data/creatures/fold_map.json", "data/schools.json", "data/endings.json", *TRACKS.values()}
    required.update(f"{directory}/{lang}.json" for directory in ("i18n", "i18n/spells", "i18n/creatures") for lang in LANGS)
    require(not required - assets, f"Missing required resources: {sorted(required - assets)}")
    for rel in CREDITS:
        regular(root / rel)
    native = (root / NATIVE).read_text()
    require('entry_symbol = "voxel_core_init"' in native, "Wrong native entry point")
    for platform in platforms:
        lib = "native/bin/" + native_name(platform)
        require(f'{platform}.x86_64 = "res://{lib}"' in native, f"Wrong extension path: {lib}")
        abi = max(binary(root / lib, platform, True), binary(templates / ENGINE[platform][1], platform))
        assets.add(lib)
        print(f"{platform}: x86-64 template and {lib}" + (f" (highest GLIBC tag {abi[0]}.{abi[1]})" if abi[0] else ""))
    pending = set(assets)
    imports, raw, hashes = {}, [], {}
    for rel in sorted(assets):
        if Path(rel).suffix in IMPORTS:
            target, checksum = import_files(root, rel)
            pending.update((rel + ".import", target, checksum))
            imports[rel] = target
        elif Path(rel).suffix in RAW or rel == NATIVE:
            raw.append(rel)
            if rel.endswith((".json", ".vox")):
                hashes[rel] = digest(root / rel)
    # Static references in playable scripts must work on a case-sensitive host.
    for rel in raw:
        if not rel.endswith((".gd", ".tscn")):
            continue
        for ref in re.findall(r"""["']res://([\w+./ -]+\.[\w]+)["']""", (root / rel).read_text(encoding="utf-8")):
            if ref.startswith("tests/") or ref == "art/sky/night_stars.jpg":
                continue  # test/probe commands and an optional unused Arena fallback
            require(ref in assets, f"Missing or case-mismatched resource in {rel}: {ref}")
    print("Verified imports:", dict(Counter(Path(p).suffix for p in imports)))
    total = sum((root / rel).stat().st_size for rel in pending)
    print(f"{len(pending)} staged inputs, {total / 2**20:.1f} MiB, {len(TRACKS)} Ordan music cues")
    return sorted(pending), {"raw": raw, "hashes": hashes, "imports": imports, "score": sorted(TRACKS.values())}


def presets(templates, platforms):
    text = []
    for i, platform in enumerate(platforms):
        label, runtime, _, _ = ENGINE[platform]
        text.append(f"""[preset.{i}]
name="Ordan {platform}"
platform="{label}"
runnable={str(i == 0).lower()}
export_filter="all_resources"
include_filter="*.json,*.vox,*.gdshaderinc"
exclude_filter=""
export_path=""
script_export_mode=0
encrypt_pck=false
encrypt_directory=false

[preset.{i}.options]
custom_template/release={json.dumps((templates / runtime).as_posix(), ensure_ascii=False)}
binary_format/embed_pck=false
binary_format/architecture="x86_64"
debug/export_console_wrapper=0
application/modify_resources=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
""")
    return "\n".join(text)


def child_env(home):
    env = os.environ.copy()
    for name in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        path = home / name
        path.mkdir(parents=True, exist_ok=True)
        env[name] = str(path)
    return env


def engine_call(engine, project, env, *args):
    proc = subprocess.run([str(engine), "--headless", "--single-threaded-scene", "--path", str(project), *map(str, args)],
                          env=env, cwd=project, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8",
                          errors="replace", timeout=1200, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    errors = [s for s in proc.stdout.splitlines() if "ERROR:" in s or "ORDAN_MISSING" in s]
    if proc.returncode or errors or VERSION not in proc.stdout:
        raise ValueError(f"Godot {args[0]} failed (code {proc.returncode}, expected {VERSION})\n"
                         + "\n".join(errors[:12]) + "\n" + proc.stdout[-3600:])
    print("\n".join(s for s in proc.stdout.splitlines() if "WARNING:" in s or "ORDAN_PACK" in s))
    return proc.stdout


def file_hashes(folder):
    files = {}
    for item in folder.rglob("*"):
        require(not item.is_symlink(), f"Link in portable bundle: {item}")
        if item.is_file() and item != folder / MANIFEST:
            files[item.relative_to(folder).as_posix()] = digest(regular(item))
    return files


def check_layout(folder, platform, hashes):
    app = ENGINE[platform][2]
    native = native_name(platform)
    allowed = {app, "Ordan.pck", native, "native/bin/" + native, *[Path(p).name for p in CREDITS]}
    require(not hashes.keys() - allowed, f"Unexpected output: {hashes.keys() - allowed}")
    require({app, "Ordan.pck", *[Path(p).name for p in CREDITS]} <= hashes.keys(), f"Incomplete {platform} output")
    libs = {native, "native/bin/" + native} & hashes.keys()
    require(len(libs) == 1, f"Expected one external library: {native}")
    binary(folder / app, platform)
    lib = libs.pop()
    binary(folder / lib, platform, True)
    with regular(folder / "Ordan.pck").open("rb") as f:
        require(f.read(4) == b"GDPC", "Missing external Godot pack")
    return lib


def verify(folder):
    report = read_json(folder / MANIFEST)
    platform = report["platform"]
    require(report["format"] == 1 and report["engine"] == VERSION and platform in ENGINE, "Unknown playtest format")
    require(report["music"] == sorted(TRACKS.values()), "Unexpected music list")
    hashes = file_hashes(folder)
    check_layout(folder, platform, hashes)
    changed = [name for name in hashes.keys() | report["files"].keys() if hashes.get(name) != report["files"].get(name)]
    require(not changed, f"Unexpected, missing or modified files: {sorted(changed)}")
    print(f"Verified {platform}, {len(hashes)} files, {len(report['music'])} score cues in the checked pack")


def build(root, templates, platforms, engine, out):
    regular(engine)
    require(not out.exists() and not out.is_relative_to(root), "Choose a new output path outside this checkout")
    require(out.parent.is_dir(), f"Missing parent folder: {out.parent}")
    files, expected = plan(root, templates, platforms)
    host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
    require(host is not None, "The checked-in extension supports Windows and Linux x86-64 build hosts")
    if host not in platforms:  # the editor still loads its matching native library during import
        host_lib = "native/bin/" + native_name(host)
        binary(root / host_lib, host, True)
        files.append(host_lib)
    with tempfile.TemporaryDirectory(prefix="ordan-", dir=out.parent) as workspace:
        tmp = Path(workspace)
        src, audit, payload = tmp / "game", tmp / "audit", tmp / "payload"
        env = child_env(tmp / "home")
        audit.mkdir()
        (audit / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        shutil.copyfile(HERE / "portable_pack_check.gd", audit / "audit.gd")
        for rel in files:
            dest = src / rel
            dest.parent.mkdir(exist_ok=True, parents=True)
            shutil.copy2(root / rel, dest)
        (src / "export_presets.cfg").write_text(presets(templates, platforms), encoding="utf-8", newline="\n")
        print("Importing the isolated project with Godot", VERSION, flush=True)
        engine_call(engine, src, env, "--import")
        score(src)
        for track in expected["score"]:
            target, _ = import_files(src, track)
            expected["hashes"][target] = digest(src / target)
        write_json(audit / "expected.json", expected)
        for platform in platforms:
            stage = payload / platform
            stage.mkdir(parents=True)
            app = stage / ENGINE[platform][2]
            print("Exporting and checking", platform, flush=True)
            engine_call(engine, src, env, "--export-release", "Ordan " + platform, app)
            if platform == "linux":
                app.chmod(0o755)
            for src_name in CREDITS:
                shutil.copyfile(root / src_name, stage / Path(src_name).name)
            hashes = file_hashes(stage)
            lib = check_layout(stage, platform, hashes)
            require(hashes[lib] == digest(root / "native/bin" / native_name(platform)), f"Wrong extension bytes: {lib}")
            report = engine_call(engine, audit, env, "--script", "res://audit.gd", "--", stage / "Ordan.pck")
            require("ORDAN_PACK_OK" in report, "Could not confirm exported pack contents")
            write_json(stage / MANIFEST, {"format": 1, "engine": VERSION, "platform": platform,
                                        "music": expected["score"], "files": hashes})
            verify(stage)
        require(not out.exists(), f"Output appeared while building: {out}")
        payload.rename(out)
    print("Private playtest folders:", out)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("action", nargs="?", choices=("plan", "build", "verify"), default="plan")
    p.add_argument("--root", type=Path, default=HERE.parent)
    p.add_argument("--templates", type=Path, help="directory containing version.txt and release templates")
    p.add_argument("--platform", choices=(*ENGINE, "both"), default="both")
    p.add_argument("--godot", type=Path, help="path to the local Godot 4.7.2 editor")
    p.add_argument("--out", type=Path, help="new parent directory for build, single platform directory for verify")
    a = p.parse_args(argv)
    try:
        if a.action == "verify":
            require(a.out is not None, "verify requires --out path/to/windows or path/to/linux")
            verify(a.out.resolve())
        else:
            root = a.root.resolve()
            templates = (a.templates or default_templates()).resolve()
            platforms = list(ENGINE) if a.platform == "both" else [a.platform]
            if a.action == "build":
                require(a.godot is not None and a.out is not None, "build requires --godot and --out")
                build(root, templates, platforms, a.godot.resolve(), a.out.resolve())
            else:
                plan(root, templates, platforms)
        return 0
    except (ValueError, OSError, KeyError, TypeError, subprocess.TimeoutExpired) as exc:
        print("Ordan playtest:", exc, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
