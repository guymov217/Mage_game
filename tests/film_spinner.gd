extends "res://tests/film_furniture.gd"
## Spinner (Animation + Air) from a bystander's place, in a hall as it stands. Not a suite.
##   -- --probe film_spinner film      the takes (ORDAN_FILM_ONLY=slap,back)
##   -- --probe film_spinner sketch    moments of one cast, for the drawing
## The cast is drawn by the practised hand of the suites' kit and fired by it; the foe's answer is a solid Bolt.
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const Coin := preload("res://scripts/duel/pairs/coin_spin.gd")


class Pen extends "res://tests/pair_kit.gd":
	func check(ok: bool, what: String) -> bool:
		print("FILM ", "ok " if ok else "BAD ", what)
		return ok
	func frames(n: int) -> void:
		for i in n:
			await get_tree().physics_frame
	func draw(c: Courtyard, st: Stroke, h := R) -> void:
		var ci := c.caster
		ci.press(h)
		var end_t := maxf(st.released_at, st.times[st.size() - 1])
		var i := 1
		var fr := 0
		while fr / 120.0 < end_t or i < st.size():
			fr += 1
			while i < st.size() and st.times[i] <= fr / 120.0:
				ci.look(st.points[i] - st.points[i - 1])
				i += 1
			await get_tree().physics_frame
		ci.unpress(h)
		await get_tree().physics_frame


## name, arena, him who casts, the foe, the lens, what it looks at, field of view, right or left, seconds from the release, the foe
## steps round the thing ([x, z] one after another) and strikes the coin back
const TAKES := [
	["slap", "greenhouse", [-5.3, 4.1], [-0.6, 4.3], [-3.0, 1.45, 7.5], [-2.6, 0.9, 4.1], 60.0, 1, 4.7, []],
	["back", "greenhouse", [-5.3, 7.0], [-0.3, 4.3], [-1.6, 1.8, 10.0], [-2.8, 0.9, 5.0], 54.0, 1, 9.0, [[-0.1, 2.7]]],
]
var pen: Pen
var close := false                    # (the lens has turned to the table as it rings down)


func _film() -> void:
	pen = Pen.new()
	pen.t = pen
	add_child(pen)
	Tuning.entry("party.first_s").value = 80.0
	var rows: Array = JSON.parse_string(OS.get_environment("ORDAN_FILM_SPIN")) if OS.has_environment("ORDAN_FILM_SPIN") else TAKES
	for row: Array in rows:
		if only == "" or row[0] in only.split(","):
			await _take(row)
	get_tree().quit()


func _hall(arena: String) -> DuelMatch:
	get_viewport().disable_3d = true
	var m := await pen.lab_match(["T", "spiral"], {"arena": arena, "headless": false, "probe": true})
	get_tree().paused = false   # (the School Lab opens with its book in front and waits)
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if m.court.has_node("PartyRules") and not OS.has_environment("ORDAN_FILM_SAY"):
		m.court.get_node("PartyRules").set_physics_process(false)
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 60.0
		add_child(lens)
	lens.current = true
	return m


func _say(m: DuelMatch, what: String) -> void:
	if OS.has_environment("ORDAN_FILM_SAY"):
		for i in 2:
			var f := m.wizard(i).f
			print("SAY ", what, " ", i, " ", f.torso.global_position.snappedf(0.001), " v ", f.torso.linear_velocity.snappedf(0.01), " asleep ", f.torso.sleeping, " lock ", f.torso.axis_lock_linear_x, " ", f.torso.lock_rotation, " mode ", PhysicsServer3D.body_get_mode(f.torso.get_rid()), " space ", PhysicsServer3D.space_is_active(f.get_world_3d().space), " ts ", Engine.time_scale, " paused ", get_tree().paused)


