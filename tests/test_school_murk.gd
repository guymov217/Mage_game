extends "res://tests/duel_a_kit.gd"
## Real paid gestures in both orders. Initial lane placement and the
## overhead counter shots are fixtures. Movement uses the two-seat input.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Pen := preload("res://tests/test_school_picker.gd").GuidePen
const Paving := preload("res://tests/test_alchemy_floor.gd")
const Murk := preload("res://scripts/duel/school_murk.gd")
const LOW := ["triangle","crescent"]
const DARK := ["crescent","triangle"]
const LAND := Vector3(6.95,0,-1.5)


func _room(order: Array) -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot","foe":"dummy","party":true,"school_lab":true,"probe":true,
		"clear_lane":true,"round_s":120.0,"final_test_at_s":110.0,"school_symbols":order.duplicate()})
	t.check(await Kit.fight(self,m),"local lane open")
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	m.wizard(1).f.teleport(Vector3(6,0,-1.5),true)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self,48)
	return m


func _cast(m: DuelMatch, ids: Array, point: Vector3) -> SolidPieces.Piece:
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var picker := m.court.get_node("SchoolPicker") as Picker
	picker._choices = ids.duplicate()
	picker._apply()
	var cs := m.court.casting
	var pen := Pen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var st: Stroke
	for attempt in 24:
		var path := pen.draw({"symbols":ids,"ending":"bolt","size":0.23,"speed":1.2,"noise":0.0,
			"comma_s":0.55,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
		var r := cs.recognizer.recognize(path,cs.read_opts())
		if r.ending=="bolt" and r.quality==RecognitionResult.Quality.CLEAN and r.glyphs.size()==2 \
				and r.glyphs[0].symbol==ids[0] and r.glyphs[1].symbol==ids[1] \
				and r.glyphs[0].polarity==RecognitionResult.Polarity.NORMAL and r.glyphs[1].polarity==RecognitionResult.Polarity.NORMAL:
			st = path
			break
	if not t.check(st!=null,"picker stroke for "+str(ids)):
		return null
	await draw(m.court,st,m.court.caster.wand_hand())
	if not t.check(cs.charge!=null,"live two-glyph charge"):
		return null
	var ev := cs.last_event
	var spec := ev.spec
	var row := Grammar.matrix_entry(spec.subject,spec.payload)
	if not t.check(Murk.matches(ev) and Trial.Wire.paid(m,ev) and is_equal_approx(ev.mana_before-ev.mana_after,spec.mana_cost),
			"one paid pair "+str(ids)):
		return null
	t.eq(row.name,"Murk" if ids==LOW else "Black Ice","named order")
	var order := "%s   ›   %s" % [Loc.t(spec.subject.capitalize()), Loc.t(spec.payload.capitalize())]
	var guide := m.court.hud.caption_text()
	t.check(guide.begins_with(order) and guide.contains(Picker.bolt_hint(ids)), "real order and nonnumeric aiming advice")
	var copies := spec.copies
	spec.copies = 2
	t.check(not Murk.matches(ev), "multiple dots do not duplicate a control zone")
	spec.copies = copies
	t.check(row.tier=="control" and is_equal_approx(Grammar.extras(spec).cost_parts.tier,Tuning.f("combo.tier_cost_control")),
		"control surcharge already paid")
	m.networked = true
	t.check(not Trial.Wire.paid(m,ev),"no guest mode")
	m.networked = false
	var before := lab.serial
	lab.launch(ev)
	t.eq(lab.serial,before,"a preview cannot place a floor")
	if not t.check(cs.fire({"point":point}),"fire at the selected point"):
		return null
	var p := lab.last_body
	if not t.check(p!=null and p.cast==ev.get_meta(&"murk_cast",-1) and p.caster==m.wizard(0).f,"one physical body"):
		return null
	lab.launch(ev)
	t.check(lab.serial==before+1 and p==lab.last_body,"same payment cannot be replayed")
	for i in 100:
		if p.contacts>0 or p.ward_hit:
			break
		await Kit.steps(self,1)
	await Kit.steps(self,3)
	return p


func _strike(m: DuelMatch, at: Vector3, school: String) -> void:
	SpellPhysics.bolt({"cast":7401 if school=="light" else 7402,"school":school,"from":at+Vector3.UP*1.4,
		"to":at,"size":0,"J":5.0,"speed":16.0,"caster":m.wizard(1).f})
	await Kit.steps(self,20)


func test_light_lifts_murk_fire_restores_footing() -> void:
	var m := await _room(LOW)
	var f := m.wizard(1).f
	var base := float(f.mods.accel)
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var hits := []
	m.court.hits.landed.connect(func(_ev,who,_part,_result): hits.append(who.slot))
	# Aim past the front edge of the contact sweep so the nearest
	# complete tile is under both feet, leaving room for the counters.
	var p := await _cast(m,LOW,LAND + Vector3.FORWARD * 0.65)
	var kiln := lab.kiln
	if p!=null and t.check(kiln!=null and kiln.fields.size()==1,"one fog patch"):
		var field := kiln.fields[0]
		t.check(field.cast==p.cast and field.kind==Murk.FOG and not field.revealed and field.warm>m.clock,"warning before grip loss")
		t.check(lab.mirrors.is_empty() and m.court.matter.clouds.is_empty() and kiln.slide._patches.is_empty(),
			"no blind, steam cloud or second slick")
		await _strike(m,field.point,"light")
		t.check(field.revealed and kiln.fields.size()==1 and field.spent.is_empty(),"Light reveals the underlying ice")
		await Kit.steps(self,44)
		t.check(kiln.riders.has(f.get_instance_id()) and float(f.mods.accel)<base,"the actual feet still lose grip")
		await _strike(m,field.point,"fire")
		t.check(kiln.fields.is_empty() and kiln.riders.is_empty() and is_equal_approx(float(f.mods.accel),base),
			"Fire clears the ice and only this modifier")
		t.check(hits.is_empty(),"the floor effect adds no body hit")
	await Kit.close(self,m)


func test_black_ice_trips_fast_feet_but_a_careful_step_is_safe() -> void:
	for pace: float in [0.44,1.0]:
		var m := await _room(DARK)
		var f := m.wizard(1).f
		var runner: CasterInput = m.inputs[1]
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var hits := []
		m.court.hits.landed.connect(func(_ev,who,part,_result):
			if who==f:
				hits.append(part))
		var p := await _cast(m,DARK,f.torso.global_position)
		var kiln := lab.kiln
		if p!=null and t.check(kiln!=null and kiln.fields.size()==1 and kiln.fields[0].kind==Murk.BLACK,"direct wisp plants Black Ice"):
			var field := kiln.fields[0]
			t.check(hits.size()==1 and m.court.matter.read(hits[0]).cold>0.0 and hits[0].frozen_until<=VoxelPart.clock(),
				"cold contact without freezing or shatter")
			await Kit.steps(self,58)
			t.check(field.spent.is_empty() and f.state=="stand" and lab.contact.pending.is_empty(),"standing still costs nothing")
			var from := f.torso.global_position
			runner.move_axis = Vector2(runner.cam.flat_right().z,runner.cam.flat_forward().z)*pace
			var fastest := 0.0
			for i in 105:
				await Kit.steps(self,1)
				fastest = maxf(fastest,Knockback.com_velocity(f).slide(Vector3.UP).length())
				if f.state=="down":
					break
			if pace<1.0:
				t.check(f.torso.global_position.distance_to(from)>0.25 and f.state=="stand" and field.spent.is_empty(),
					"real slow steps do not trip")
			else:
				t.check(fastest >= Murk.SLIP_MPS and field.spent.has(f.get_instance_id()) and f.state=="down" and kiln.last.result=="slip",
					"normal forward movement trips once")
				t.check(Knockback.guarded(f) and not RuneTrap.claim_control(f,0.1),"no juggling or second control")
				runner.move_axis = Vector2.ZERO
				await Kit.steps(self,276)
				t.check(f.state=="stand" and field.spent.size()==1,"rises once with no repeated fall")
			t.check(hits.size()==1 and lab.mirrors.is_empty(),"one paid blow, no additional hit or blind")
		await Kit.close(self,m)


func test_ward_and_floor_miss_leave_no_black_ice() -> void:
	for ward in [false,true]:
		var m := await _room(DARK)
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var runner: CasterInput = m.inputs[1]
		if ward:
			runner.press(1-runner.wand_hand())
			await Kit.steps(self,4)
		var p := await _cast(m,DARK,m.wizard(1).f.torso.global_position if ward else LAND)
		t.check(p!=null and p.ward_hit==ward and lab.kiln.fields.is_empty() and lab.ready_at.is_empty(),
				"the wisp needs an unguarded body")
		if ward:
			runner.unpress(1-runner.wand_hand())
		await Kit.close(self,m)


func test_stone_paving_masks_only_overlapping_fog_and_uses_same_zone_cap() -> void:
	var helper := Paving.new()
	helper.t = t
	add_child(helper)
	var m := await helper._room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var at := Paving.LAND
	var glass := await helper._cast(m,["S","triangle"],at)
	var p := await _cast(m,LOW,at)
	var stone := await helper._cast(m,["S","square"],at+Vector3.RIGHT*1.14)
	var kiln := lab.kiln
	if glass!=null and p!=null and stone!=null and t.check(kiln.fields.size()==2,"only two layers at a time"):
		t.check(kiln.fields[0].cast==p.cast and kiln.fields[1].cast==stone.cast,"oldest retires across material types")
		var left: Vector3 = kiln.fields[0].point-Vector3.RIGHT*0.81
		var overlap: Vector3 = kiln.fields[0].point.lerp(kiln.fields[1].point,0.5)
		t.check(kiln.surface(left).get("kind")==Murk.FOG and kiln.surface(overlap).get("kind")=="stone","stone over part of fog")
		await _strike(m,overlap,"fire")
		t.eq(kiln.fields.size(),2,"Fire cannot burn through the stone")
		await _strike(m,left,"fire")
		t.check(kiln.fields.size()==1 and kiln.fields[0].cast==stone.cast,"exposed edge melts only the frost")
	await Kit.close(self,m)
	helper.queue_free()


func test_floor_geometry_stays_low_and_light_reveals_the_ice() -> void:
	for dark in [false,true]:
		var art := Murk.Frost.new()
		add_child(art)
		art.begin(LAND,1.52,0.32,dark,Murk.TELL_S,true)
		art.show_tiles(PackedVector3Array([LAND,LAND+Vector3.LEFT*0.32]))
		art._process(0.55)
		var mat := art.material_override as StandardMaterial3D
		t.eq(mat.transparency,BaseMaterial3D.TRANSPARENCY_ALPHA if dark else BaseMaterial3D.TRANSPARENCY_DISABLED,
				"only the low fog writes opaque depth")
		var high := art.pen.get_aabb().end.y
		t.check(high < 0.62 and (high < 0.10 if dark else high > 0.25), "thin ice or low mist, clear head")
		t.check(art.pen.get_surface_count()==1 and not art.is_processing(),"one still batch")
		art.expose()
		t.check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and art.revealed,"Light opens the floor view")
		art.show_tiles(PackedVector3Array())
		t.eq(art.pen.get_surface_count(),0,"covered cells never show through")
		art.finish(false)
