extends Node
## Test the live campaign avatar and the actual posed book. Nothing in
## the wand tests calls impact() or passes a synthetic point to fire().
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Atlas := Boss.Atlas
var t


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("open_tome"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 4:
		await get_tree().physics_frame
	_flung(d.active[0])
	return d


## As after a page has turned: the ribbon hangs out (living_bosses.md; that it comes out only then: test_living_bosses).
## (memory.plain: the rules of its body alone. The parts of its fight: test_boss_acts.)
func _flung(a: Creature) -> void:
	a.memory.plain = true
	a.memory.goal = int(Atlas._cfg.boss.solving_hits[3 if a.memory.hard else 2])
	a.memory.ribbon_until = INF
	Atlas._ribbon_visible(a,true)


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _hit(a: Creature, school: String, part: String, serial: int) -> void:
	a.director.impact(a,school,"bolt",1.0,a.part_target(part),Vector3.RIGHT,"",part,serial)


func test_read_burn_expose_regrow() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("atlas"),"chapter variant"):
		await _close(d)
		return
	t.eq(m.goal,3,"normal spine")
	_hit(a,"earth","left_binding",1)
	_hit(a,"fire","left_binding",2)
	t.check(m.hits == 0 and m.burn_until == 0.0,"binding is locked and not the ribbon")
	_hit(a,"fire","bookmark",3)
	t.check(is_equal_approx(m.burn_until-a.age,1.2),"real burn fuse")
	a.age = m.burn_until+0.01
	Boss.tick(a,0.0)
	t.check(m.stage == 1 and is_equal_approx(m.jam_until-a.age,12.0),"twelve seconds")
	t.check(not a.visual.get_node("bookmark").visible,"burnt ribbon stops receiving hits")
	_hit(a,"earth","left_binding",3)
	_hit(a,"air","right_binding",4)
	t.eq(m.hits,0,"same cast and weak hit excluded")
	_hit(a,"earth","left_binding",5)
	t.eq(m.hits,1,"a stone Bolt leaves its mark")
	t.check(m.jam_until-a.age < 1.0,"and shakes the stuck page loose: one blow for one crossing")
	_hit(a,"earth","right_binding",55)
	t.eq(m.hits,2,"a second in the same moment counts")
	a.age = m.jam_until+0.01
	Boss.tick(a,0.0)
	t.check(not Atlas.ribbon_out(a),"the new ribbon waits for the next turned page")
	_flung(a)
	t.check(m.stage == 0 and a.visual.get_node("bookmark").visible,"ribbon regrows")
	_hit(a,"earth","spine",6)
	t.eq(m.hits,2,"regrowth guards the cracked spine")
	_hit(a,"blades","bookmark",7)
	_hit(a,"earth","spine",8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.finished and d.victory,"cutting the new ribbon works")
	await _close(d)


func test_master_stuck_page_and_physical_bridge() -> void:
	var d := await _open(true)
	if d.challenge:
		d.challenge.stop()
	var a := d.active[0]
	var m := a.memory
	t.eq(m.goal,4,"hard spine")
	_hit(a,"blades","bookmark",1)
	a.next_attack = a.age
	Boss.tick(a,0.0)
	t.check(m.move == "page_cast" and a.telegraph >= 0.89,"never writes faster than an apprentice")
	t.check(Atlas.Art.cells(a,Atlas.ribbon(a),Atlas.cover(a),Atlas.cover(a,1.0)).size() > 20,"raised cover sigils and page")
	a.telegraph = 0.0
	Boss.fire(a)
	t.eq(d.projectiles._shots.back().school,"earth","exposed book still shoots")
	a.age = a.next_attack+0.01
	Boss.tick(a,0.0)
	t.eq(m.move,"floor_page","frame writes after the bolt")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(m.bridge is StaticBody3D and m.bridge.collision_layer == VoxelPart.LAYER_WORLD,"solid bridge")
	t.check(Atlas.Art.cells(a,Atlas.ribbon(a),Atlas.cover(a),Atlas.cover(a,1.0)).size()>240,"raised field of stone teeth")
	a.age = m.floor_until+0.01
	Boss.tick(a,0.0)
	t.check(not m.has("bridge") and m.floor_until == 0.0,"bridge released")
	a.age = a.next_attack+0.01
	Boss.tick(a,0.0)
	t.eq(m.page,"earth","stuck page repeats")
	await _close(d)


