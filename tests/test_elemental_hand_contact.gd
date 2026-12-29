extends "res://tests/ember_bones_kit.gd"
## Paid Raise in a normal two-wizard lab fixture. Obstacles and evasion are
## introduced after commitment, never by changing the attack or its receipts.

func _cast_walker(m: DuelMatch, id: String) -> Node:
	if id in ["pyre","emberhold"]:
		var actor := await bone_raised(m,id)
		if id=="pyre" and is_instance_valid(actor):
			# Use the existing counter dispatcher. The cold fuse now fights by hand.
			pairs_of(m).touch("water","bolt",actor.walker.global_position + UP*0.33)
			t.check(not actor.walker.lit and actor.told.has("doused"),"cold Pyre, no fuse")
		return actor
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT*2.72
	var stock: SolidPieces.Piece
	if id=="keelbone":
		stock = bone_at(m.court,at)
	var c := await cast_pair(m,BOOK[id],"raise",at)
	if not bone_paid(c,id,"raise"):
		return null
	if not t.check(await until(HZ,func(): return is_instance_valid(c) and is_instance_valid(c.body)),"water summon present"):
		return null
	if id=="keelbone":
		t.check(stock.state==SolidPieces.GONE and c.told.has("gathered"),"spent actual bone")
	return c


func _shield(m: DuelMatch, base: Vector3, axis: Vector3, gap: float) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(2.7,2.6,0.058)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = base + axis*(gap*0.55) + UP*1.3
	wall.look_at(wall.global_position + axis,UP)


func _run_pass(id: String, mode: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,7.2 if id=="keelbone" else 6.1,5.0)
	var foe := m.wizard(1).f
	var order := String(GlyphBank.school_of(BOOK[id][0]))+"+"+String(GlyphBank.school_of(BOOK[id][1]))
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, part: VoxelPart, result: Dictionary) -> void:
		if f==foe and h.caster_id==m.wizard(0).f.slot and h.get_meta(&"pair","")==order:
			hits.append({"p":part,"j":h.momentum(),"ok":not result.is_empty() and not result.get("blocked",false)}))
	var c := await _cast_walker(m,id)
	if not is_instance_valid(c):
		await Kit.close(self,m)
		return
	var fire := id in ["emberhold","pyre"]
	var marks: Dictionary = c.told
	var warning := "winding" if fire else "reaching"
	var wet := id=="undertide"
	var tag := id+" "+mode
	if not t.check(await until(3*HZ,func():return marks.has(warning)),tag+" winding up"):
		await Kit.close(self,m)
		return
	var base: Vector3 = c.walker.global_position if fire else c.body.global_position
	var arm: ShapeCast3D = c.walker.hand if fire else c.hand
	var offset := (foe.torso.global_position-base).slide(UP)
	var axis := offset.normalized()
	var tell: float = c.cfg.wind_s if fire else c.cfg.warn_s
	var mark := "hug" if id=="emberhold" else ("dry" if id=="pyre" else ("gasp" if wet else "dunk"))
	t.check(is_instance_valid(arm) and arm.shape is SphereShape3D and not arm.enabled,tag+" explicit physics sweep")
	await Kit.steps(self,maxi(1,roundi(HZ*tell*0.23)))
	t.check(hits.is_empty() and not marks.has("hand_contact") and not marks.has(mark),tag+" warning before injury")
	if mode=="evade":
		# Same distance and sight line, out of the committed hand's arc.
		foe.teleport(base + axis.rotated(UP,1.04)*offset.length(),true)
	elif mode=="cover":
		_shield(m,base,axis,offset.length())
	await Kit.steps(self,ceili(HZ*tell)+4)
	if mode=="touch":
		t.check(marks.has("hand_contact") and marks.has(mark),tag+" actual hand then effect")
		if t.check(hits.size()==1,tag+" one distinct strike"):
			t.check(hits[0].ok and hits[0].p==marks.get("hand_contact") and hits[0].j>0.0,tag+" same limb reached the queue")
	else:
		t.check(hits.is_empty() and not marks.has("hand_contact") and not marks.has(mark),tag+" no injury or control")
		t.check(marks.has("evaded" if fire else "miss"),tag+" spent attempt")
	if id=="pyre":
		t.check(not marks.has("scattered"),tag+" no hot fragments")
	await Kit.close(self,m)


func test_emberhold_hands_meet_the_actual_limb() -> void:
	await _run_pass("emberhold","touch")


func test_emberhold_does_not_hug_through_cover() -> void:
	await _run_pass("emberhold","cover")


func test_doused_pyre_has_one_physical_hit() -> void:
	await _run_pass("pyre","touch")


func test_doused_pyre_can_be_sidestepped() -> void:
	await _run_pass("pyre","evade")


func test_undertide_reaches_before_it_wraps() -> void:
	await _run_pass("undertide","touch")


func test_undertide_cannot_turn_after_the_warning() -> void:
	await _run_pass("undertide","evade")


func test_keelbone_dunk_needs_a_live_hand() -> void:
	await _run_pass("keelbone","touch")


func test_keelbone_is_stopped_by_cover() -> void:
	await _run_pass("keelbone","cover")


func test_keelbone_nova_hands_cannot_follow_a_departed_ankle() -> void:
	var m := await lab_match(BOOK.keelbone)
	await lane(m,2.8,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.keelbone,"nova",f.torso.global_position)
	if bone_paid(c,"keelbone","nova"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ/2,func():return marks.has("hands")),"ground hands warn first"):
			var at: Vector3 = c.hook.at
			# Leave the hand, but remain inside the old radial test.
			f.teleport(at+Vector3.RIGHT*1.12,true)
			await Kit.steps(self,ceili(HZ*float(c.cfg.warn_s))+4)
			t.check(marks.has("escaped") and not marks.has("hook_contact") and not marks.has("dunk"),"no ankle contact after stepping clear")
	await Kit.close(self,m)
