extends "res://tests/duel_a_kit.gd"
## Real C + X drawing, aim, click, floor sweep and local controls.
## No injected impact, held target position or wizard velocity.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Well := preload("res://scripts/duel/school_trawl.gd")
const Art := preload("res://scripts/duel/school_trawl_art.gd")
const U := Vector3.UP


func _aim(c: Courtyard, target: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var delta := target - cam.global_position
		cam.yaw = atan2(delta.x,delta.z)
		cam.pitch = atan2(delta.y,Vector2(delta.x,delta.z).length())
		cam.place(0.0)


func _room() -> DuelMatch:
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,
		"school_symbols":["C","anchor"],"clear_lane":true,"arena":"courtyard","foe":"dummy","seed":7,
		"headless":true,"round_s":120.0,"final_test_at_s":110.0})
	var c := m.court
	c.caster.human = false
	c.caster.frame_clock = true
	c.magister.frame_clock = true
	var a := (c.spawns[0] as Marker3D).global_position
	var b := (c.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(a.lerp(b,0.5))
	t.check(await Kit.fight(self,m),"local lab opens")
	await Kit.steps(self,48)
	return m


func _shoot(m: DuelMatch, mode: String) -> CastEvent:
	var c := m.court
	var ids := ["anchor","C"] if mode == "reverse" else ["C","anchor"]
	var pencil := Guide.GuidePen.new(12)
	pencil.direction = Picker.flick(ids[-1])
	var drawn := pencil.draw({"symbols":ids,"ending":"bolt","noise":0.0,"size":0.23,"hz":120,
		"speed":1.2,"comma_s":0.55,"events":true,"screen":get_viewport().get_visible_rect().size})
	var foe := m.wizard(1).f
	_aim(c,foe.torso.global_position)
	await draw(c,drawn,c.caster.wand_hand())
	if not t.check(c.caster.charged(),"two glyphs, one loaded bolt " + mode):
		return null
	var event := c.casting.charge.ev as CastEvent
	await frames(15)
	var target := foe.torso.global_position
	if mode != "direct":
		target += (m.wizard(0).tip()-target).slide(U).normalized() * 1.18
		target.y = 0.0
	_aim(c,target)
	await tap(c,c.caster.wand_hand())
	if not t.check(event != null and event == c.casting.last_event and event.mana_before > event.mana_after \
			and event.fired_at > event.charged_at and not event.auto_fired and event.lock_point.distance_to(target) < 0.45,
			"paid shot with manual aim " + mode):
		return null
	t.eq([event.spec.subject,event.spec.payload,event.spec.form],
		[GlyphBank.school_of(ids[0]),GlyphBank.school_of(ids[1]),"bolt"],"read in the drawn order")
	if not t.check(Well.matches(event) == (mode != "reverse"),"forward only " + mode):
		return null
	return event


func _screen(c: Courtyard,at: Vector3,axis: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shell := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.6,2.15,0.13)
	shell.shape = slab
	body.add_child(shell)
	body.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(axis,U),at + U*1.07)
	return body


