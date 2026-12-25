extends "res://tests/campaign_hand.gd"
## Chapter six. The first test uses live casts. The smaller fixture
## directly supplies registered contact data to test eligibility rules.
const Mother := preload("res://scripts/creatures/moth_boss.gd")


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("moth_mother"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for frame in 5:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _mint(a: Creature) -> int:
	var cells := Mother.Art.cells(a)
	t.check(cells.size()<1300,"silk, lantern and bone wings fit one batch")
	var hue := Mother.Art.MINT.srgb_to_linear()
	var count := 0
	for item: Array in cells:
		var tint: Color = item[1]
		if is_equal_approx(tint.r,hue.r) and is_equal_approx(tint.g,hue.g) and is_equal_approx(tint.b,hue.b):
			count += 1
	return count


func _flying(a: Creature, bug: Dictionary) -> Vector3:
	var body: VoxelPart = bug.body
	var wing := a.visual.get_node(bug.id) as MeshInstance3D
	return wing.to_global(wing.get_aabb().get_center())+body.linear_velocity*0.018


func test_paid_fire_then_star_returns_one_hunter_as_a_lure() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(m.has("mother") and d.caster.symbols.has("star") and _mint(a)==0,"star available in chapter six")
	# Let the hunters spread out. Track a wing in flight, then re-aim
	# at the scales it left on the floor. Neither target is repositioned.
	await _rest(d,2.24)
	# They cross his view at a metre a second and more, and the Bolt needs a third of one. He does as anyone would: he picks a
	# hunter that is neither diving nor over his own feet (he cannot look down at what falls there), and leads her.
	var bug := {"body":null}
	var steady := func(one: Dictionary) -> bool:
		return is_instance_valid(one.body) and one.role=="hunter" and one.body.linear_velocity.length()<1.6 \
			and d.player().distance_to(one.body.global_position)>3.2
	var pick := func() -> void:
		if bug.body!=null and steady.call(m.moths[bug.id]):
			return
		var cam: MagisterCam = d.yard.magister
		var near := INF
		for id: String in m.moths:
			var one: Dictionary = m.moths[id]
			if steady.call(one):
				var off := cam.look_dir().angle_to(cam.global_position.direction_to(one.body.global_position))
				if off<near:
					near = off
					bug.assign(one)
					bug.id = id
	pick.call()
	if not t.check(bug.body!=null,"a hunter in steady flight"):
		await _close(d)
		return
	var pace: float = Tuning.arr("spell.bolt_speed_mps")[1]
	var track := func() -> Vector3:
		pick.call()
		var at := _flying(a,bug)
		return at+bug.body.linear_velocity*d.hand().distance_to(at)/pace
	var ready := func() -> bool:
		var cam: MagisterCam = d.yard.magister
		return cam.look_dir().angle_to(cam.global_position.direction_to(track.call()))<0.03 and steady.call(m.moths[bug.id])
	for go in 3:
		await act(d,{"school":"fire","aim":track,"release_when":ready,"speed":1.34,"size":0.34,"noise":0.0,"delay":0.45})
		if not m.shade.is_empty() or d.finished:
			break
	var prey: String = bug.id
	var fires := d.caster.events.size()
	if not t.check(not m.shade.is_empty(),"paid Fire struck a hunter, aimed at "+prey+", struck "+a.last_part):
		print("MOTH_TRACK ",JSON.stringify({"age":a.age,"target":_xyz(_flying(a,bug)),
			"body":_xyz(bug.body.global_position),"camera":_xyz(d.yard.magister.global_position),
			"speed":_xyz(bug.body.linear_velocity),"role":bug.role}))
		await _close(d)
		return
	var g: Dictionary = m.shade
	var bolt: CastEvent = d.projectiles.event_for(g.source)
	t.check(bolt!=null and bolt.spec.subject=="fire" and bolt.spec.form=="bolt" and bolt.mana_before>bolt.mana_after,
		"actual paid Fire release")
	t.check(g.serial==0 and m.moths[g.id].role=="dead" and m.chaser=="" and _mint(a)>=8,"a trace, no free summon")
	var aim: Vector3 = g.base
	await act(d,{"school":"necromancy","aim":aim,"speed":1.39,"size":0.23,"noise":0.0,"delay":0.02})
	for frame in Engine.physics_ticks_per_second:
		if m.chaser!="" or d.finished:
			break
		await get_tree().physics_frame
	if not t.check(m.chaser!="" and g.get("serial",0)>0,
			"the second flying Bolt reached the bones at %s, last part %s" % [aim,a.last_part]):
		await _close(d)
		return
	var star: CastEvent = d.projectiles.event_for(g.serial)
	t.check(star!=null and star.spec.subject=="necromancy" and star.spec.form=="bolt" and star.mana_before>star.mana_after \
			and d.caster.events.size()==fires+1,"one paid star, no automatic spell")
	var chase: String = m.chaser
	var hunter: VoxelPart = m.moths[chase].body
	var begin := hunter.global_position
	t.check(chase!=g.id and m.moths[chase].role=="hunter" and is_equal_approx(g.until-g.start,8.0),"one living hunter, eight seconds")
	t.check(Mother._select(a,"hunter",begin,0.01)==chase and Mother._select(a,"hunter",begin,0.01,true)=="",
		"unavailable at the wand, still eligible for a dive or a broken thread")
	t.check(Mother._select(a,"hunter",d.hand(),20.0,true)!="","other hunters can still eat a stroke")
	var moved := 0.0
	var close := INF
	for frame in 3*Engine.physics_ticks_per_second:
		if m.chaser!=chase or d.finished:
			break
		moved = maxf(moved,begin.distance_to(hunter.global_position))
		if a.age>g.start+0.60:
			close = minf(close,hunter.global_position.distance_to(g.point))
		if g.bump>0.0:
			break
		await get_tree().physics_frame
	t.check(moved>0.30 and close<0.56 and g.get("bump",-1.0)>0.0 and _mint(a)>=8,
		"real pursuit and contact, moved %.2f m, nearest %.2f m" % [moved,close])
	t.check(m.stage==0 and m.pane==0 and not m.half and not d.victory,"flame and victory conditions unchanged")
	await _close(d)


func _bolt(a: Creature, id: int, school: String) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = a.director.wizard
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = school
	ev.mana_before = 65.0
	ev.mana_after = 49.0
	a.director.projectiles._events[id] = ev
	return ev


func test_bones_require_a_real_second_contact_and_spend_once() -> void:
	var d := await _open(true)
	var a := d.active[0]
	var m := a.memory
	var at := a.pos().slide(Vector3.UP)+Vector3.UP*2.0
	_bolt(a,30,"fire")
	a.last_part = "moth_04"
	a.last_spell_id = 30
	Mother.hit(a,"fire","bolt",0.6,at,"")
	if not t.check(m.hard and not m.shade.is_empty(),"Master also leaves bones for a fallen hunter"):
		await _close(d)
		return
	var p: Vector3 = m.shade.base
	var floor_hit: Dictionary = d.projectiles._ray(p+Vector3.UP,p-Vector3.UP)
	Mother.on_floor(d,floor_hit.collider,p,31)
	# An Echo has its own paid serial but reuses the last glyph's quality.
	_bolt(a,31,"necromancy").spec.set_meta(Grammar.META,{"echo":true})
	Mother.on_floor(d,floor_hit.collider,p,31)
	t.check(m.shade.serial==0 and m.chaser=="","a second deliberate glyph is required")
	var ev := _bolt(a,32,"necromancy")
	ev.mana_after = ev.mana_before
	Mother.on_floor(d,floor_hit.collider,p,32)
	_bolt(a,33,"necromancy").spec.copies = 3
	Mother.on_floor(d,floor_hit.collider,p,33)
	_bolt(a,34,"necromancy").spec.payload = "air"
	Mother.on_floor(d,floor_hit.collider,p,34)
	_bolt(a,35,"necromancy")
	Mother.on_floor(d,floor_hit.collider,p+Vector3.LEFT,35)
	Mother.on_floor(d,a.torso,p,35)
	_bolt(a,36,"life")
	Mother.on_floor(d,floor_hit.collider,p,36)
	t.check(m.shade.serial==0 and m.chaser=="","no free, mixed, copied, wrong-school or off-target activation")
	_bolt(a,37,"necromancy")
	Mother.on_floor(d,floor_hit.collider,p,37)
	if not t.check(m.chaser!="" and m.shade.serial==37,"first eligible star"):
		await _close(d)
		return
	var deadline: float = m.shade.until
	var selected: String = m.chaser
	a.age += 1.0
	_bolt(a,38,"necromancy")
	Mother.on_floor(d,floor_hit.collider,p,38)
	t.check(m.chaser==selected and m.shade.until==deadline and m.shade.serial==37,"no stacking or extension")
	a.age = deadline
	Mother._shade(a)
	t.check(m.chaser=="" and m.shade.is_empty() and _mint(a)==0,"the lure releases its hunter and clears all art")
	Mother.on_floor(d,floor_hit.collider,p,38)
	t.check(m.shade.is_empty() and m.moths.moth_04.role=="dead","spent bones cannot be farmed")
	# A second setup, this time interrupted by physical cover on the
	# sight line. No other hunter can inherit a lure once the line breaks.
	_bolt(a,39,"fire")
	a.last_spell_id = 39
	a.last_part = "moth_05"
	Mother.hit(a,"fire","bolt",0.6,at,"")
	_bolt(a,40,"necromancy")
	Mother.on_floor(d,floor_hit.collider,p,40)
	if t.check(m.chaser!="","fresh remains can be raised"):
		var wall := StaticBody3D.new()
		var block := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3.ONE*0.7
		block.shape = box
		wall.collision_layer = VoxelPart.LAYER_WORLD
		wall.add_child(block)
		d.add_child(wall)
		wall.global_position = m.moths[m.chaser].body.global_position.lerp(m.shade.point,0.5)
		for frame in 6:
			await get_tree().physics_frame
		t.check(m.shade.is_empty() and m.chaser=="","physical cover ends the chase")
		wall.queue_free()
	await _close(d)