## Where the lens looks: at the table on its way, then at whoever it has struck and at the table together. A table sent back is never
## let out of the picture, and the lens draws back from it in time.
func _pan(m: DuelMatch, coin: Variant, notes: Dictionary, back: bool, two: bool) -> void:
	if not is_instance_valid(coin) or coin.h == null or not is_instance_valid(coin.h.b):
		return
	var thing: Vector3 = coin.h.middle()
	var him := m.wizard(1).f
	var goal := Vector3(-2.6, 0.9, 4.1)
	if close:
		cam_to = Vector3(thing.x, 0.45, thing.z)
		return
	if notes.has("swept"):
		var man: Vector3 = m.wizard(0 if back else 1).f.torso.global_position
		goal = thing.lerp(man, 0.55 if back else 0.62)
		goal.y = 0.35 if back else 0.75
		if (not two or back) and (m.wizard(0 if back else 1).f.state == "rising" or notes.has("clapped")):
			# (He gets up behind the lens: it has turned to the table, which rings down on its edge.)
			close = true
			var off := (man - thing).slide(Vector3.UP)
			_shot(thing + off.normalized().rotated(Vector3.UP, 0.5) * minf(1.9, off.length() - 0.5) + Vector3.UP * 0.75, Vector3(thing.x, 0.45, thing.z), 52.0)
			return
	elif two and back:
		goal = thing.lerp(m.wizard(0).f.torso.global_position, 0.5)
		goal.y = 0.8
	elif two:
		goal = goal.lerp(thing, 0.7).lerp(him.torso.global_position, 0.3)
		goal.y = 0.9
	elif notes.has("glanced") or coin.state == Coin.COIN:
		goal = thing.lerp(him.torso.global_position, 0.45)
		goal.y = 0.9
	cam_to = cam_to.lerp(goal, 0.075 if back or notes.has("swept") else (0.05 if two else 0.035))


## The foe draws Earth with his own hand and holds it on the wand: what he strikes the table with is seen to leave him.
func _his_stone(m: DuelMatch) -> void:
	var ci: CasterInput = m.inputs[1]
	var h := ci.wand_hand()
	for first in 3:
		m.casters[1].pool.mana = Tuning.f("mana.max")
		var st: Stroke = pen.pair_stroke(m, ["square"], "bolt", 0.2, first * 12, 1)
		ci.press(h)
		var i := 1
		var fr := 0
		while fr / 120.0 < maxf(st.released_at, st.times[st.size() - 1]) or i < st.size():
			fr += 1
			while i < st.size() and st.times[i] <= fr / 120.0:
				ci.look(st.points[i] - st.points[i - 1])
				i += 1
			await get_tree().physics_frame
		ci.unpress(h)
		await get_tree().physics_frame
		if ci.charged() and m.casters[1].charge.ev.spec.form == "bolt":
			return
		print("FILM BAD his stone is misread")
		m.casters[1].drop_charge("dropped")
		await Kit.steps(self, 10)


