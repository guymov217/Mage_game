extends "res://tests/duel_a_kit.gd"
## A real walk, paid gesture and field contact in chapter 7. The low
## parapet is a test fixture. Neither the player nor the boss is moved
## by the fixture. Keep the normal Master lane and attack clocks live.
const Kit := preload("res://tests/duel_c_kit.gd")
const Prism := preload("res://scripts/creatures/mirror_boss.gd")
const View := preload("res://scripts/creatures/trial_view.gd")


func frames(n: int) -> void:
	await Kit.steps(self,n)


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_double"),true,false,
			AcademySession.saved_look(),"expert" if hard else "")
	if not hard:
		d.set_meta("story_beat",29)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.human = false
	d.yard.caster.frame_clock = true
	await frames(6)
	d.active[0].memory.beat_at = INF   # (its chase is held: test_living_bosses)
	t.check(d.yard.name=="MirrorHall" and d.caster.symbols.has("three_arcs") and d.glyph("sound")=="three_arcs",
			"Sound is in the real chapter's alphabet")
	return d


func _close(d: CreatureDirector) -> void:
	d.cancel()
	d.yard.queue_free()
	await get_tree().process_frame
	await frames(3)
	Physique.forced = ""


func _approach(d: CreatureDirector) -> void:
	var ci := d.yard.caster
	for i in 390:
		if d.player().x>=-2.38 or d.finished:
			break
		ci.move_axis = Vector2(ci.cam.flat_right().x,ci.cam.flat_forward().x)
		await frames(1)
	ci.move_axis = Vector2.ZERO
	await frames(12)
	t.check(d.player().x>-2.55 and d.player().x<0.0,"walk from spawn toward the seam")


func _wall(d: CreatureDirector, height: float) -> void:
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.16,height,4.0)
	block.shape = shape
	wall.collision_layer = VoxelPart.LAYER_WORLD
	wall.add_child(block)
	d.add_child(wall)
	wall.global_position = Vector3.UP*height*0.5
	await frames(3)


func _nova(d: CreatureDirector) -> CastEvent:
	var st := stroke("three_arcs","nova",0.17,0.0,94023,{"charge_s":0.65,"speed":1.20})
	await draw(d.yard,st,d.yard.caster.wand_hand())
	await frames(3)
	if not t.check(d.caster.events.size()==1,"one release"):
		return null
	var ev: CastEvent = d.caster.events.back()
	var a := d.active[0]
	print("MIRROR_SOUND ",JSON.stringify({"hard":a.memory.hard,"subject":ev.spec.subject,"form":ev.spec.form,
			"size":ev.result.size_ratio,"quality":ev.result.quality,"hold":ev.result.charge_s,
			"paid":ev.mana_before-ev.mana_after,"radius":ev.spec.radius_m,"gap":d.player().distance_to(a.pos()),
			"clock":d.clock,"part":a.last_part,"limbs":a.memory.tuned.keys()}))
	if not t.check(Prism._held_note(a,ev) and ev.result.charge_s>0.40 and ev.spec.radius_m<7.0 \
			and ev.mana_before>ev.mana_after and not d.yard.caster.charged(),"one paid medium Sound Nova"):
		return null
	return ev


func test_paid_sound_opens_four_targets_without_cracking_a_plane() -> void:
	var d := await _open()
	await _approach(d)
	var a := d.active[0]
	var m := a.memory
	var ev := await _nova(d)
	if ev!=null:
		t.check(m.tuned.size()==4 and m.cracks.size()==4 and m.stage==0 and a.age<m.shiver_until,
				"brief normal shiver and no free puzzle step")
		t.check(m.resolved.has(a.last_spell_id) and d.projectiles.event_for(a.last_spell_id)==ev,
				"the live Nova made contact")
		t.check(m.fresh.size()==1 and m.fresh[0].ev==ev,"the mirror can copy the Nova")
		await frames(90)
		t.check(a.age>m.shiver_until and a.alive and not d.finished,"later pulses cannot hold the double down")
		for limb: String in Prism.LIMBS:
			t.check(m.cracks.get(limb)==1 and a.active_part(limb),"still attached "+limb)
		var art := []
		Prism.Art._fissures(a,art)
		t.check(art.size()==20 and Prism.Art.cells(a).size()<1300,"persistent splits fit SilverScript")
		# Isolate the follow-up contact from player aiming. A real blow
		# to one boot invokes the existing break and limp. No extra damage.
		var point := a.part_target("boot_l")
		d.impact(a,"earth","bolt",0.15,point,d.player().direction_to(point),"","boot_l",901)
		t.check(not a.active_part("boot_l") and a.active_part("boot_r") and not m.tuned.has("boot_l") \
				and m.stage==0,"only the second hit breaks the chosen boot")
	await _close(d)


