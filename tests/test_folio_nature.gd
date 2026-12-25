extends "res://tests/campaign_hand.gd"
## The first room uses the ordinary Atlas opening. The second chooses
## the fire page and starts its tell on a held Y, then lets the actual
## inputs, sweep, paving, warning and floor simulation resolve the play.
const Atlas := preload("res://scripts/creatures/atlas_boss.gd")


func _open() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("open_tome"),true,false,
		AcademySession.saved_look())
	d.set_meta("story_beat",Atlas.Leaf.STORY)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for i in 5:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _green(a: Creature) -> int:
	var cells := Atlas.Art.cells(a,Atlas.ribbon(a),Atlas.cover(a),Atlas.cover(a,1.0))
	t.check(cells.size()<=768,"living manuscript uses one batch (%d)" % cells.size())
	var sprout := Atlas.Art.SPROUT.srgb_to_linear()
	var n := 0
	for row: Array in cells:
		var hue: Color = row[1]
		if is_equal_approx(hue.r,sprout.r) and is_equal_approx(hue.b,sprout.b):
			n += 1
	return n


func test_paid_vines_steady_the_visible_bookmark_without_burning_it() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(m.has("atlas") and d.caster.symbols.has(d.glyph("nature")) and _green(a)==0,"unbound tassel")
	var aim := func(): return Atlas.ribbon(a)
	# (The book lets its ribbon hang out only between its blows.)
	for i in 8*Engine.physics_ticks_per_second:
		if Atlas.ribbon_out(a):
			break
		await get_tree().physics_frame
	t.check(Atlas.ribbon_out(a),"the bookmark hangs out")
	await act(d,{"school":"nature","aim":aim,"size":0.23,"noise":0.0,"speed":1.32,"delay":0.03})
	t.check(m.root_until==0.0,"no roots at release")
	for i in Engine.physics_ticks_per_second:
		if m.root_until>a.age:
			break
		await get_tree().physics_frame
	if not t.check(m.root_until>a.age and a.last_part=="bookmark","the Y hit the tassel, struck "+a.last_part):
		await _close(d)
		return
	var deadline: float = m.root_until
	var ev: CastEvent = d.projectiles.event_for(a.last_spell_id)
	t.check(Atlas._nature(a,a.last_spell_id) and d.caster.events.size()==1 and d.caster.events[0]==ev,"one paid Y")
	t.check(absf(deadline-a.age-1.5)<0.02 and m.grip_until>=deadline and _green(a)>=12,"two steadying shoots for 1.5 s")
	t.check(m.stage==0 and m.hits==0 and m.burn_until==0 and not m.shut,"no fire, crack or free progression")
	print("ORDAN_FOLIO ",JSON.stringify({"effect":"bind","at":_xyz(Atlas.ribbon(a)),"cost":ev.mana_before-ev.mana_after,"left":deadline-a.age}))
	await act(d,{"school":"fire","aim":aim,"size":0.24,"noise":0.0,"speed":1.32,"delay":0.03})
	for i in Engine.physics_ticks_per_second:
		if m.burn_until>a.age:
			break
		await get_tree().physics_frame
	var fire: CastEvent = d.projectiles.event_for(a.last_spell_id)
	t.check(fire!=null and fire.spec.subject=="fire" and fire.mana_before>fire.mana_after and m.burn_until>a.age
		and a.age<=deadline and m.root_until==0.0 and m.hits==0 and not d.victory,
		"a second paid cast ignites the bookmark within the hold, cover still intact")
	await _close(d)


