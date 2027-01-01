extends "res://tests/air_kit.gd"
## Numbers of the throws with the body in the air and as it was (main.gd -- --probe air_probe; headless; not in the gate).
const THROWS := [["push", Vector3(1, 0.1, 0), 240], ["toss", Vector3(3.0, 6.0, 0), 200], ["toss", Vector3(-3.0, 6.0, 0), 200], ["toss", Vector3(0, 6.0, 3.0), 200], ["toss", Vector3(1.0, 3.2, 0), 200], ["spring", Vector3.ZERO, 330], ["lift", Vector3.ZERO, 480]]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for on in [false, true]:
		AirBody.on = on
		await open({"headless": true})
		for th: Array in THROWS:
			if OS.get_environment("STEPS") != "" and th[0] not in OS.get_environment("STEPS").split(","):
				continue
			await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
			var hp := f.blood
			var lost := f.parts.reduce(func(a, p): return a + p.fx.size() - p.alive_count, 0)
			await throw(th[0], th[1], th[2])
			var d := down_at()
			var hi := 0.0
			var lo := 9.0
			var vm := 0.0
			var lean := 1.0
			var back := 0
			for i in trace.size():
				var e: Dictionary = trace[i]
				hi = maxf(hi, e.com.y)
				vm = minf(vm, e.v.y)
				lean = minf(lean, e.up)
				if not e.ground:
					back = i
			print("AIR %s %-6s %s down %s com %s top %.2f vmin %.2f end %s up_min %.2f last_air %d state %s lost %d %s" % [on, th[0], th[1], d.get("i"), d.get("com"), hi, vm, trace[-1].at, lean, back, f.state, f.parts.reduce(func(a, p): return a + p.fx.size() - p.alive_count, 0) - lost, f.air.landings.back() if on and not f.air.landings.is_empty() else ""])
			if OS.get_environment("STEPS") != "":
				for i in range(0, mini(trace.size(), 240), 4):
					var e: Dictionary = trace[i]
					print("  %d %s y %.2f vy %.2f x %.2f k %.2f up %.2f %s" % [i, e.state, e.com.y, e.v.y, e.com.x, e.k, e.up, e.kind])
			await steps(300)
		await Kit.close(self, m)
	get_tree().quit()
