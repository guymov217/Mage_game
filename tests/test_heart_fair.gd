extends "res://tests/hint_hand.gd"
## The Heart of the Pot keeps the promises its hints make to a hand that is not perfect (docs/tech/heart_input_he.md): what is sent
## off inside the gold ring strikes, "No clear shot" is said only when there is none, and a tree that has turned its heart away
## waits until he has come round. The whole fights are played by heart_person.gd, one process each.


func _tree() -> CreatureDirector:
	var d := await _open("pot_heart",6)
	_calm(d)
	await _steps(0.2)
	return d


## A stone let go inside the ring, beside its middle, high or low, flat or lobbed, strikes the root; outside the ring it is his own miss.
func test_inside_the_ring_strikes() -> void:
	for row: Array in [[Vector2(0.0,0.75),true],[Vector2(0.7,0.0),true],[Vector2(-0.5,0.5),true],[Vector2(0.0,3.4),false]]:
		var d := await _tree()
		var at: Vector3 = d.clue.focus()
		_look(d,at)
		await _steps(0.1)
		var cam := d.yard.magister
		var to := cam.global_position.direction_to(at)
		var side := UP_.cross(to).normalized()
		var r: float = d.clue.step.wide
		var beside: Vector3 = at+(side*row[0].x+to.cross(side)*row[0].y)*r
		var far := cam.global_position+cam.global_position.direction_to(beside)*30.0
		var led: Dictionary = d.clue.lead(d.hand(),far,20.0)
		t.eq(not led.is_empty() and led.to.distance_to(at) < 0.15,row[1],"let go at %s of the ring" % row[0])
		if not row[1]:
			await _close(d)
			continue
		var was: Array = d.clue.step.done.duplicate(true)
		for lob: bool in [false,true]:
			var ev := CastEvent.new()
			ev.spec = SpellSpec.new()
			ev.spec.subject = "telekinesis"
			ev.spec.form = "bolt"
			ev.spec.radius_m = 0.5
			ev.spec.speed_mps = 26.0
			ev.spec.power = 0.6
			ev.spec.copies = 1
			ev.spec.arc = lob
			ev.stroke = Stroke.new()
			ev.tip = d.hand()
			ev.lock_point = far
			ev.aim_dir = ev.tip.direction_to(far)
			d.projectiles.launch(ev)
			for i in 90:
				await get_tree().physics_frame
				_calm(d)
			if d.clue.step.done != was:
				break
			t.check(false,"a %s spell sent off inside the ring counts" % ("lobbed" if lob else "flat"))
		t.check(d.clue.step.done != was,"it counted")
		await _close(d)


const UP_ := Vector3.UP


## The words "no clear shot" are said only while something stands in the way of a spell as wide as a fist, wherever he stands.
func test_no_clear_shot_is_true() -> void:
	var d := await _tree()
	var a := d.active[0]
	var Acts := d.Boss.Green.Acts
	d.Boss.Green._lift(a,0)
	var said := 0
	var free := 0
	for i in 16:
		var p: Vector3 = Vector3(a.memory.crown.x,0.0,a.memory.crown.z)+Vector3.FORWARD.rotated(UP_,TAU*i/16.0)*6.4
		if maxf(absf(p.x),absf(p.z)) > 9.0:
			continue
		a.memory.guard_at = INF
		a.memory.thirst_until = a.age+30.0
		await _go(d,p)
		_calm(d)
		# The jar swings: what holds for a whole second has to be said, what changes meanwhile may be said either way.
		var clear := 0
		var walk := 0
		for k in 100:
			await get_tree().physics_frame
			_calm(d)
			var at: Vector3 = a.part_target("heart")
			if _strikes(d,a,at):
				clear += 1
			walk += int(not (d.clue.step.via as Array).is_empty())
		print("   from ",p.snappedf(0.1)," clear ",clear," sent on ",walk)
		if clear == 100:
			free += 1
			t.check(walk < 50,"he can strike from %s and is told to" % p.snappedf(0.1))
		elif clear == 0:
			said += 1
			t.check(walk > 50,"he cannot strike from %s and is sent on" % p.snappedf(0.1))
	t.check(said > 0 and free > 0,"both are met on the way round (%d, %d)" % [said,free])
	await _close(d)


## Every way a spell as wide as a fist has from his wand to the heart, straight or lobbed over what lies low.
func _strikes(d: CreatureDirector, a: Creature, at: Vector3) -> bool:
	for lift: float in [0.0,0.4]:
		for over: float in [0.0,0.56,1.12,1.6]:
			var from: Vector3 = d.hand()+UP_*lift
			var was := from
			for k in 24:
				var u := (k+1)/24.0
				var p := from.lerp(at,u)+UP_*4.0*over*u*(1.0-u)
				var hit: Dictionary = d.projectiles._sweep(was,p-was,0.28,d.projectiles._parts(d.wizard.f),false)
				if not hit.is_empty():
					if hit.get("actor") == a and hit.get("part") in ["heart","glass_pot"]:
						return true
					break
				was = p
	return false


## It has turned its heart away. It does not turn again before he has had it in his line for a fair while, and the opening waits
## for him while he has not, but not for ever.
func test_the_tree_waits_for_him() -> void:
	var d := await _tree()
	var a := d.active[0]
	var m := a.memory
	var g: Dictionary = Ground.cfg("pot_heart").guard
	m.beat = 1
	m.heart_hits = 1
	m.torn = 1
	d.Boss.Green._lift(a,0)
	t.eq(m.stage,1,"it thirsts")
	var turned := 0
	var was := ""
	var from := a.age
	var long: float = m.thirst_until-a.age
	var open_from := a.age
	var hidden := 0.0
	while m.stage == 1 and a.age-from < 90.0:
		m.beat_at = a.age+9.0
		a.next_attack = a.age+9.0
		await get_tree().physics_frame
		if (m.get("sight",{"open":true}) as Dictionary).open:
			pass
		else:
			open_from = a.age
			hidden += 1.0/120.0
		if m.guard == "tell" and was != "tell":
			turned += 1
			t.check(turned == 1 or a.age-open_from >= float(g.chance_s)-0.1,"turn %d comes after he had it in his line for %.1f s" % [turned,a.age-open_from])
		was = m.guard
	var lasted: float = a.age-from
	print("   turned ",turned," hidden ",hidden," lasted ",lasted," of ",long)
	t.check(turned >= 1,"it does turn")
	var bonus := minf(hidden,float(g.owed_s))+float(g.longer_s)*turned
	t.check(absf(lasted-long-bonus) < 0.6,"the opening waited while it was hidden: %.1f s, %.1f of them given" % [lasted,bonus])
	await _close(d)
