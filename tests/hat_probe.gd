extends Node
## Measures how a thrown man's hat comes down beside him (not a gate suite). SEEDS=1-10 ON=0,1 HELD=0 LIE=0 AIR='{"brim":..}' TRACE=1
const Grip := preload("res://tests/grip_part_kit.gd")
func _ready() -> void:
	_run.call_deferred()
func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _run() -> void:
	Grip.gag("held_part", _env("HELD", "1") == "1")
	Grip.gag("lie_there", _env("LIE", "1") == "1")
	var span := _env("SEEDS", "1-10").split("-")
	(Tuning.value("party.hat_air") as Dictionary).merge(JSON.parse_string(_env("AIR", "{}")), true)
	for on in _env("ON", "0,1").split(","):
		Grip.gag("slow_hat", on == "1")
		for sd in range(int(span[0]), int(span[-1]) + 1):
			var r: Dictionary = await Grip.hat_fall(self, sd)
			print("HAT on=%s seed=%d %s" % [on, sd, r.row])
			if _env("TRACE", "0") == "1":
				print("   ", r.path)
	get_tree().quit()
