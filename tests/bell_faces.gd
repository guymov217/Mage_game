extends "res://tests/duel_a_kit.gd"
## How often a man thrown into a market bell leaves the print of his face, and what it costs him (a probe, not a suite).
##   -- --probe bell_faces     N=16  HEAD_MPS=5   Each row tells the steps after the ring at which his head was on the bronze,
##   how far it was before his trunk then (m), and how squarely his face looked at it (1: straight, -1: the back of his head).
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const PARTS := ["torso", "torso", "head", "upperArmL", "torso", "shinR", "thighL", "forearmR"]


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 16
	var sums := [0, 0, 0.0, 0, 0]
	if OS.has_environment("HEAD_MPS"):
		(Tuning.value("party.smash") as Dictionary)["bell_head_mps"] = float(OS.get_environment("HEAD_MPS"))
	for i in n:
		seed(9000 + i)
		var m := Kit.start(self, {"mode": "net", "arena": "bell_market", "party": true, "players": 2, "round_s": 40.0, "final_test_at_s": 39.0,
			"dedicated": true, "local_slot": 1})
		m._fight()
		var pulses := m.court.get_node_or_null("PartyRules")
		if pulses != null:
			pulses.set_physics_process(false)
		var p := Bells.bell(m, i % 2)
		var f := m.wizard(1).f
		await Bells.stand(self, m, p, 0, 1, 2.6 + 0.15 * (i % 5))
		var part: VoxelPart = f.by_name[PARTS[i % PARTS.size()]]
		var from := part.global_position + (m.wizard(0).f.torso.global_position - f.torso.global_position).slide(Vector3.UP).normalized() * 1.1
		var vox := _vox(f)
		var blood := f.blood
		SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": from, "to": part.global_position, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800007 + i})
		var rang := -1
		var on := []
		var face := 0.0
		for k in 420:
			await Kit.steps(self, 1)
			if rang < 0:
				Bells.aim(m, 0, p.foot, 1)
				if p.state != m.court.relics.READY:
					rang = k
			face = maxf(face, p.face)
			if rang >= 0 and k - rang <= 90 and m.court.relics._head_on(f, p.body):
				var foot := (p.foot as Vector3)
				var lead := (f.torso.global_position - foot).slide(Vector3.UP).length() - (f.head.global_position - foot).slide(Vector3.UP).length()
				var in_ := (foot - f.head.global_position).slide(Vector3.UP).normalized()
				on.append([k - rang, snappedf(lead, 0.01), snappedf((PD.quat_of(f.head) * Vector3.BACK).dot(in_), 0.01)])
		var took := vox - _vox(f)
		sums[0] += int(rang >= 0)
		sums[1] += int(face > 0.0)
		sums[2] += took
		sums[3] += int(not on.is_empty())
		sums[4] += int(not f.alive)
		print("FACE ", i, " ", part.part_name, " rang ", rang, " face ", snappedf(face, 0.01), " head on ", on.slice(0, 4), " of ", on.size(), " lead most ", on.map(func(x: Array) -> float: return x[1]).max() if not on.is_empty() else "-",
			" vox ", took, " blood ", snappedf(blood - f.blood, 0.1), " head hp ", snappedf(f.head.hp, 0.1))
		await Kit.close(self, m)
	print("FACES rang ", sums[0], " printed ", sums[1], " head on the bronze ", sums[3], " of ", n, ", voxels a throw ", snappedf(sums[2] / n, 0.1), ", dead ", sums[4])
	get_tree().quit()


func _vox(f: Fighter) -> int:
	var n := 0
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			n += part.alive.count(1)
	return n
