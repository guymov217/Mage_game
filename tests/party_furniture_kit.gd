extends "res://tests/duel_a_kit.gd"
## What the furniture's suites share (test_party_furniture, test_party_rooms): a social room, its pieces, one real throw.
const Kit := preload("res://tests/duel_c_kit.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Toss := preload("res://scripts/duel/party_throw.gd")
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
const Mess := preload("res://scripts/ordan/maps/furniture_mess.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const Z := -1.95   # the tea table's, on the east side
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "round_s": 60.0, "final_test_at_s": 58.0}


func _room(o := {}) -> DuelMatch:
	var opts := OPTS.duplicate()
	opts.merge(o, true)
	var m := Kit.start(self, opts)
	t.check(await Kit.wait_phase(self, m, "bow", 600), "party bow")
	for ci: CasterInput in m.inputs:   # (a group's fight waits for every seat's bow)
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 60), "party fight")
	await Kit.steps(self, 40)
	return m


## The courtyard as the two behind the seats alone furnish it: for a throw whose numbers hang on the solver's order.
func _bare(o := {}) -> DuelMatch:
	var fun: Dictionary = Tuning.entry("party.fun").value
	fun.heave = false
	var m := await _room(o)
	fun.heave = true
	return m


static func _find(m: DuelMatch, model: String, east := true) -> Breakable:
	for b: Breakable in Breakable.all:
		if m.court.is_ancestor_of(b) and b.model == model and (b.global_position.x > 0.0) == east:
			return b
	return null


static func _mess(m: DuelMatch) -> Mess:
	for n in m.court.get_children():
		if n is Mess:
			return n
	return null


func _paired(f: Fighter, wall: Object, at: Vector3) -> String:
	for body: VoxelPart in f.parts:
		if not is_instance_valid(body) or not body.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		if state == null:
			continue
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i) == wall and state.get_contact_collider_position(i) == at:
				return String(body.host_part(state.get_contact_local_shape(i)).part_name)
	return ""


## The rival stands at `stand`, a Telekinesis Bolt from 1.8 m on his `back` side lifts him, and in the grip the thrower's
## camera turns to `yaw` (0 = +Z, PI/2 = +X) and `pitch` (up: a lob). Follows him until he stands (at most `ticks`: he lies in it a moment first). A row of what was seen.
func _throw(m: DuelMatch, prop: Breakable, stand: Vector3, yaw: float, back := Vector3.BACK, ticks := 620, pitch := 0.0) -> Dictionary:
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	var model := prop.model
	f.teleport(stand)
	await Kit.steps(self, 32)
	var at := f.torso.global_position
	var row := {"from": at, "gripped": false, "blows": [], "paired": [], "way": -INF, "stood": -1, "loose": 0, "speed_in": 0.0, "speed_after": 0.0, "cues": []}
	prop.hit.connect(func(_b, p: Vector3, J: float, dir: Vector3) -> void:
		row.blows.append([p, J, dir])
		row.paired.append(_paired(f, prop, p)))
	var piece := SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + back * 1.8, "to": at,
		"size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800011 + knock.record.size()})
	t.check(piece != null, "a solid bolt")
	for i in 50:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	row.gripped = not knock.grips.is_empty() and knock.grips[0].get("thrower") == 0
	if not row.gripped:
		print("   no grip: ", knock.record.slice(-1))
		return row
	row.held = f.torso.global_position
	await Kit.steps(self, 8)
	var client := Commands.new()
	client.aim(yaw, pitch)
	t.check(Commands.new().apply(m, client.sample(m.round_i), 0), "ordinary aim packet in the grip")
	var axis := Vector3(sin(yaw), 0, cos(yaw))
	var before := Vector3.ZERO
	var flew := false
	for i in ticks:
		await Kit.steps(self, 1)
		var v := Knockback.com_velocity(f)
		if knock.grips.is_empty():
			flew = true
		if row.blows.size() == 1 and row.speed_in == 0.0:
			row.speed_in = before.length()
			row.hit_way = (f.torso.global_position - at).dot(axis)
			await Kit.steps(self, 2)
			row.speed_after = Knockback.com_velocity(f).dot(axis)
		before = v
		row.way = maxf(row.way, (f.torso.global_position - at).dot(axis))
		var mess := _mess(m)
		if mess != null:
			row.cues = mess.cues.duplicate()
			row.loose = maxi(row.loose, mess.bodies.size())
			row.mess = mess
		if flew and i > 90 and f.state == "stand":
			row.stood = i
			break
	# (He is up before the last small thing is down: what is still in the air gets its second.)
	for i in (90 if row.has("mess") else 0):
		if not is_instance_valid(row.mess) or _cue(row, "land cup") > 0.0:
			break
		await Kit.steps(self, 1)
		if is_instance_valid(row.mess):
			row.cues = row.mess.cues.duplicate()
	row.alive = f.alive
	row.flight_hits = knock.hits.filter(func(h): return h.get("f") == f and h.get("furniture", false))
	row.slams = knock.hits.filter(func(h): return h.get("f") == f and h.get("slam", false)).size()
	print("   throw at ", model, " from ", at.snappedf(0.01), " held ", row.held.snappedf(0.01), " hp ", snappedf(prop.hp, 0.1) if is_instance_valid(prop) else 0.0,
		" blows ", row.blows, " by ", row.paired, " in ", snappedf(row.speed_in, 0.01), " after ", snappedf(row.speed_after, 0.01), " way ", snappedf(row.way, 0.01), " stood ", row.stood, " slams ", knock.hits.filter(func(h): return h.get("f") == f and h.get("slam", false)).map(func(h): return [h.what.name if is_instance_valid(h.what) else "?", h.wall_at, snappedf(h.speed, 0.01)]), " at ", f.torso.global_position.snappedf(0.01), " cues ", row.cues)
	return row


static func _cue(row: Dictionary, named: String) -> float:
	for c: Array in row.cues:
		if c[0] == named:
			return c[1]
	return -1.0
