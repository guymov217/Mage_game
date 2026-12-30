extends "res://tests/duel_a_kit.gd"
## Replay the exact depicted pen at real physics ticks, without synthesizing
## a successful spell or calling the ribbon collision handler.
const Coach := preload("res://scripts/creatures/trial_view.gd")
const Storm := preload("res://scripts/creatures/storm_boss.gd")


func test_first_swarm_announces_a_wave_before_merging() -> void:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	d.set_meta("course_step",2)
	d.set_meta("story_beat",1)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var view := Coach.new()
	view.d = d
	await frames(6)
	t.check(view._choose_lesson().get("nova",false),"teach the wave on approach")
	t.eq(view.result_action(true,2,34),"","Enter appears only when usable")
	var line := GlyphShapes.build(d.glyph("fire"))
	var box := Rect2(line[0],Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	for i in line.size():
		line[i]=(line[i]-box.get_center())*42.0/maxf(box.size.x,box.size.y)
	var ring := Coach.nova_ring(line[-1])
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var unit := get_viewport().get_visible_rect().size.y*0.22/42.0
	while pen.drawing and pen.stroke_time()<Coach.NOVA_RELEASE:
		await get_tree().physics_frame
		if pen.drawing:
			pen.pen_to(start + (Coach.nova_nib(line,ring,pen.stroke_time())-line[0])*unit)
	pen.release()
	await frames(12)
	t.check(d.last_cast!=null and d.last_cast.spec.subject=="fire" and d.last_cast.spec.form=="nova" and not pen.charged(),"the animated pen releases a Fire Nova")
	d.finished=true
	d.victory=true
	t.check(view.result_action(true,2,34).ends_with(view.word("Next")),"a win leads on")
	d.victory=false
	t.check(view.result_action(true,2,34).ends_with(view.word("Retry")),"failure offers a retry")
	view.free()
	d.yard.queue_free()
	await frames(2)


func test_blades_diagram_fires_a_real_ribbon_cut() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("rune_snake"), true, false, AcademySession.saved_look(), "seal")
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	d.set_meta("course_step",14)
	await frames(18)
	for i in 3:
		d.mystery.ask()          # the drawing demonstration belongs to the third hint
	var plan: Dictionary = d.mystery.lesson()
	t.eq(Coach.controls(plan,false,true,false,false),Loc.t("Curve up-left. Go halfway back to the dot. Flick up-right and release."),"matches the two arrows")
	var line := GlyphShapes.build(d.glyph("blades"))
	var turn := Coach.blade_corner(line)
	var tip := Coach.blade_nib(line,turn,Coach.BLADE_RELEASE)
	t.check(line[turn].x < line[-1].x and line[-1].x < tip.x and line[-1].y > tip.y, "arrows point to distinct corners")
	var cam := d.yard.magister
	var aim: Vector3 = d.mystery.answer().at
	var ribbons: int = d.mystery.left.size()
	for i in 6:
		var way := cam.global_position.direction_to(aim)
		cam.yaw = atan2(way.x, way.z)
		cam.pitch = asin(way.y)
		cam.place(0.0)
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var span := get_viewport().get_visible_rect().size.y * 0.22
	while pen.drawing and pen.stroke_time() < Coach.BLADE_RELEASE:
		await get_tree().physics_frame
		if pen.drawing:
			pen.pen_to(start + (Coach.blade_nib(line, turn, pen.stroke_time()) - line[0]) * span)
	pen.release()
	if t.check(pen.charged(),"the shown path prepares a Bolt"):
		var spec := d.caster.charge.ev.spec
		t.check(spec.form == "bolt" and spec.subject == "blades", "Blades Bolt rather than Razor Burst")
		t.check(d.caster.fire(d.caster.aim_at()),"the charge fires")
		await frames(110)
		t.eq(d.mystery.left.size(),ribbons-1,"the real projectile cut its ribbon")
	done(d.yard)
	await frames(2)


func test_open_eye_does_not_keep_the_old_drain_hint() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("devouring_cloud"), true, false, AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	var view := Coach.new()
	view.d = d
	await frames(3)
	var cloud := d.active[0]
	var waiting := view._guide()
	t.check(waiting.get("release",false) and not waiting.has("school"), "no ICE task when no charges remain")
	t.eq(Coach.controls(waiting,false,true,false,false),"","no request to fire while waiting")
	Storm.hit(cloud, "lightning", "bolt", cloud.pos(), "")
	t.eq(view._guide().get("school"),"ice","Ice drains a real charge")
	d.caster._on_released(stroke("triangle","bolt",0.24,0.0,7181),cloud.pos())
	t.check(d.yard.caster.charged(),"a real Ice Bolt is on the wand")
	Storm._open(cloud)
	t.check(cloud.memory.hungry and cloud.memory.charges == 0, "the eye opened")
	# In the story, an ordinary shot from the calm counts as a half
	# hit. Hail outside takes even the right shot. Exercise that guidance
	# first, then the original feeding rules used in the plain duel.
	var ground := preload("res://scripts/creatures/boss_ground.gd")
	var wall: Dictionary = ground.of(cloud).find("hail_wall")
	t.check(Storm.Acts.on(cloud) and not wall.is_empty(), "the story opens in a ring of hail")
	var outside := view._guide()
	t.check(outside.get("release", false) and not outside.has("school"), "no Ice shot through the hail")
	t.eq(outside.goal, Loc.t("Step into the calm under its eye."), "reach the calm before drawing")
	if not wall.is_empty():
		d.wizard.f.teleport(wall.at + Vector3.UP)
	t.check(view._guide().get("combo", false), "inside the ring the story eye takes steam")
	cloud.memory.plain = true
	var pending := view._guide()
	t.eq(pending.goal,Loc.t("Fire Ice now. It won't feed the cloud."),"dispose of the pending Ice Bolt before redrawing")
	d.caster.drop_charge("dropped")
	t.check(view._guide().get("combo",false),"switch to steam immediately")
	var wrong := SpellSpec.new()
	wrong.subject = "earth"
	t.eq(Coach.storm_plan(cloud, wrong).goal,Loc.t("Aim away from the cloud. This spell feeds it."),"wrong orb must miss")
	wrong.subject = "water"
	wrong.payload = "fire"
	t.check(Coach.storm_plan(cloud,wrong).get("combo",false),"the reverse order is safe too")
	view.free()
	done(d.yard)
	await frames(2)
