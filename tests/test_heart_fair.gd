extends "res://tests/hint_hand.gd"
## The Heart of the Pot keeps the promises its hints make to a hand that is not perfect (docs/tech/heart_input_he.md): what is sent
## off inside the gold ring strikes, he is sent on his way only when there is no clear shot, and a tree that has turned its heart away
## waits until he has come round. The whole fights are played by heart_person.gd, one process each.
const View := preload("res://scripts/creatures/trial_view.gd")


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


const Eye := preload("res://tests/drawn_eye.gd")
const UP_ := Vector3.UP


## He is sent on (the arrows) only while something stands in the way of a spell as wide as a fist, wherever he stands.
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


## Whether a spell as wide as a fist gets from his wand to the heart.
func _strikes(d: CreatureDirector, a: Creature, at: Vector3) -> bool:
	for lift: float in [0.0,0.4]:
		var from: Vector3 = d.hand()+UP_*lift
		var hit: Dictionary = d.projectiles._sweep(from,at-from,0.3,d.projectiles._parts(d.wizard.f),false)
		if hit.get("actor") == a and hit.get("part") in ["heart","glass_pot"]:
			return true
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


## A wand that hangs low sends its bolt from his belt, and the bolt still goes through the very point the crosshair lies on; what
## had turned the shot aside turns it as far from there. Where no gold ring steers: another boss, and the Master's trials.
func test_a_low_wand_meets_the_crosshair() -> void:
	for id: String in ["pot_heart","ink_whale"]:
		var d := await _open(id)
		_calm(d)
		await _steps(0.3)
		if id == "pot_heart":
			d.difficulty = "hard"
		for row: Array in [[3.0,0.0,0.0],[3.0,0.6,0.0],[6.0,0.3,0.0],[6.0,0.6,0.0],[6.0,0.6,8.0]]:
			d.projectiles._shots.clear()
			var p := d.player()
			var fwd: Vector3 = d.yard.magister.flat_forward()
			var ev := CastEvent.new()
			ev.spec = SpellSpec.new()
			ev.spec.subject = "earth"
			ev.spec.form = "bolt"
			ev.spec.radius_m = 0.4
			ev.spec.speed_mps = 24.0
			ev.spec.power = 0.2
			ev.spec.copies = 1
			ev.stroke = Stroke.new()
			ev.tip = p+fwd*0.6+UP_*(-0.3-float(row[1]))
			ev.lock_point = p+fwd*float(row[0])+UP_*-0.3
			ev.aim_dir = ev.tip.direction_to(ev.lock_point).rotated(UP_,deg_to_rad(row[2]))
			d.projectiles.launch(ev)
			for i in 6:
				if not d.projectiles._shots.is_empty():
					break
				await get_tree().physics_frame
			if not t.check(not d.projectiles._shots.is_empty(),"%s: a spell leaves" % id):
				continue
			var s: Dictionary = d.projectiles._shots.back()
			var v := (s.v as Vector3).normalized()
			var to: Vector3 = ev.lock_point-s.pos
			t.check((s.pos as Vector3).y > p.y-0.75,"%s: it begins above his shins" % id)
			if row[2] == 0.0:
				t.check((to-v*to.dot(v)).length() < 0.05,"%s, %.0f m, wand %.1f m low: passes %.2f m beside the crosshair" % [id,row[0],row[1],(to-v*to.dot(v)).length()])
			else:
				t.check(absf(rad_to_deg(v.angle_to(to.normalized()))-float(row[2])) < 1.5,"%s: a shot turned aside by %.0f degrees stays so (%.1f)" % [id,row[2],rad_to_deg(v.angle_to(to.normalized()))])
		await _close(d)


## The pull of the gold ring belongs to the tree. At another boss a spell let go inside the ring goes where he aimed it.
func test_only_the_tree_pulls() -> void:
	var d := await _open("ink_whale")
	_calm(d)
	await _steps(0.3)
	var cam := d.yard.magister
	var at: Vector3 = d.player()+cam.flat_forward()*5.0
	d.clue.step = d.Clue.row("eye","","earth",at,{"wide":0.8})
	t.eq(d.clue.lead(d.hand(),at+cam.flat_right()*0.2,24.0),{},"no pull at the whale")
	await _close(d)