func test_paid_nature_on_a_committed_fire_strip_protects_for_two_seconds() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var aim := d.player().slide(Vector3.UP)+Vector3.RIGHT*2.67
	var arm := func():
		m.page = "fire"
		Atlas._warn(a,"floor_page")
		return true
	await act(d,{"school":"nature","aim":aim,"release_when":arm,"size":0.23,"noise":0.0,"speed":1.32,"delay":0.02})
	for i in Engine.physics_ticks_per_second:
		if not m.moss.is_empty():
			break
		await get_tree().physics_frame
	if not t.check(not m.moss.is_empty() and m.move=="floor_page","Y struck the physical mosaic during the warning"):
		await _close(d)
		return
	var ev: CastEvent = d.projectiles.event_for(m.moss.serial)
	t.check(Atlas._nature(a,m.moss.serial) and d.caster.events.size()==1 and d.caster.events[0]==ev,"one real Nature Bolt")
	t.check(m.moss.until==0.0 and m.floor_until==0 and _green(a)>=8,"the roots arrive before the lava")
	for i in Engine.physics_ticks_per_second:
		if m.floor_until>0.0:
			break
		await get_tree().physics_frame
	if not t.check(m.floor_until>a.age and not m.moss.is_empty(),"the attack went off normally"):
		await _close(d)
		return
	var until: float = m.moss.until
	t.check(is_equal_approx(until-m.floor_start,2.0) and until<m.floor_until,"two seconds in a longer real fire strip")
	var start: float = m.strike_at
	var p := d.player()
	await act(d,{"move":Vector2.UP,"wait":0.19})
	await act(d,{"wait":0.33})
	t.check(d.player().distance_to(p)>0.10 and Atlas.moss_at(a,d.player()) and m.strike_at==start,
		"the moving player stands safely on the marked lane")
	print("ORDAN_FOLIO ",JSON.stringify({"effect":"moss","at":_xyz(m.moss.at),"cost":ev.mana_before-ev.mana_after,
		"safe":until-m.floor_start,"walk":d.player().distance_to(p)}))
	for i in 2*Engine.physics_ticks_per_second:
		if a.age>=until+0.02:
			break
		await get_tree().physics_frame
	t.check(not Atlas.moss_at(a,d.player()) and _green(a)==0 and m.strike_at>a.age,"fire returns to the strip on time")
	t.check(m.hits==0 and m.stage==0 and not d.finished,"no free win")
	await _close(d)


func _event(a: Creature, id: int) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = a.director.wizard
	ev.spec = SpellSpec.new()
	ev.spec.subject = "nature"
	ev.spec.form = "bolt"
	ev.mana_before = 54.0
	ev.mana_after = 40.0
	a.director.projectiles._events[id] = ev
	return ev


func test_one_lane_only_and_only_on_the_marked_page() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	m.unbound = true
	var p := d.player().slide(Vector3.UP)+Vector3.RIGHT*1.5
	var slab: Dictionary = d.projectiles._ray(p+Vector3.UP,p-Vector3.UP)
	var body: Object = slab.collider
	_event(a,10)
	Atlas.on_floor(d,body,p,10)
	t.check(m.moss.is_empty(),"a quiet floor never banks a cast")
	m.page = "water"
	Atlas._warn(a,"floor_page")
	Atlas.on_floor(d,body,p,10)
	t.check(m.moss.is_empty(),"water remains slippery")
	m.page = "fire"
	Atlas._warn(a,"floor_page")
	_event(a,11).mana_after = 54.0
	_event(a,12).spec.payload = "air"
	_event(a,13).spec.copies = 3
	_event(a,14).spec.subject = "life"
	_event(a,15).caster = null
	for serial in range(11,17):
		Atlas.on_floor(d,body,p,serial)
	Atlas.on_floor(d,a.torso,p,10)
	Atlas.on_floor(d,body,p+Vector3.BACK*1.8,10)
	t.check(m.moss.is_empty(),"wrong caster, contact, form and payment excluded")
	Atlas.on_floor(d,body,p,10)
	a.telegraph = 0.0
	Atlas.fire(a)
	t.check(m.lanes.size()==3 and Atlas.moss_at(a,p) and _green(a)>=8,"unbound book, a single green lane")
	for lane: float in [-4.8,4.8]:
		var edge := p+Vector3.BACK*lane
		_event(a,21)
		Atlas.on_floor(d,body,edge,21)
		t.check(not Atlas.moss_at(a,edge) and Atlas._lane(a,edge)==lane,"adjacent strip remains dangerous")
	a.age = m.floor_until+0.01
	Atlas._floor_tick(a)
	t.check(m.moss.is_empty() and _green(a)==0,"the next page starts fresh")
	await _close(d)