func test_master_parapet_shields_boots_but_leaves_arms_exposed() -> void:
	var d := await _open(true)
	await _approach(d)
	await _wall(d,0.75)
	var a := d.active[0]
	t.check(d.challenge!=null and d.projectiles._ray(d.player(),a.pos()).is_empty() \
			and not d.projectiles._ray(d.player(),a.part_target("boot_l")).is_empty(),"only low glass is behind stone")
	if (await _nova(d))!=null:
		var m := a.memory
		t.check(m.tuned.size()==2 and m.tuned.has("arm_l") and m.tuned.has("arm_r"),"only exposed arms resonate")
		t.check(not m.cracks.has("boot_l") and not m.cracks.has("boot_r") and m.stage==0,"no crack through stone")
		var art := []
		d.yard.hud.set_motion_preference("off")
		Prism.Art._fissures(a,art)
		t.eq(art.size(),10,"two steady forks without traveling echoes")
	await _close(d)


func test_a_paid_nova_at_spawn_reaches_nothing() -> void:
	var d := await _open()
	var a := d.active[0]
	var ev := await _nova(d)
	if ev!=null:
		t.check(d.player().distance_to(a.pos())>ev.spec.radius_m+1.0 and a.memory.tuned.is_empty(),
				"no global effect at release")
		var before: Dictionary = a.memory.cracks.duplicate()
		Prism._resonate(a,ev.spec.radius_m)
		t.eq(a.memory.cracks,before,"limb probes also stop at radius")
		ev.result.echo = true
		t.check(not Prism._held_note(a,ev),"no echo")
		ev.result.echo = false
		ev.result.charge_s = 0.0
		t.check(not Prism._held_note(a,ev),"no charge")
	await _close(d)


func test_sound_tip_defers_to_challenge_preview_and_known_earth() -> void:
	var d := await _open(true)
	var a := d.active[0]
	var ui := View.new()
	ui.d = d
	var lesson := ui._double_guide(a)
	t.eq(ui._resonance_hint(a),"","no replacement lesson")
	var ci := d.yard.caster
	ci.press(ci.wand_hand())
	d.caster.preview = {"school":"sound"}
	d.caster.part_schools = ["sound",""]
	t.eq(ui._resonance_hint(a),Loc.t("Pause after Sound. Circle it to crack limbs."),"hold still at the comma")
	ci.cancel()
	a.memory.chime_at = a.age
	a.memory.tuned.boot_l = {"cell":Vector3i(-1,-1,-1),"at":a.age}
	t.eq(ui._resonance_hint(a),Loc.t("Aim an Earth Bolt at a glowing arm or boot."),"follow up after contact")
	t.eq(ui._double_guide(a),lesson,"three Bolt objective unchanged")
	a.memory.recent.append({"school":"earth","ev":CastEvent.new()})
	t.eq(ui._resonance_hint(a),"","no return bait")
	a.memory.recent.clear()
	a.memory.window_until = a.age+0.5
	a.memory.copied = "water"
	t.eq(ui._resonance_hint(a),"","never obscure the answer")
	a.memory.window_until = 0.0
	d.challenge.phase = "tell"
	d.challenge.pattern = "cross"
	t.eq(ui._resonance_hint(a),"","Master warning has priority")
	ui.free()
	await _close(d)