func _run(m: DuelMatch, mode: String) -> void:
	var c := m.court
	var lab: Lab = c.get_node("PartyMagic").lab
	var foe := m.wizard(1).f
	var defender: CasterInput = m.inputs[1]
	var hits := []
	var contacts := []
	c.hits.landed.connect(func(_ev,f,_part,_res): hits.append(f.slot))
	c.solid.contacted.connect(func(p: SolidPieces.Piece,h: Dictionary):
		if p.has_meta(&"school_trial") and h.first:
			contacts.append({"piece":p,"body":h.body,"point":h.at,"normal":h.normal}))
	var ev := await _shoot(m,mode)
	if ev == null:
		return
	var shot := lab.last_body
	for i in 100:
		if not contacts.is_empty():
			break
		await Kit.steps(self,1)
	if not t.check(contacts.size() == 1 and contacts[0].piece == shot and shot.cast == lab.serial,
			"real first sweep " + mode):
		return
	if mode in ["reverse","direct"]:
		await Kit.steps(self,80)
		t.check(lab.trawl == null or not lab.trawl.active,"body or reverse cannot place a well")
		t.eq(contacts[0].body,mode == "direct","contact surface")
		t.check(hits.size() <= 1 and not lab.ready_at.has(0),"never a second blow or self-control")
		return
	var well := lab.trawl
	print("   landing ", mode, " ", contacts[0].point, "  normal ", contacts[0].normal)
	if not t.check(well != null and well.active and well.last.cast == shot.cast \
			and well.at.distance_to(contacts[0].point) < 0.25,"well at real contact " + mode):
		return
	var saved := well.last
	var anchor := well.at
	var before := foe.torso.global_position
	var follow := (before-anchor).slide(U).normalized()
	var side := follow.cross(U)
	var grip := float(foe.mods.accel)
	var chip: SolidPieces.Piece
	var screen: StaticBody3D
	var initial := anchor - side*0.79 + U*0.085
	if mode == "haul":
		chip = c.solid.spawn({"cast":92,"school":"earth","cls":"stone","pos":initial,"form":"bolt","draw":false})
		chip.state = SolidPieces.REST
		chip.ground = true
		chip.vel = Vector3.ZERO
	if mode == "wall":
		screen = _screen(c,anchor+follow*0.61,follow)
		_aim(c,anchor+follow*2.6)
	else:
		_aim(c,anchor+side*2.65)
	if mode == "ward":
		defender.press(1-defender.wand_hand())
	await Kit.steps(self,35)
	t.check(well.at.distance_to(anchor)<0.01 and saved.claims==0 and saved.pieces==0 and saved.spent==0.0,
		"full visible warning before any pull")
	if mode == "ward":
		t.check(DuelWard.held(m.wizard(1)),"actual Ward raised after the swept landing")
	var peak := 0.0
	var carried := false
	for i in 105:
		await Kit.steps(self,1)
		peak = maxf(peak,(foe.torso.global_position - before).slide(U).length())
		if chip != null and chip in well.loadout and chip.pos.y > 0.19 and (chip.pos-initial).dot(side)>0.23:
			carried = true
		if mode == "rescue" and saved.claims == 1 and not defender.ward_held():
			defender.press(1-defender.wand_hand())
	print("   well ",mode," ",saved,"  travel ",peak)
	if mode in ["haul","rescue"]:
		t.check(saved.claims == 1 and saved.spent > 0.0 and saved.spent <= saved.budget+0.0001 \
			and not RuneTrap.claim_control(foe,0.1),"one shared control claim with a finite impulse budget")
		t.check((well.at-anchor).dot(side)>0.42 and saved.distance <= Well.SPEED*(well.age-Well.WARN_S)+0.03,
			"well follows the new crosshair at walking speed")
		if mode == "haul":
			t.check(peak>0.025 and (saved.delta as Vector3).dot(follow)<-0.18,"measurable inward displacement")
			t.check(carried and chip.hits==1 and saved.pieces <= int(lab.cfg.max_props),"real spent stone carried, never rearmed")
		else:
			t.check(saved.escape=="guarded" and saved.spent<saved.budget,"Ward releases the ongoing grip early")
	elif mode == "ward":
		t.check(saved.claims==0 and saved.spent==0.0 and not lab.ready_at.has(1),"Ward prevents a grip")
	else:
		t.check(is_instance_valid(screen) and not well.active and saved.result=="covered" and saved.distance<0.6 \
			and saved.claims==0,"a new wall ends travel and shields the boots")
	t.check(is_equal_approx(grip,float(foe.mods.accel)),"footing restored")
	await Kit.steps(self,160)
	if mode in ["ward","rescue"]:
		defender.unpress(1-defender.wand_hand())
	t.check(hits.is_empty() and contacts.size()==1 and lab.contact.last.is_empty() and not lab.ready_at.has(0),
		"no delayed hit, second impulse path or self pull")
	t.check(not well.active and well.loadout.is_empty() and not well.is_physics_processing() \
		and saved.claims <= 1 and is_equal_approx(grip,float(foe.mods.accel)),"clean expiry without another claim")
	if chip != null:
		t.check(chip.state != SolidPieces.FLY and chip.hits == 1 and chip.pos.y < 0.19,"spent stone drops back to the floor")


func test_draw_and_steer_a_real_trawl() -> void:
	for mode: String in ["haul","reverse","direct"]:
		var m := await _room()
		await _run(m,mode)
		await Kit.close(self,m)


func test_cover_ward_and_mid_pull_release() -> void:
	for mode: String in ["wall","ward","rescue"]:
		var m := await _room()
		await _run(m,mode)
		await Kit.close(self,m)


func test_warning_hand_and_order_advice() -> void:
	var old := Loc.code()
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var text := Picker.bolt_hint(["C","anchor"])
		var reverse := Picker.bolt_hint(["anchor","C"])
		t.check(not text.is_empty() and not reverse.is_empty() and reverse != text,"directional hint " + str(lang[0]))
		var width := HubFonts.face(true).get_string_size(Loc.t("Bolt") + "   ·   " + text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		t.check(width <= 888,"fits aim guide " + str(lang[0]))
	Loc.apply(old)
	for reduced: bool in [true,false]:
		var art := Art.new()
		add_child(art)
		art.build(Vector3.FORWARD,Well.RADIUS,reduced)
		art.paint(Vector3.ZERO,0.1,0.25,false,0,0.0)
		var span := art.pen.get_aabb()
		t.check(span.size.y > 0.85 and span.size.x > 3.0 and span.size.x <= Well.RADIUS*2.01,"raised hand and floor extent")
		art.paint(Vector3.ZERO,0.65,1.0,true,3,0.0)
		t.check(art.pen.get_surface_count()==1 and art.pen.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() < 2600 \
			and art.pen.get_aabb().size.y < span.size.y,"fingers close visibly within one bounded mesh")
		art.free()
