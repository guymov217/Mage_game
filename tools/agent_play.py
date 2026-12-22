"""Offline, screenshot-only input bridge. Never run a command supplied by the observer."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
MAX_BYTES, MAX_ACTIONS, LIMIT = 16384, 96, 360
KEYS = set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") | {
    "ENTER", "ESC", "SPACE", "TAB", "SHIFT", "BACKSPACE", "UP", "DOWN", "LEFT",
    "RIGHT", "HOME", "END", "PAGEUP", "PAGEDOWN", *(f"F{i}" for i in range(1, 13)),
}
BUTTONS = {"left", "right", "middle"}
STATUSES = {"ready", "closed", "expired", "unavailable", "invalid"}
ROUTES = ("art", "data", "i18n", "scenes", "scripts", "shaders", "tests", "native", ".godot/imported")
SINGLE = ("project.godot", "default_bus_layout.tres", ".godot/global_script_class_cache.cfg",
          ".godot/extension_list.cfg", ".godot/uid_cache.bin")
DEVICE_BINDINGS = {"Input." + key: "AgentDevices." + key for key in (
    "mouse_mode", "is_mouse_button_pressed", "is_physical_key_pressed", "get_joy_axis"
)}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def plain(path):
    """Only follow regular entries on disk, never links into the source or another profile."""
    info = path.lstat()
    return (stat.S_ISREG(info.st_mode) or stat.S_ISDIR(info.st_mode)) and not (
        getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT)


def number(v, lo, hi):
    return type(v) is int and lo <= v <= hi


def duration(action):
    require(isinstance(action, list) and 2 <= len(action) <= 4 and type(action[0]) is str, "invalid action")
    kind, x = action[:2]
    if kind == "wait" and len(action) == 2 and number(x, 1, LIMIT):
        return x
    if kind in ("move", "delta") and len(action) == 4:
        limits = ((0, 1599), (0, 899)) if kind == "move" else ((-3200, 3200), (-1800, 1800))
        if number(x, *limits[0]) and number(action[2], *limits[1]) and number(action[3], 1, LIMIT):
            return action[3]
    if type(x) is str:
        if kind == "wheel" and len(action) == 2 and x in ("up", "down"):
            return 2
        if (kind in ("key", "tap") and x in KEYS) or (kind in ("mouse", "click") and x in BUTTONS):
            if kind in ("tap", "click") and len(action) == 2:
                return 2
            if kind in ("key", "mouse") and len(action) == 3 and number(action[2], 0, 1):
                return 1
    raise ValueError("invalid input name, duration or bounds")


def packet(sequence, actions, *, close=False):
    require(number(sequence, 1, 10000), "invalid step")
    if close:
        require(actions == [], "unexpected actions on close")
    else:
        require(type(actions) is list and 1 <= len(actions) <= MAX_ACTIONS, "send 1 to 96 actions")
        require(sum(map(duration, actions)) <= LIMIT, "step exceeds 360 frames")
    raw = json.dumps({"step": sequence, "actions": actions}, separators=(",", ":")).encode("ascii")
    require(len(raw) <= MAX_BYTES, "input packet too large")
    return raw


def device_copy(relative, text):
    """Only the offline snapshot has a virtual pointer, student clock and disabled Steam init."""
    if relative == "project.godot":
        require(text.count("[autoload]") == 1 and "AgentDevices=" not in text, "unexpected project")
        return text.replace("[autoload]", '[autoload]\nAgentDevices="*res://tests/agent_play_device.gd"')
    if relative == "scripts/net/net.gd":
        require(text.count("\n\t_init_steam()\n") == 1, "unrecognized Steam boot")
        text = text.replace("\n\t_init_steam()\n", "\n\t# No Steam in this isolated snapshot.\n")
    if relative == "scripts/ordan/hub/lesson_slate.gd":
        stamp = "Time.get_ticks_usec() / 1000000.0"
        require(text.count(stamp) == 1, "unexpected slate clock")
        text = text.replace(stamp, "AgentDevices.elapsed")
    if relative.startswith("scripts/") and relative.endswith(".gd"):
        require(not any(op in text for op in ("Input.warp_mouse(", "Input.set_mouse_mode(",
                                               "DisplayServer.mouse_set_mode(", "DisplayServer.warp_mouse(")),
                "unvirtualized pointer operation")
        for original, replacement in DEVICE_BINDINGS.items():
            text = text.replace(original, replacement)
    return text


def prepare(project, lab):
    project, lab = project.resolve(strict=True), lab.resolve()
    require(lab != project and project not in lab.parents, "use an empty location outside the source tree")
    require(not lab.exists(), "prepare a new lab folder")
    require((project / "project.godot").is_file() and (project / ".godot/imported").is_dir(),
            "an imported Ordan development checkout is required")
    files = [project / name for name in SINGLE]
    for folder in ROUTES:
        base = project / folder
        require(plain(base), "links not permitted in project")
        for directory, dirs, names in os.walk(base):
            root = Path(directory)
            require(all(plain(root / sub) for sub in dirs), "links not permitted in project")
            for name in names:
                if name.lower().endswith((".log", ".avi", ".mp4", ".pdb", ".tmp")) or name == "override.cfg":
                    continue
                files.append(root / name)
    require(all(plain(p) and p.is_file() for p in files), "missing runtime files or linked asset")
    lab.mkdir()
    need = sum(p.stat().st_size for p in files) + (1024 << 20)
    require(shutil.disk_usage(lab).free >= need, "reserve another GiB beyond the snapshot")
    copy = lab / "project"
    for source in files:
        relative = source.relative_to(project).as_posix()
        target = copy / relative
        target.parent.mkdir(exist_ok=True, parents=True)
        if relative == "project.godot" or (relative.startswith("scripts/") and relative.endswith(".gd")):
            text = device_copy(relative, source.read_text(encoding="utf8"))
            target.write_text(text, encoding="utf8")
        else:
            shutil.copyfile(source, target)
    for name in ("agent_play.gd", "agent_play_device.gd", "test_agent_play_device.gd"):
        shutil.copyfile(ROOT / "tests" / name, copy / "tests" / name)
    (lab / "boards").mkdir()
    (lab / "private").mkdir()
    (copy / ".blind-qa").write_text("Ordan screenshot lab v1\n", encoding="ascii")
    return copy


def settings(lab, name, engine):
    require(re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,31}", name), "use an ASCII session identifier")
    lab = lab.resolve(strict=True)
    project = lab / "project"
    require(all(plain(lab / part) for part in ("private", "boards", "project", "project/.blind-qa")),
            "use a prepared lab")
    require(not (project / "override.cfg").exists(), "unexpected override in lab")
    exe = Path(engine).resolve(strict=True)
    require(lab not in exe.parents, "use an operator-supplied engine outside the lab")
    require(exe.is_file() and (os.name != "nt" or exe.suffix.lower() == ".exe"), "use the Godot executable")
    board = lab / "boards" / name
    board.mkdir()
    home = Path(tempfile.mkdtemp(prefix="agent-", dir=lab / "private"))
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith(("ORDAN_", "STEAM", "NET_"))}
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        env[key] = str(home)
    if os.name != "nt":
        for key in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[key] = str(home)
    env.update(ORDAN_PLAY_LAB=str(lab), ORDAN_PLAY_BOARD=str(board), ORDAN_PLAY_HOME=str(home))
    command = [str(exe), "--path", str(project), "--single-threaded-scene", "--fixed-fps", "60",
               "--audio-driver", "Dummy", "--windowed", "--resolution", "1600x900",
               "--position", "-2900,-2100", "--log-file", str(home / "engine.log"),
               "--", "--probe", "agent_play"]
    return board, command, env


def serve(lab, name, engine):
    board, cmd, env = settings(lab, name, engine)
    print(board, flush=True)
    # Operator command only. Never accept an executable, path or argument
    # from the shared board. No shell, keyboard hook or desktop controller.
    result = subprocess.run(cmd, cwd=lab / "project", env=env, stdin=subprocess.DEVNULL,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=False,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return result.returncode


def read_status(board):
    status = board / "status.json"
    try:
        require(plain(status) and status.stat().st_size <= 128, "invalid response")
        info = json.loads(status.read_text(encoding="ascii"))
    except (FileNotFoundError, PermissionError, json.JSONDecodeError):
        return None
    require(type(info) is dict and set(info) == {"step", "status"} and number(info["step"], 0, 10000)
            and type(info["status"]) is str and info["status"] in STATUSES, "invalid response")
    return info


def wait_for(board, sequence, timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        info = read_status(board)
        if info and (info["step"] >= sequence or info["status"] != "ready"):
            return info
        time.sleep(0.08)
    raise ValueError("No new frame yet. Read the board again before sending another step.")


def observe(board, timeout=120, actions=None, *, close=False):
    require(plain(board) and board.is_dir() and board.parent.name == "boards", "invalid board")
    info = wait_for(board, 0, timeout)
    gate = board / "inflight"
    pending = 0
    if gate.exists():
        require(plain(gate) and gate.stat().st_size <= 6, "invalid step marker")
        value = gate.read_text(encoding="ascii").strip()
        require(value.isdigit() and number(int(value), 1, 10000), "invalid step marker")
        pending = int(value)
        if actions is None and info["step"] < pending:
            info = wait_for(board, pending, timeout)
    if actions is not None:
        require(info["status"] == "ready", "session has ended")
        step = info["step"] + 1
        raw = packet(step, actions, close=close)
        # One writer only. Even a timeout cannot reapply an accepted step.
        if pending:
            require(pending < step, "a previous step is still running")
            gate.unlink()
        with gate.open("x", encoding="ascii") as out:
            out.write(str(step))
        target = board / "next.json"
        require(not target.exists(), "another step is waiting")
        tmp = board / (uuid.uuid4().hex + ".tmp")
        with tmp.open("xb") as out:
            out.write(raw)
        tmp.replace(target)
        info = wait_for(board, step, timeout)
    if info["status"] == "ready":
        photo = board / ("frame%d.png" % (info["step"] % 2))
        require(plain(photo) and photo.is_file(), "missing frame")
        return str(photo.resolve())
    require(info["status"] == "closed", "session ended without a picture")
    return "closed"


def main(argv=None):
    cli = argparse.ArgumentParser(description=__doc__)
    sub = cli.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("prepare", help="operator only, once per game revision")
    p.add_argument("--lab", required=True, type=Path)
    p.add_argument("--project", type=Path, default=ROOT)
    p = sub.add_parser("serve", help="operator only, one running process per fresh session")
    p.add_argument("--lab", required=True, type=Path)
    p.add_argument("--name", required=True)
    p.add_argument("--godot", default=os.getenv("GODOT", ""))
    for name in ("view", "step", "stop"):
        p = sub.add_parser(name)
        p.add_argument("--board", required=True, type=Path)
        p.add_argument("--timeout", type=int, choices=range(1, 601), metavar="SECONDS", default=120)
        if name == "step":
            p.add_argument("--actions", required=True, help="JSON list or '-' for standard input")
    args = cli.parse_args(argv)
    try:
        if args.cmd == "prepare":
            print(prepare(args.project, args.lab))
        elif args.cmd == "serve":
            return serve(args.lab.resolve(), args.name, args.godot)
        else:
            actions = None
            if args.cmd == "step":
                raw = sys.stdin.read(MAX_BYTES + 1) if args.actions == "-" else args.actions
                require(len(raw) <= MAX_BYTES, "input too large")
                actions = json.loads(raw)
                require(type(actions) is list, "expected action list")
            print(observe(args.board, args.timeout, [] if args.cmd == "stop" else actions, close=args.cmd == "stop"))
    except (OSError, ValueError, UnicodeError, RecursionError) as exc:
        print(f"Agent play: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
