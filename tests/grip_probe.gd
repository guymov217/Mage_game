extends Node
const Grip := preload("res://tests/grip_part_kit.gd")
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var m := await Grip.open(self)
	var f := m.wizard(1).f
	for p: VoxelPart in f.parts:
		print("PART ", p.part_name, " ", snappedf(p.mass, 0.01), " ", p.global_position - f.torso.global_position)
	print("S ", f.S, " grav ", f.gravity, " eng ", ProjectSettings.get_setting("physics/3d/default_gravity"), " gs ", f.torso.gravity_scale)
	await Grip.Kit.close(self, m)
	for on: bool in [true]:
		Grip.gag("held_part", on)
		for part: String in Grip.PARTS:
			m = await Grip.open(self)
			var log := []
			var r := await Grip.toss(self, m, part, Grip.ME, Grip.HIM, 0.0, func(ff: Fighter, i: int, _k: Knockback) -> void:
				if i in [0, 20, 41, 60, 80, 100]:
					var o := Grip.pose(ff)
					o.w = snappedf(ff.torso.angular_velocity.length(), 0.1)
					o.cy = snappedf(Knockback.com(ff).y, 0.01)
					log.append([i, o]))
			print("GRIP on=%s %s struck=%s hold=%d down=%s stand=%d alive=%s lost=%d v=%.2f" % [on, part, r.struck, r.hold, r.get("down"), r.stand, r.alive, r.lost, (r.get("v", Vector3.ZERO) as Vector3).length()])
			for e in log:
				print("    ", e)
			await Grip.Kit.close(self, m)
	get_tree().quit()