## Whoever stands still feeds it: each blow he takes makes the next root harder, higher and redder. Out of one of them, and it is
## as it began. In the Master's trials it never drinks.
func test_the_roots_drink_from_who_stands_still() -> void:
	var Ground := preload("res://scripts/creatures/boss_ground.gd")
	for row: Array in [["story",true],["hard",false]]:
		var d := await _tree()
		d.difficulty = row[0]
		var g = Ground.of(d.active[0])
		var full: Dictionary = Ground.cfg("pot_heart").lane
		var js := []
		for k in 5:
			var p := d.player()
			var from := Vector3(p.x-4.0,0.0,p.z)
			var h: Dictionary = g.open(full,{"at":from,"dir":Vector3.RIGHT,"wait":0.0})
			js.append(h.J)
			var gone := false
			for i in 400:
				await get_tree().physics_frame
				_calm(d)
				if k == 3 and h.phase == "tell" and h.age > float(h.tell)*0.6 and not gone:
					gone = true
					h.at = (h.at as Vector3)+Vector3.BACK*4.0   # (the floor under him is free: he is out of it)
				if h.phase == "over":
					break
			await _steps(0.9)
		print("DRINK ",row[0]," ",js)
		if row[1]:
			t.check(js[1] > js[0]*1.1 and js[2] > js[1]*1.05,"each blow he takes makes the next harder: %s" % [js])
			t.check(is_equal_approx(js[4],js[0]),"out of one, and it is as it began: %s" % [js])
		else:
			t.check(js.all(func(j: float) -> bool: return is_equal_approx(j,js[0])),"the Master's tree never drinks: %s" % [js])
		await _close(d)


## It has turned its heart from him: he is led round to it, but never on past a shot that has stayed free for give_s, however far
## round from the heart he still is.
func test_he_is_not_led_on_past_a_free_shot() -> void:
	var d := await _tree()
	var a := d.active[0]
	var m := a.memory
	var Acts := d.Boss.Green.Acts
	var way: Dictionary = Acts.cfg().way
	d.Boss.Green._lift(a,0)
	m.turns = 1
	var beside := 0
	for i in 16:
		var p: Vector3 = Vector3(m.crown.x,0.0,m.crown.z)+Vector3.FORWARD.rotated(UP_,TAU*i/16.0)*6.4
		if maxf(absf(p.x),absf(p.z)) > 9.0:
			continue
		m.guard_at = INF
		m.thirst_until = a.age+30.0
		await _go(d,p)
		m.sight = {}
		m.free = {}
		_calm(d)
		var clear := 0
		var walk := 0
		var last := false
		for k in 170:
			await get_tree().physics_frame
			_calm(d)
			var at: Vector3 = a.part_target("heart")
			clear += int(Acts.line(a,d.hand(),at,float(way.fist_m),float(way.room_m)).open)
			last = not (d.clue.step.via as Array).is_empty()
			walk += int(last)
		if clear == 170:
			var round_ := not Acts._before(a,a.part_target("heart"))
			beside += int(round_)
			t.check(not last and walk < 145,"from %s the shot stays free%s: led on for %.2f s only" % [p.snappedf(0.1)," beside the trunk" if round_ else "",walk/120.0])
	t.check(beside > 0,"places from which it is free though the heart is far round from him: %d" % beside)
	await _close(d)


## "Leave the glowing lane" is on the page only while one glows under him and will strike there.
func test_the_lane_he_is_told_to_leave() -> void:
	var d := await _tree()
	var a := d.active[0]
	var m := a.memory
	var Green := d.Boss.Green
	_calm(d)
	await _go(d,Vector3(m.crown.x,0.0,m.crown.z)+Vector3.RIGHT*-6.0)
	_calm(d)
	t.check(not Green.in_lane(a),"no lane, no word of one")
	m.line = Vector3.LEFT
	m.phase_move = "root_heave"
	t.check(Green.in_lane(a),"the heave comes his way")
	m.line = Vector3.RIGHT
	t.check(not Green.in_lane(a),"it goes the other way")
	m.phase_move = ""
	var lane: Dictionary = Ground.cfg("pot_heart").lane
	var from := Vector3(m.crown.x,0.0,m.crown.z)
	Ground.of(a).open(lane,{"at":from,"dir":Vector3.LEFT,"wait":0.0})
	t.check(Green.in_lane(a),"a lane of the floor lies under him")
	Ground.of(a).clear()
	t.check(not Green.in_lane(a),"and it is gone")
	await _close(d)


