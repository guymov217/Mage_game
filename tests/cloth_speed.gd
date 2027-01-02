extends Node
## What a blow's cloth costs and what it leaves, blow by blow (docs/tech/engine_crash.md, the slow cloth step):
##   godot --headless --fixed-fps 120 --path . -- --probe cloth_speed [--plain]
## --plain: without the C++ core (a machine it was not built for): slower, and the very same hashes.
## Each line: the blow, what its cloth step took (us), the cloth's hash after it. A change for speed alone leaves every hash as it was
## (the last line has them all in one). Hashes are of the cells' own bytes, which are what is drawn.
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--plain"):
		ClothLayout._core_asked = true   # (asked already, and none there)
		ClothLayout._core = null
	var c := Courtyard.open(self, true)
	await _steps(90)
	var cl := ClothLayer.current
	var sizes := []
	for s: ClothSurface in cl.surfaces:
		sizes.append([String(s.p.part_name) if s.hat == null else "hat", s.n, s.lay.buckets.size()])
	print("CS cells ", sizes)
	var all := []
	for side in 2:
		var f: Fighter = (c.wizards[side] as Wizard).f
		var src: Vector3 = (c.wizards[1 - side] as Wizard).f.torso.global_position
		var rows := Kit.matrix(f)
		for up in [0.18, 0.06, -0.06, -0.18]:
			rows.append(["light cut %.2f" % up, f.torso, "cut", "air", 18.0, up])
		for nm in ["thighL", "thighR", "shinL", "upperR", "forearmR", "head"]:
			rows.append(["cut " + nm, Kit.part_named(f, nm), "cut", "air", 18.0, 0.05])
			rows.append(["stab " + nm, Kit.part_named(f, nm), "stab", "ice", 25.0, -0.02])
		rows.append(["burn", f.torso, "burn", "fire", 0.0, 0.1])
		rows.append(["burn thigh", Kit.part_named(f, "thighL"), "burn", "fire", 0.0, -0.1])
		rows.append(["frost", f.torso, "blunt", "ice", 0.0, -0.15])
		rows.append(["shatter", f.torso, "blunt", "earth", 12.0, -0.15])
		rows.append(["soak", f.torso, "blunt", "water", 4.0, 0.0])
		for r: Array in rows:
			if not is_instance_valid(r[1]):
				continue
			var k0 := cl.hit_us.size()
			var o0 := cl.op_us.duplicate(true)
			var t0 := Time.get_ticks_usec()
			Kit.strike(f, r[1], src, r[2], r[3], r[4], r[5])
			var all_us := Time.get_ticks_usec() - t0
			var us := 0
			for q in range(k0, cl.hit_us.size()):
				us += int(cl.hit_us[q])
			var ops := {}
			for op: String in cl.op_us:
				var d := int(cl.op_us[op][1]) - int((o0.get(op, [0, 0, 0]) as Array)[1])
				if d > 0:
					ops[op] = d
			var h := ClothLayer.state_hash(f)
			all.append(h)
			print("CS %d %-24s cloth %5d us of %6d, ops %s, hash %d" % [side, r[0], us, all_us, ops, h])
		for k in 4:
			var fo: VoxelPart = f.arm.L.fore
			var t0 := Time.get_ticks_usec()
			Kit.blade_through(f, fo, Kit.loose_mid(fo, ClothLayout.R_BELL_L) + Vector3(0, 0.02 * k, 0), Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)
			var h := ClothLayer.state_hash(f)
			all.append(h)
			print("CS %d sweep %d %d us, hash %d" % [side, k, Time.get_ticks_usec() - t0, h])
	var ticks := 0
	var frames := 0
	for k in 240:
		await get_tree().physics_frame
		ticks += cl.tick_us
		frames += cl.frame_us
		if k % 60 == 59:
			for w in c.wizards:
				all.append(ClothLayer.state_hash((w as Wizard).f))
	var us: Array = cl.hit_us.duplicate()
	us.sort()
	print("CS hit median %d p90 %d worst %d of %d; slow step mean %d us, frame %d us; ops %d, pieces %d" % [us[us.size() / 2], us[int(us.size() * 0.9)], us[-1], us.size(), ticks / 240, frames / 240, cl.ops.size(), cl.spawned])
	print("CS ops ", cl.op_us)
	print("CS ALL %d of %d" % [hash(all), all.size()])
	get_tree().quit(0)
