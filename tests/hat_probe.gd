extends Node
## Measures how a thrown man's hat comes down beside him (not a gate suite). SEEDS=1-10 ON=0,1 AIR='{"brim":..}' TRACE=1
const Grip := preload("res://tests/grip_part_kit.gd")
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	Grip.gag("held_part", OS.get_environment("HELD") != "0")
	var span := (OS.get_environment("SEEDS") if OS.get_environment("SEEDS") != "" else "1-10").split("-")
	var ons := (OS.get_environment("ON") if OS.get_environment("ON") != "" else "0,1").split(",")
	if OS.get_environment("AIR") != "":
		var over: Dictionary = JSON.parse_string(OS.get_environment("AIR"))
		for k in over:
			Tuning.value("party.hat_air")[k] = over[k]
	for on in ons:
		Grip.gag("slow_hat", on == "1")
		for sd in range(int(span[0]), int(span[-1]) + 1):
			var r: Dictionary = await Grip.hat_fall(self, sd)
			print("HAT on=%s seed=%d %s" % [on, sd, r.row])
			if OS.get_environment("TRACE") == "1":
				print("   ", r.path)
	for i in 3:   # (is one throw the same twice?)
		var m := await Grip.open(self, {"seed": 11})
		var r := await Grip.toss(self, m, "torso", Grip.ME, Grip.HIM, 0.6)
		print("SAME ", r.stand, " ", m.wizard(1).f.torso.global_position, " ", m.court.rules.losses())
		await Grip.Kit.close(self, m)
	get_tree().quit()
