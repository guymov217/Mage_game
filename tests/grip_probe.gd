extends Node
## How a man hangs by each part, and how long he is down (not a gate suite). PARTS=shinR,torso  PULL='{"hold_s":0.4}|{..}'
const Grip := preload("res://tests/grip_part_kit.gd")
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	for pull: String in (OS.get_environment("PULL") if OS.get_environment("PULL") != "" else "{}").split("|"):
		Tuning.value("party.held_part").merge(JSON.parse_string(pull), true)
		for part: String in (OS.get_environment("PARTS").split(",") if OS.get_environment("PARTS") != "" else Grip.PARTS):
			var m := await Grip.open(self)
			var log := []
			var r := await Grip.toss(self, m, part, Grip.ME, Grip.HIM, 0.0, func(f: Fighter, i: int, k: Knockback) -> void:
				if i % 15 == 0 and i <= 180:
					var o := Grip.pose(f)
					log.append("%s%d: up %.2f head %.2f torso %.2f boots %.2f %.2f cy %.2f" % ["" if not k.grips.is_empty() else "*", i, o.up, o.head, o.torso, o.shinL, o.shinR, Knockback.com(f).y]))
			print("GRIP %s %s struck=%s hold=%d down=%s stand=%d alive=%s lost=%d v=%.2f" % [pull, part, r.struck, r.hold, r.get("down"), r.stand, r.alive, r.lost, (r.get("v", Vector3.ZERO) as Vector3).length()])
			print("    ", "\n    ".join(log))
			await Grip.Kit.close(self, m)
	get_tree().quit()