func _take(row: Array) -> void:
	var m := await _hall(row[1])
	_say(m, "built")
	var me := Vector3(row[2][0], 0, row[2][1])
	var him := Vector3(row[3][0], 0, row[3][1])
	m.wizard(0).f.teleport(me, true)
	m.wizard(1).f.teleport(him, true)
	await Kit.steps(self, 10)
	_say(m, "placed")
	await Kit.steps(self, 50)
	_say(m, "stood")
	var at := Vector3(row[4][0], row[4][1], row[4][2])
	var to := Vector3(row[5][0], row[5][1], row[5][2])
	_shot(at, to, row[6])
	var moments := {}
	close = false
	var c: Node = null
	pen.aim_at(m, m.wizard(1).f.torso.global_position)
	await pen.draw_until(m.court, m.casters[0], ["T", "spiral"], "bolt", func(first: int) -> Stroke: return pen.pair_stroke(m, ["T", "spiral"], "bolt", 0.23, first))
	_say(m, "drawn")
	_roll(true)
	_say(m, "rolled")
	for i in 50:
		pen.aim_at(m, m.wizard(1).f.torso.global_position)
		await Kit.steps(self, 1)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await pen.tap(m.court, m.court.caster.wand_hand())
	await Kit.steps(self, 1)
	c = pen.pairs_of(m).last
	if c == null or c.coins.is_empty():
		print("FILM BAD no cast")
		_roll(false)
		await Kit.close(self, m)
		return
	var coin: Coin = c.coins[0]
	coin.w = -float(row[7]) * absf(coin.w)
	c.side = float(row[7])
	var notes: Dictionary = c.told
	var struck_back := false
	var step := 0
	var drew := -1
	var rest := 0
	var seen := {}
	for i in int(float(row[8]) * 120.0):
		await Kit.steps(self, 1)
		if i % 12 == 0 and OS.has_environment("ORDAN_FILM_SAY"):
			var f := m.wizard(1).f
			print("SAY ", snappedf(i / 120.0, 0.1), " ", f.state, " ", f.torso.global_position.snappedf(0.01), " frozen ", f.torso.freeze, " layer ", f.torso.collision_mask, " mode ", f.torso.can_process(), " v ", f.torso.linear_velocity.snappedf(0.1), " off ", f.parts.filter(func(p: VoxelPart) -> bool: return not is_instance_valid(p) or p.severed or p.missing).map(func(p: VoxelPart) -> String: return String(p.part_name)), " lost ", f.parts.map(func(p: VoxelPart) -> int: return p.fx.size() - p.alive_count), " coin ", coin.state if is_instance_valid(coin) else -1, " ", coin.at.snappedf(0.01) if is_instance_valid(coin) else Vector3.ZERO)
		for what: String in notes:
			if not moments.has(what):
				moments[what] = snappedf(i / 120.0, 0.01)
		_pan(m, coin, notes, struck_back, not (row[9] as Array).is_empty())
		if OS.has_environment("ORDAN_FILM_NEAR") and i % 2 == 0:
			for v: Node in m.find_children("*", "GeometryInstance3D", true, false):
				if not seen.has(v.get_instance_id()):
					seen[v.get_instance_id()] = true
					if i > 2 and struck_back and (v as Node3D).global_position.distance_to(m.wizard(0).f.torso.global_position) < 2.5:
						print("NEAR ", snappedf(i / 120.0, 0.01), " ", v.get_class(), " ", v.name, " < ", v.get_parent().name, " ", v.get_parent().get_script().resource_path if v.get_parent().get_script() != null else "")
		# (Until the table lies, and a breath more.)
		var lain := not is_instance_valid(coin) or coin.state in [Coin.DOWN, Coin.GONE]
		if lain and ((row[9] as Array).is_empty() or struck_back):
			rest += 1
			if rest > 170:
				break
		if not (row[9] as Array).is_empty():
			var foe := m.wizard(1)
			var his: CasterInput = m.inputs[1]
			if drew < 0 or his.charged():
				pen.aim_at(m, coin.h.middle() if his.charged() and is_instance_valid(coin) else m.wizard(0).f.torso.global_position, 1)
			his.move_axis = Vector2.ZERO
			var dodged := step >= (row[9] as Array).size()
			var coins := is_instance_valid(coin) and coin.state == Coin.COIN
			if dodged and drew < 0 and coins:
				drew = i
				moments["he draws"] = snappedf(i / 120.0, 0.01)
				_his_stone(m)
			if his.charged() and not moments.has("he holds it"):
				moments["he holds it"] = snappedf(i / 120.0, 0.01)
			if (not dodged or (coins and not struck_back)) and i > 24:
				# (Round the thing, then to where it lies between him and who sent it.)
				var me_at := m.wizard(0).f.torso.global_position
				var goal: Vector3 = Vector3(row[9][step][0], 0, row[9][step][1]) if not dodged else coin.at + (coin.at - me_at).slide(Vector3.UP).normalized() * 2.5 - (foe.tip() - foe.f.torso.global_position).slide(Vector3.UP)
				var d := goal - foe.f.torso.global_position
				d.y = 0.0
				if d.length() < 0.25:
					step += 1
				var ahead := Vector3(sin(his.cam.yaw), 0, cos(his.cam.yaw))
				his.move_axis = Vector2(d.normalized().dot(ahead.cross(Vector3.UP)), d.normalized().dot(ahead))
			if notes.has("sent"):
				struck_back = true
			var line := (coin.at - foe.tip()).slide(Vector3.UP).normalized().dot((m.wizard(0).f.torso.global_position - coin.at).slide(Vector3.UP).normalized()) if coins else 0.0
			if not struck_back and coins and his.charged() and line > 0.95 and i / 120.0 > float(moments["he holds it"]) + 0.35:
				struck_back = true
				moments["he strikes"] = snappedf(i / 120.0, 0.01)
				pen.aim_at(m, coin.h.middle(), 1)
				print("FILM strike J>=", Tuning.value("lab.lane_spinner").send_J, " coin t ", coin.t, " at ", coin.at, " foe ", foe.tip())
				his.press(his.wand_hand())
				his.unpress(his.wand_hand())
	_roll(false)
	print("FILM take ", row[0], " ", moments, " ", Whole.of(m.court).log, " foe ", m.wizard(1).f.torso.global_position.snappedf(0.1), " me ", m.wizard(0).f.torso.global_position.snappedf(0.1), " ", m.wizard(0).f.state)
	await Kit.close(self, m)

