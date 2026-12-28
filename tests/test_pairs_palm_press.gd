extends "res://tests/size_wind_kit.gd"
const ID := "palm_press"
const ORDER := "telekinesis+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gauge_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_only_the_thrown_piece_changes_on_impact() -> void:
	for back in [false,true]:
		var wound: HitEvent
		var m := await lab_match(BOOK[ID])
		await lane(m,7.31,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var chip := loose_chip(m, Vector3(-1.57,0.42,5.19))
		var mass := chip.mass
		var aim := f.torso.global_position
		var c := await small_cast(m, ID, aim) if back else await cast_pair(m, BOOK[ID], "bolt", aim)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			t.eq(notes.get("gripped",0),chip.get_instance_id(),"picked up the visible real piece")
			t.check(not chip.is_in_group(&"ammo") and chip.has_meta(&"hour_debris") and is_equal_approx(chip.mass,mass), "one owner and no scaling in flight")
			if t.check(await until(HZ, func(): return hits.size() == 1), "one blunt wound"):
				t.eq(hits[0].h.kind, "blunt", "no extra blade")
				t.eq(notes.has("slab"), back, "direction at contact")
				t.check(not f.has_meta(&"measure_owner"), "no change of victim's scale")
				t.check(chip.mass > mass if back else chip.mass < mass, "the actual payload changes")
				t.check(chip.has_meta(&"ord_pressed_once") and chip.is_in_group(&"ammo") and not chip.has_meta(&"hour_debris"), "released exactly once")
				wound = hits[0].h
				t.check(float(wound.get_meta(&"depth_k")) < 0.25 if back else float(wound.get_meta(&"depth_k")) > 0.48, "wide shallow versus narrow deep")
		await Kit.close(self,m)
		if wound != null:
			await _press_tissue(wound, back)


# Material replay on a fresh animal. The projectile above was really drawn.
# The Story sweep separately checks the director rebuilding this material.
func _press_tissue(wound: HitEvent, back: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var hit := SpellHits.hit_dict(wound, a.torso, -1.0, a.torso.global_position)
	var k := float(hit.get("palm_axis_k", 1.0))
	t.check(k > 1.0 if back else k < 1.0, "slab favours the surface, pellet favours the axis")
	var axis: Vector3 = hit.dir.normalized()
	var center := a._nearest(hit.point)
	var near_ := a.torso.to_global(a.visual.posed_point(center))
	var rows := a._about(center, near_, 1.5)
	var before: int = a.visual.cell_count()
	a.apply_hit(a.torso, hit)
	var broken := {}
	for cell: Vector3i in a.last_cells:
		broken[cell] = true
	var outer := 0.0
	var inner := INF
	var furthest := 0.0
	var nearest := INF
	var count := 0
	for row: Array in rows:
		var delta: Vector3 = row[1]
		var projected := delta.dot(axis)
		var r2 := delta.length_squared()
		var cost := delta.slide(axis).length_squared() + k * projected * projected
		if broken.has(row[0]):
			count += 1
			outer = maxf(outer, cost)
			furthest = maxf(furthest, r2)
		elif a._tired.has(row[0]):
			inner = minf(inner, cost)
			nearest = minf(nearest, r2)
	t.check(count > 0 and count == broken.size() and a.visual.cell_count() < before, "actual broken cells from this contact")
	t.check(inner < INF and outer <= inner + 0.000001 and furthest > nearest + 0.000001, "broken cells outrank the worn shell along the chosen axis, unlike a sphere")
	await shut(d)


func test_arcane_drops_the_original_piece_without_stamping() -> void:
	var m := await duel()
	await lane(m,8.0,5.0)
	var f := m.wizard(1).f
	var chip := loose_chip(m,Vector3(-1.1,0.51,5.14))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1 and chip.has_meta(&"hour_debris"), "a real grip in flight"):
		pairs_of(m).touch("arcane","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and chip.is_in_group(&"ammo") and not chip.has_meta(&"ord_pressed_once"), "interrupt the throw before size resolves")
	await Kit.close(self,m)


func test_one_pass_through_a_plank_but_not_a_deep_timber() -> void:
	for scene: String in ["thin", "double", "thick", "dodge"]:
		var width := 0.62 if scene == "thick" else 0.12
		var m := await lab_match(BOOK[ID])
		await lane(m,7.28,5.0)
		var f := m.wizard(1).f
		var box := BoxShape3D.new()
		box.size = Vector3(width,2.65,3.48)
		var at := Vector3(0,0,5.0)
		var b := Breakable.make(m.court,"","wood",at,0.0,box,Vector3.UP * box.size.y * 0.5,[],{},false,14.0)
		var extra: Breakable
		if scene == "double":
			extra = Breakable.make(m.court,"","wood",at + Vector3.RIGHT * 1.2,0.0,box,Vector3.UP * box.size.y * 0.5,[],{},false,14.0)
		var hits := gravity_hits(m,f,ORDER)
		await Kit.steps(self,4)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			var responses := []
			var press_id := c.get_instance_id()
			var slot := int(c.source.slot)
			var start := f.torso.global_position
			var first_id := int(marks.get("launched", -1))
			var launch: Dictionary = c.grips.get(first_id, {})
			if not t.check(not launch.is_empty() and not launch.pierced, "observe the original shot before the screen"):
				await Kit.close(self, m)
				continue
			var expected := float(c.budget) * float(c.cfg.impact) * float(launch.power) * 0.61
			var first_board := b.get_instance_id()
			var second_board := extra.get_instance_id() if extra != null else 0
			var contacts := []
			var shot_line: Vector3 = m.inputs[0].cam.look_dir()
			var reticle: Vector3 = c.ev.lock_point
			var lines := []
			var reticle_hits_board: bool = c.ev.sight_surface == first_board
			t.check(reticle_hits_board and c.ev.sight_dir.dot(shot_line) > 0.999, scene + " use the actual initial sight")
			var paid := int(c.cast_id)
			m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
				if p.cast != paid or p.caster != m.wizard(0).f or not info.get("first",false):
					return
				if not p.has_meta(&"unique_pair") or not is_instance_valid(p.get_meta(&"unique_pair")) or p.get_meta(&"unique_pair").get_instance_id() != press_id:
					return
				var wall := SolidPieces.breakable_of(info.get("collider"))
				var where := "other"
				if is_instance_valid(wall) and wall.get_instance_id() == first_board:
					where = "first"
				elif is_instance_valid(wall) and wall.get_instance_id() == second_board:
					where = "second"
				elif info.get("fighter") == f:
					where = "body"
				lines.append([info.at, info.dir])
				contacts.append([p.id, where]))
			c.body_affected.connect(func(who: Fighter): responses.append(who.get_instance_id()))
			# Turning after the shot cannot steer it. A rival who steps
			# clear can evade even when the caster follows with the camera.
			if scene == "dodge":
				f.teleport(start.slide(Vector3.UP) + Vector3.BACK * 1.24, true)
				aim_at(m, f.torso.global_position)
			else:
				aim_at(m, start + Vector3.FORWARD * 2.1)
			await Kit.steps(self,HZ)
			t.eq(marks.has("through"),scene != "thick",scene + " physical pass on the flight axis")
			var route := [[first_id, "first"]]
			if scene != "thick":
				t.check(marks.launched != first_id, "the continuation has its own physical body")
				route.append([marks.launched, "second" if scene == "double" else ("other" if scene == "dodge" else "body")])
				if t.check(lines.size() == 2, scene + " both legs of this paid shot"):
					var facing: Vector3 = lines[1][1]
					var through: Vector3 = marks.get("through", Vector3.ZERO)
					t.check(facing.dot(shot_line) > 0.999 and (through - reticle).cross(shot_line).length() < 0.001,
							scene + " continues along the sight fixed at release")
			t.eq(contacts, route, scene + " actual contact order of this cast")
			if scene == "thin":
				if t.check(hits.size() == 1,"one actual wound beyond a thin plank"):
					var h: HitEvent = hits[0].h
					t.check(h.get_meta(&"measured_cast",0) == press_id and h.caster_id == slot and h.kind == "blunt"
							and h.momentum() > 0.0 and absf(h.momentum() - expected) <= 0.001,"spent energy stays in the plank, no substitute hit")
				t.check(responses == [f.get_instance_id()] and marks.get("pellet",0) == f.get_instance_id()
						and f.torso.global_position.x > start.x + 0.03,"one accepted pressure blow drives the receiver away")
			else:
				t.check(hits.is_empty() and responses.is_empty() and not marks.has("pellet"),scene + " still shields the receiver")
				if scene == "thick":
					t.check(not b.broken,"the heavy timber remains intact")
		await Kit.close(self,m)


func test_removing_the_claimed_chip_cancels_the_throw_without_a_fallback() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.31, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var chip := loose_chip(m, Vector3(-1.57,0.42,5.19))
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1 and chip.has_meta(&"hour_debris"), "real debris is in the paid hand"):
		var notes: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown[0]
		t.eq(notes.get("gripped", 0), chip.get_instance_id(), "one specific stone")
		chip.queue_free()
		await Kit.steps(self, HZ)
		t.check(not is_instance_valid(chip) and not shot.in_flight(), "the spent object has no live proxy")
		t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("stamped"), "no ghost projectile or fresh payment")
	await Kit.close(self, m)


