extends Node
## Test the live campaign avatar and the actual posed lantern. Nothing in
## the wand tests calls impact() or passes a synthetic point to fire().
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Mother := Boss.Mother
var t


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("moth_mother"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 4:
		await get_tree().physics_frame
	_low(d.active[0])
	return d


## As after a glare that burnt a screen: her flame is low, until the next douse. That water boils off a full one:
## test_living_bosses. (The parts of her fight, and when each hurt counts: test_boss_acts.)
func _low(a: Creature) -> void:
	a.memory.act = Mother.Acts.LAST if a.memory.stage >= 2 else Mother.Acts.FLAME
	a.memory.beat_at = INF
	a.memory.gutter_until = INF
	a.memory.rounds = int(Mother.Acts.cfg().last_times)   # (her last burning is over)
	a.memory.guard_until = minf(a.memory.guard_until,a.age)


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _hit(a: Creature, school: String, serial: int) -> void:
	_low(a)
	a.director.impact(a,school,"bolt",1.0,Mother.aim(a),Vector3.RIGHT,"","lantern",serial)


func test_cracks_flares_and_feeding() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("mother"),"chapter lantern"):
		await _close(d)
		return
	t.eq(m.moths.size(),8,"all eight moths are present")
	t.check(a.rig._links.is_empty() and is_equal_approx(a.total_mass(),85.0),"free rather than hinged")
	_hit(a,"water",1)
	t.check(m.pane==1 and m.stage==0,"water cracks hot glass")
	Mother._warn(a,"lantern_flare")
	t.check(Mother.opening(a) and a.telegraph>=0.89,"the shutter is open during the tell")
	t.check(Mother.Art.cells(a).size()>250,"the aperture, silk and flame are visible")
	_hit(a,"water",2)
	t.check(m.stage==1 and a.telegraph==0.0 and m.move=="","a douse defuses the flare")
	t.check(Mother._count(a,"fled")==2 and Mother._count(a,"bearer")==3,"one hunter and one bearer flee")
	a.age = m.guard_until+0.01
	_hit(a,"earth",3)
	t.check(m.pane==2 and Mother.opening(a),"broken glass stays open")
	_hit(a,"water",2)
	t.eq(m.stage,1,"copies have only one answer")
	_hit(a,"fire",4)
	t.eq(m.stage,0,"Fire feeds an open lamp")
	_hit(a,"ice",5)
	t.check(m.half and m.stage==0,"ice freezes half the wick")
	_hit(a,"earth",6)
	t.eq(m.stage,1,"a stone finishes the same step")
	await _close(d)


func test_master_hunters_and_dive() -> void:
	var d := await _open(true)
	if d.challenge:
		d.challenge.stop()
	var a := d.active[0]
	var m := a.memory
	t.check(m.hard and is_instance_valid(m.get("fifth")),"Master adds an independent glyph moth")
	t.check(Mother._tell(a,"lantern_flare")<0.9,"faster shutter")
	Mother._warn(a,"lantern_flare")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(d.projectiles._shots.back().school=="fire" and m.open_until>a.age,"live flare and closing grace")
	m.pane = 2
	_hit(a,"water",6)
	a.age = m.guard_until+0.1
	_hit(a,"water",7)
	a.age = m.guard_until+0.1
	t.eq(m.stage,2,"ember")
	for bug: Dictionary in m.moths.values():
		if bug.role=="hunter":
			m.diver = bug.id
			break
	Mother._warn(a,"moth_dive")
	var target: Vector3 = m.target
	d.wizard.f.teleport(target+Vector3.BACK*1.85)
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(m.diver!="" and m.dive_until>a.age and m.target==target,"the dive commits before the sidestep")
	var cells := Mother.Art.cells(a)
	t.check(cells.size()>180 and cells.size()<1300,"the swarm stays inside its draw budget")
	_hit(a,"water",8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.finished and d.victory and d.active.is_empty(),"victory dismisses the helper")
	await _close(d)


func test_physical_hunter_and_shadow() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	for i in 76:
		await get_tree().physics_frame
		pen.pen_to(pen.stroke.crosshair+Vector2(i,0))
	for i in 67:
		await get_tree().physics_frame
	if t.check(pen.drawing and m.biter=="","a comma releases the hunter"):
		var saw_dart := false
		for i in 290:
			await get_tree().physics_frame
			if not pen.drawing:
				break
			pen.pen_to(pen.stroke.crosshair+Vector2(76,i))
			saw_dart = saw_dart or m.biter!=""
		t.check(saw_dart and not pen.drawing and pen.cancel_reason=="creature","a live moth reaches a long stroke")
	if pen.drawing:
		pen.cancel()
	Boss.cast(a,"shadow","imbue",1.0,d.hand(),"")
	m.next_dart = 0.0
	pen.begin(pen.wand_hand())
	for i in 192:
		await get_tree().physics_frame
		if not pen.drawing:
			break
		pen.pen_to(pen.stroke.crosshair+Vector2(i,9))
	t.check(pen.drawing and m.biter=="" and m.shadow_until>a.age,"Shadow Imbue conceals a long stroke")
	pen.cancel()
	await _close(d)


func _aim(d: CreatureDirector, p: Vector3) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(p)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _draw(d: CreatureDirector, a: Creature, glyph: String, form := "bolt") -> bool:
	_low(a)
	var pen := d.yard.caster
	var s := StrokeSynth.new(hash(glyph+form) & 0xffff).draw({"symbol":glyph,"ending":form,
		"noise":0.25,"size":0.25,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	var index := 1
	pen.begin(pen.wand_hand())
	while pen.drawing and pen.stroke_time() < s.released_at:
		await get_tree().physics_frame
		while pen.drawing and index < s.size() and pen.stroke_time() >= s.times[index]:
			pen.pen_to(s.crosshair+s.points[index]-s.points[0])
			index += 1
	pen.release()
	var m := a.memory
	var before := int(m.pane) if glyph=="square" else int(m.stage)
	_aim(d,Mother.aim(a))
	if not t.check(d.caster.fire(),"fire "+glyph):
		return false
	t.eq(d.caster.events.back().spec.form,form,"recognized form")
	for i in 150:
		await get_tree().physics_frame
		if d.finished or int(m.pane if glyph=="square" else m.stage)>before:
			break
	return t.check(int(m.pane if glyph=="square" else m.stage)>before,glyph+" contacts the pane, part "+a.last_part+" at "+str(a.age))


func test_real_earth_and_water_bolts() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("mother"),"Moth Hall installed"):
		await _close(d)
		return
	for glyph: String in ["square","square","wave","wave","wave"]:
		for i in 180:
			if a.age>=m.guard_until:
				break
			await get_tree().physics_frame
		if not await _draw(d,a,glyph):
			break
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.finished and d.victory and m.stage==3,"two stone Bolts followed by three douses")
	await _close(d)
