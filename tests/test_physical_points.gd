extends "res://tests/pair_kit.gd"

const Wake := preload("res://scripts/duel/pairs/payoff.gd")


func _touch(part: VoxelPart) -> Vector3:
	var space := part.get_world_3d().direct_space_state
	for d: Vector3 in [Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.RIGHT,Vector3.LEFT]:
		var near := part.global_position + d * 0.47
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(near,part.global_position,VoxelPart.LAYER_BODY))
		if r.get("collider") is VoxelPart and r.collider.host_part(r.shape) == part:
			return r.position
	return Vector3.INF


func test_real_surfaces_are_not_interchangeable() -> void:
	var m := await lab_match(["M"],{"foe":"still"})
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	var queue := m.court.hits
	var landed := {}
	queue.landed.connect(func(e: HitEvent, target: Fighter, receiver: VoxelPart, result: Dictionary):
		if target == f:
			landed[e] = [receiver,result.get("contact_point",Vector3.INF)])
	var n := 0
	for name_: String in ["head","torso","upperArmR","shinL"]:
		var limb: VoxelPart = f.by_name[name_]
		var point := _touch(limb)
		if not t.check(point.is_finite(),name_ + " exposed to a genuine physics ray"):
			continue
		var ev := HitEvent.new()
		ev.velocity = (limb.global_position-point).normalized()*9.0
		ev.mass_kg = 0.1
		ev.kind = "blunt"
		ev.school = "necromancy"
		ev.point = point
		ev.can_sever = false
		queue.push(ev,f,limb)
		queue.drain()
		if t.check(landed.has(ev),name_ + " gets an accepted non-empty contact"):
			t.check(landed[ev][0] == limb and point.is_equal_approx(landed[ev][1]),name_ + " wound stays at the ray intersection")
			n += 1
			print("IMPACT SURFACE ",name_," ",point," applied ",landed[ev][1])
	t.eq(n,4,"four separate limb surfaces")
	await Kit.close(self,m)


func test_delayed_damage_and_visual_follow_the_limb() -> void:
	var m := await lab_match(["M"],{"foe":"still"})
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	var queue := m.court.hits
	var part: VoxelPart = f.by_name.shinR
	var at := _touch(part)
	if not t.check(at.is_finite(),"shin surface"):
		await Kit.close(self,m)
		return
	var expected := part.to_local(at)
	var wake := Wake.new()
	wake.setup(f,{"kind":"smoulder"},part,at)
	m.court.add_child(wake)
	var events := []
	queue.landed.connect(func(e: HitEvent, target: Fighter, p: VoxelPart, res: Dictionary):
		if target == f:
			events.append([e,p,res.get("contact_point",Vector3.INF)]))
	var per := Tuning.i("spell.hit_queue_per_tick")
	for i in per+1:
		var ev := HitEvent.new()
		ev.point = at
		ev.velocity = (part.global_position-at).normalized()*9.0
		ev.mass_kg = 0.08
		ev.kind = "blunt"
		ev.school = "water"
		ev.can_sever = false
		queue.push(ev,f,part,0.72,at,i+77,ev.velocity)
	queue.drain()
	t.eq(events.size(),per,"last wound is actually deferred")
	f.teleport(f.torso.global_position + Vector3.RIGHT*0.85)
	queue.drain()
	var now := part.to_global(expected)
	t.check(now.distance_to(at)>0.8 and wake.impact_at().is_equal_approx(now),"the mark moved with its shin")
	if t.check(events.size()==per+1,"deferred hit applied exactly once"):
		t.check(events.back()[1]==part and events.back()[2].is_equal_approx(now),"same local spot after target motion")
		t.check(events.back()[0].point.is_equal_approx(at),"original contact remains available to the cast")
	await Kit.close(self,m)