func test_refusal_returns_the_unscaled_payload_to_physics() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.31, 5.0)
	var f := m.wizard(1).f
	var chip := loose_chip(m, Vector3(-1.57,0.42,5.19))
	var mass := chip.mass
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1 and chip.has_meta(&"hour_debris"), "one physical stone"):
		var notes: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown[0]
		var blocked := {}
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
			if p == shot and hit.get("first", false) and hit.get("fighter") == f:
				blocked["held"] = chip.has_meta(&"hour_debris")
				f.untouchable = true)
		m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, _limb: VoxelPart, result: Dictionary) -> void:
			if target == f and h.get_meta(&"pair", "") == ORDER:
				blocked["refused"] = result.is_empty() or result.get("blocked", false))
		if t.check(await until(HZ, func(): return blocked.has("refused")), "the stone reached the opponent"):
			t.check(blocked.get("held", false) and blocked.refused, "it was held until the refused hit")
			await Kit.steps(self, 5)
			t.check(is_instance_valid(chip) and chip.is_in_group(&"ammo") and not chip.freeze and not chip.has_meta(&"hour_debris"), "same stone free")
			t.check(is_equal_approx(chip.mass, mass) and not chip.has_meta(&"ord_pressed_once") and not notes.has("stamped"), "no irreversible stamp")
		f.untouchable = false
	await Kit.close(self, m)