## Words in a fight can be read: what the strip shows stays for read_s of being seen, however fast the reasons change, and then the
## newest come. While he draws the strip is away, and that time does not count.
func test_its_words_stay_long_enough_to_be_read() -> void:
	var d := await _tree()
	var view := View.new()
	view.d = d
	var read_s := float(d.Boss.Green.Acts.cfg().way.read_s)
	t.check(read_s >= 0.8,"at least 0.8 s: %.2f" % read_s)
	var clock := 5.0
	var shown := ""
	var seen := 0.0
	var least := INF
	var changes := 0
	for i in 1200:
		clock += 1.0/120.0
		if i%400 == 390:
			clock += 1.5   # (he draws)
			seen -= 1.0/120.0
		d.clock = clock
		var goal := "words %d" % (i/37)   # (new ones every 0.31 s: each of them has held for words_s)
		var now := String(view._pot_steady({"goal":goal}).goal)
		if now != shown:
			if shown != "":
				least = minf(least,seen)
				changes += 1
				t.eq(now,goal,"the newest words come")
			shown = now
			seen = 0.0
		seen += 1.0/120.0
	t.check(least >= read_s-0.02 and changes >= 6,"no words were shown for less than %.2f s (%d changes)" % [least,changes])
	view.free()
	await _close(d)


## The floor strikes him many times, from in front and from behind, and never bores a hole clean through him: each blow takes its
## voxels beside the last.
func test_blows_never_bore_through_him() -> void:
	var d := await _tree()
	var g = Ground.of(d.active[0])
	var trunk: VoxelPart = d.wizard.f.torso
	var lane: Dictionary = Ground.cfg("pot_heart").lane
	for k in 6:
		_calm(d)
		_look(d,d.clue.focus())
		await _steps(0.2)
		var p := d.player()
		var to: Vector3 = d.yard.magister.flat_forward()*(1.0 if k%2 == 0 else -1.0)
		var h: Dictionary = g.open(lane,{"at":Vector3(p.x,0.0,p.z)+to*4.0,"dir":-to,"wait":0.0})
		g.clear()
		g.blow(h,p)
		await _steps(2.0)
		trunk.hp = 100.0
	var all := {}
	var left := {}
	for i in trunk.alive.size():
		var c := Vector2i(trunk.fx[i],trunk.fy[i])
		all[c] = int(all.get(c,0))+1
		left[c] = int(left.get(c,0))+int(trunk.alive[i] == 1)
	var gone := trunk.alive.count(0)
	var through := all.keys().filter(func(c: Vector2i) -> bool: return all[c] >= 4 and left[c] == 0)
	t.check(gone > 30,"each blow takes voxels where it lands (%d)" % gone)
	t.eq(through.size(),0,"places where one could look clean through him")
	# (And not only the voxels: what is drawn of him, seen from all round. The look into a wound ends on flesh, bone or linen.)
	var saw: PackedInt32Array = Eye.new(d.wizard.f).round_him(trunk.global_position+Vector3.DOWN*0.05,18,30)
	t.check(saw[0] > 100,"the wounds are looked into from eighteen sides (%d looks)" % saw[0])
	t.eq(saw[1],0,"looks that go past flesh that is not drawn and clean through him")
	# (One in a hundred may graze him along his side under the robe, further than the flesh behind a wound is drawn.)
	t.check(saw[2]*100 <= saw[0],"looks that go past flesh that is not drawn onto the inside of his robe (%d of %d)" % [saw[2],saw[0]])
	await _close(d)


## The flesh drawn behind a wound lies under his skin and his robe: all of it that may ever be drawn, on a man not hurt, is met by no
## look from round him or from above (the trunk's own voxels at the shoulders stood out through the sleeves).
func test_the_flesh_behind_a_wound_never_stands_out() -> void:
	var d := await _tree()
	var f: Fighter = d.wizard.f
	var n := 0
	for p: VoxelPart in f.parts:
		if p.fine.has("code") and (p.fine.d as Dictionary).has("k"):
			p.fine.fill = {}
			for i in p.fx.size():
				if FineBody._may_fill(p,i):
					p.fine.fill[i] = -1
			n += p.fine.fill.size()
	var why := {}
	var out: int = Eye.new(f,1.3).stands_out(f.torso.global_position,12,50,why)
	t.check(n > 2000 and out == 0,"flesh seen through a whole robe: %d looks, %d voxels may be drawn %s" % [out,n,why])
	await _close(d)
