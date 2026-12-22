extends "res://tests/duel_a_kit.gd"
## Ordinary release -> recognizer -> real bolt -> swept contact -> Breakable.
## The tests supply the lock point, not a collider, a school or an award.
const Relay := preload("res://scripts/ordan/hub/yard_relay.gd")
const Art := preload("res://scripts/ordan/hub/yard_relay_art.gd")
const Clock := preload("res://tests/duel_c_kit.gd")


func _yard() -> AcademyHub:
	var hub := AcademyHub.open(self,true,"yard")
	await Clock.steps(self,38)
	return hub


func _done_yard(hub: AcademyHub) -> void:
	hub.queue_free()
	await Clock.steps(self,3)
	Physique.forced = ""


func _cast(hub: AcademyHub, which: int, symbol: String) -> void:
	var aim: Vector3 = Relay.STOPS[which]+Vector3.UP*1.10
	var path := stroke(symbol,"bolt",0.25,0.22,844)
	hub.caster.stroke_released.emit(path,aim)
	var flight := aim.distance_to(hub.wizard.tip())/Tuning.f("hub.practice_bolt_speed_mps")
	await Clock.steps(self,ceili(flight*Engine.physics_ticks_per_second)+13)


func test_three_hits_change_the_pennants_and_offer_a_new_course() -> void:
	var h := await _yard()
	var relay := h.yard_relay
	t.eq(relay.records.size(),7,"all seven practice props are in the repair ledger")
	t.eq(relay.mark,0,"near dummy is first")
	await _cast(h,0,"M")
	t.eq(relay.lit,[0],"the first real hit lights a lantern")
	t.check(relay.records[0].hurt,"practice damage still reaches HubRepair")
	await _cast(h,1,"wave")
	t.eq(relay.lit,[0,1],"another school works")
	await _cast(h,5,"square")
	t.eq(relay.lit,[0,1,5],"far archery board closes the route")
	t.eq(relay.ink,[Wizard.school_color("fire"),Wizard.school_color("water"),Wizard.school_color("earth")],"phoenix wears the actual shot colours")
	t.check(relay.mark==-1 and relay._festival>0.0,"time to watch the display")
	await Clock.steps(self,ceili((Relay.FINALE+0.1)*Engine.physics_ticks_per_second))
	t.check(relay.route==1 and relay.lit.is_empty() and relay.mark==2,"new route automatically ready")
	h.walk_path([Vector2(-15,-7),Vector2(-11,-5)])
	for i in 840:
		if not h.in_yard() and relay.route==0:
			break
		await get_tree().physics_frame
	t.check(not h.in_yard() and relay.route==0,"walking back out restarts the easy course")
	await _done_yard(h)


func test_miss_probe_and_long_pause_never_award_or_remove_lanterns() -> void:
	var h := await _yard()
	var relay := h.yard_relay
	h.practice_bolt(Relay.STOPS[5]+Vector3.UP*1.1)
	await Clock.steps(self,120)
	t.check(relay.lit.is_empty(),"repair probes cannot earn progress")
	await _cast(h,0,"M")
	await _cast(h,5,"M")
	t.eq(relay.lit,[0],"an out-of-order target does not count or reset")
	var pause := Tuning.f("hub.repair_quiet_s")+Tuning.f("hub.repair_anticip_s")+Tuning.f("hub.repair_fly_s")+Tuning.f("hub.repair_stagger_s")+0.75
	await Clock.steps(self,ceili(pause*Engine.physics_ticks_per_second))
	t.check(h.repair.done_count>=1 and relay.lit==[0] and relay.mark==1,"no time limit through an actual repair")
	await _cast(h,1,"M")
	await _cast(h,5,"M")
	t.eq(relay.lit,[0,1,5],"any one school can finish including a replaced prop")
	await _done_yard(h)


func test_existing_damage_is_skipped_and_a_repaired_target_counts() -> void:
	var h := await _yard()
	var relay := h.yard_relay
	var rec: HubRepair.Rec = relay.records[0]
	var first := rec.b.get_instance_id()
	for i in 4:
		if not relay._up(0):
			break
		h.practice_bolt(Relay.STOPS[0]+Vector3.UP*1.10)
		await Clock.steps(self,60)
	t.check(not relay._up(0) and relay.mark>0,"never ask a player to hit rubble")
	t.check(relay.lit.is_empty(),"unrecognized repair probe does not score")
	for i in 1600:
		if relay._up(0) and rec.b.get_instance_id()!=first:
			break
		await get_tree().physics_frame
	t.check(relay._up(0) and rec.b.get_instance_id()!=first,"the recorded slot gained a new prop")
	relay._start(0)
	await _cast(h,0,"wave")
	t.eq(relay.lit,[0],"fresh target, still the same slot")
	await _done_yard(h)


# Read the actual submitted transforms even with the dummy renderer.
class View extends Art:
	var submitted: Array[Transform3D] = []
	var overflow := false

	func _box(p: Vector3, size: Vector3, colour: Color, power := 0.2, turn := Basis.IDENTITY) -> void:
		overflow = overflow or _count>=_writing.instance_count
		submitted.append(Transform3D(turn.scaled_local(size),p))
		super._box(p,size,colour,power,turn)

	func snapshot(point: Vector3, wide: bool, ink: Array[Color], age: float, still: bool) -> Array[Transform3D]:
		submitted = []
		paint(Vector3(-16,3.5,8),Vector3.LEFT,Vector3(-19,1,9),age,still,ink,true,point,wide,Vector3(-25,1.2,15.5),age,false)
		return submitted


func test_three_readers_and_frozen_accessible_marker_fit_the_budget() -> void:
	var stage := View.new()
	add_child(stage)
	stage.build(BoxMesh.new(),255)
	t.eq(stage.readers.size(),3,"three supporters")
	var count := stage.get_child_count()
	var colours: Array[Color] = []
	var bounds := true
	var highest := 0
	for j in 4:
		if j>0:
			colours.append([Color.RED,Color.BLUE,Color.TAN][j-1])
		for i in Relay.STOPS.size():
			var point: Vector3 = Relay.STOPS[i]
			var fixed := stage.snapshot(point,i>=5,colours,0.25,true)
			var seat := stage.readers[0].transform
			t.check(fixed==stage.snapshot(point,i>=5,colours,2.57,true) and seat==stage.readers[0].transform,"no repeated motion when reduced")
			for frame in 14:
				var pose := stage.snapshot(point,i>=5,colours,frame*0.25,false)
				highest = maxi(highest,pose.size())
				for xf: Transform3D in pose:
					bounds = bounds and Art.BOUNDS.has_point(xf.origin) and xf.is_finite()
	t.check(bounds and highest>90 and not stage.overflow,"phoenix and markers fit one fixed batch (%d)" % highest)
	t.eq(stage.get_child_count(),count,"no per-frame nodes")
	t.check(stage.find_children("*","CollisionObject3D",true,false).is_empty(),"no physical props or extra ray targets")
	t.check(stage.find_children("*","Light3D",true,false).is_empty(),"pigments only")
	stage.queue_free()
	await get_tree().process_frame
