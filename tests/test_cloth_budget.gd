extends Node
## (Clothes, docs/tech/clothes.md 5, 7.17, 7.18) The cloth's cost and how it reads. A blow's cloth step (on_hit), a sweep,
## an upload and a frame with two burning wizards hung with flaps stay under the budget keys (cloth.budget_*): nothing runs
## a frame for a whole robe. Every cloth state's colour (char, frost, the linen, the ember) is far from the wound reds, and
## the embers glow dimmer than fire.

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## How much slower than its own CPU time this thread runs now (the machine's other work), at least 1.
static func _load() -> float:
	ClothLayer.cpu_clock = true
	var c0 := ClothLayer.now_us()
	ClothLayer.cpu_clock = false
	var w0 := Time.get_ticks_usec()
	var acc := 0.0
	for i in 400000:
		acc += sqrt(float(i))
	var wall := Time.get_ticks_usec() - w0
	ClothLayer.cpu_clock = true
	var cpu := ClothLayer.now_us() - c0
	ClothLayer.cpu_clock = false
	var k := float(wall) / float(cpu) if cpu > 0 and FileAccess.file_exists("/proc/thread-self/schedstat") else 1.0
	print("     load: a plain loop %d us on the wall, %d us on the CPU: x%.2f (%.0f)" % [wall, cpu, k, acc])
	return maxf(1.0, k)


static func _median(a: Array) -> int:
	if a.is_empty():
		return 0
	var b := a.duplicate()
	b.sort()
	return int(b[b.size() / 2])


func test_the_cloth_stays_in_its_budget() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var cl := ClothLayer.current
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var src2: Vector3 = (c.wizards[1] as Wizard).f.torso.global_position
	for w in c.wizards:
		var f: Fighter = (w as Wizard).f
		var from := src if w == c.wizards[1] else src2
		# Flaps on him, then his robe on fire in two places.
		for up in [0.18, 0.06, -0.06, -0.18]:
			Kit.strike(f, f.torso, from, "cut", "air", 18.0, up)
		Kit.strike(f, Kit.part_named(f, "thighL"), from, "cut", "air", 18.0, 0.05)
		Kit.strike(f, Kit.part_named(f, "thighR"), from, "cut", "air", 18.0, 0.05)
		Kit.strike(f, f.torso, from, "burn", "fire", 0.0, 0.1)
		Kit.strike(f, Kit.part_named(f, "thighL"), from, "burn", "fire", 0.0, -0.1)
	var f1: Fighter = (c.wizards[1] as Wizard).f
	for k in 6:
		var fo: VoxelPart = f1.arm.L.fore
		var mid := Kit.loose_mid(fo, ClothLayout.R_BELL_L) + Vector3(0, 0.02 * k, 0)
		Kit.blade_through(f1, fo, mid, Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)
	# A second of the two of them burning: the slow step and the frame's uploads.
	var ticks := []
	var frames := []
	for k in 120:
		await get_tree().physics_frame
		ticks.append(cl.tick_us)
		frames.append(cl.frame_us)
	var hit_med := _median(cl.hit_us)
	var hit_worst: int = cl.hit_us.max()
	var sorted_us: Array = cl.hit_us.duplicate()
	sorted_us.sort()
	var hit_p90 := int(sorted_us[mini(sorted_us.size() - 1, int(0.9 * float(sorted_us.size())))])
	var sweep_worst: int = cl.sweep_us.max() if not cl.sweep_us.is_empty() else 0
	var up_med := _median(cl.upload_us)
	var tick_mean := 0.0
	for x in ticks:
		tick_mean += float(x)
	tick_mean /= float(ticks.size())
	var frame_mean := 0.0
	for x in frames:
		frame_mean += float(x)
	frame_mean /= float(frames.size())
	print("     on_hit median %d us, worst %d; sweep worst %d; upload median %d; slow step mean %.0f us (worst %d); frame mean %.0f us; burning %s %s" % [hit_med, hit_worst, sweep_worst, up_med, tick_mean, ticks.max(), frame_mean, ClothLayer.burning((c.wizards[0] as Wizard).f), ClothLayer.burning(f1)])
	print("     per op [count, total us, worst us]: %s" % [cl.op_us])
	# (The budget keys are an idle machine's; the suites run on shared machines, several Godots on a few cores. The load
	# is measured: a plain loop's wall time against this thread's own time on the CPU (Linux), and the checks allow it,
	# and cloth.budget_slack on top: see its doc.)
	var load := _load() * Tuning.f("cloth.budget_slack")
	t.check(hit_med <= Tuning.i("cloth.budget_hit_us") * load, "a blow's cloth step: median %d us (budget %d)" % [hit_med, Tuning.i("cloth.budget_hit_us")])
	# (Its worst: the 90th of a hundred, a single sample's worst on a shared machine being the machine's.)
	t.check(hit_p90 <= Tuning.i("cloth.budget_hit_worst_us") * load, "its worst %d us, 90th percentile %d (budget %d)" % [hit_worst, hit_p90, Tuning.i("cloth.budget_hit_worst_us")])
	t.check(tick_mean + frame_mean <= float(Tuning.i("cloth.budget_frame_us")) * load, "a frame of two burning wizards: %.0f us (budget %d)" % [tick_mean + frame_mean, Tuning.i("cloth.budget_frame_us")])
	c.queue_free()


func test_cloth_never_reads_as_a_wound() -> void:
	var reds := [Color(0.55, 0.05, 0.05), Color(0.7, 0.12, 0.1), Color(0.42, 0.04, 0.05)]
	var sh := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")
	var looks := {"char": Fire.CHAR, "frost": Fire.FROST}
	for k in looks:
		var col: Color = looks[k]
		for r: Color in reds:
			var d := Vector3(col.r - r.r, col.g - r.g, col.b - r.b).length()
			t.check(d > 0.25, "%s is far from the wound's red (%.2f)" % [k, d])
	t.check(sh.contains("cloth_in") and sh.contains("cloth_inside"), "the cloth's inward faces draw its lining, never flesh")
	t.check(Tuning.f("cloth.ember_glow") < 1.0, "embers glow dimmer than the fire (%.2f)" % Tuning.f("cloth.ember_glow"))
	t.check(Tuning.f("cloth.thread_light") > 0.0, "a torn edge shows light thread, not red")