func test_unbound_lanes_commit_before_the_floor_hits() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	_hit(a,"blades","bookmark",31)
	m.page = "water"
	m.next = "floor_page"
	a.next_attack = a.age
	Boss.tick(a,0.0)
	t.check(m.move == "floor_page" and m.lanes == [0.0],"single frame before the spine cracks")
	_hit(a,"earth","left_binding",32)
	_hit(a,"earth","left_binding",33)
	t.check(m.unbound and m.lanes == [0.0],"a hit cannot add hazards mid-warning")
	a.telegraph = 0.0
	Boss.fire(a)
	t.eq(m.lanes,[0.0],"first flood keeps the advertised width")
	a.age = a.next_attack+0.01
	m.next = "floor_page"
	Boss.tick(a,0.0)
	var center: Vector3 = m.floor_center
	t.eq(m.lanes,[0.0,-4.8,4.8],"the following page shows all three strips")
	d.wizard.f.teleport(center+Vector3.BACK*2.4)
	a.telegraph = 0.0
	Boss.fire(a)
	Boss.tick(a,0.0)
	t.check(m.floor_center == center and not d.has_effect("slow"),"dodging into the first gap works")
	d.wizard.f.teleport(center+Vector3.FORWARD*2.4)
	Boss.tick(a,0.0)
	t.check(not d.has_effect("slow"),"the opposite gap is safe too")
	d.wizard.f.teleport(center+Vector3.FORWARD*4.8)
	Boss.tick(a,0.0)
	t.check(d.has_effect("slow") and d.has_effect("atlas_soaked"),"the outer water strip is live")
	await _close(d)


func _aim(d: CreatureDirector, p: Vector3) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(p)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _draw(d: CreatureDirector, a: Creature, glyph: String, form := "bolt") -> bool:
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
	var p := Atlas.ribbon(a) if glyph == "M" else Atlas.cover(a)
	if form == "rune":
		p.y = 0.0
	_aim(d,p)
	if not t.check(d.caster.fire(),"fire the aimed "+form):
		return false
	t.eq(d.caster.events.back().spec.form,form,"recognized form")
	for i in 100:
		await get_tree().physics_frame
		if d.finished or a.memory.burn_until > 0.0 or a.age-a.memory.hit_at < 0.1:
			break
	return true


func test_burn_with_a_real_floor_rune() -> void:
	var d := await _open()
	var a := d.active[0]
	if await _draw(d,a,"M","rune"):
		t.check(a.memory.burn_until > a.age,"the rune under a hanging ribbon ignites it")
	await _close(d)


func test_fight_through_the_wand() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	for n in 3:
		for i in 240:
			if m.stage == 0:
				break
			await get_tree().physics_frame
		_flung(a)
		# (The ribbon moves and a page may pass before it: he has three tries, as a player would.)
		for again in 3:
			if not await _draw(d,a,"M") or m.burn_until > a.age:
				break
			await get_tree().create_timer(0.8,true,true).timeout
		if not t.check(m.burn_until > a.age,"the real Fire Bolt hits the tassel (%d)" % n):
			break
		for i in 180:
			await get_tree().physics_frame
			if m.stage == 1:
				break
		if not t.check(m.stage == 1,"turns the binding toward the player (%d)" % n):
			break
		await _draw(d,a,"square")
		t.eq(m.hits,n+1,"a real Earth Bolt leaves its mark")
	t.check(d.finished and d.victory,"the third stone breaks the spine")
	await _close(d)
