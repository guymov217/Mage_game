extends Node
## The parts of the story's boss fights (docs/tech/boss_fights.md): what may hurt a boss in each part, that each part leads to
## the next with nothing but the schools his chapters have shown him, and what a blow knocks out of him and gives back.
## (Whole fights are played with real input by tests/living_bosses.gd, a probe.)
const Ground := preload("res://scripts/creatures/boss_ground.gd")
var t


func _open(id: String) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
	d.caster.show_placeholder = false
	if d.challenge:
		d.challenge.stop()
	for i in 3:
		await get_tree().physics_frame
	_hold(d.active[0])
	Ground.of(d.active[0]).clear()
	return d


## Its will is held, but the rules of its parts apply.
func _hold(a: Creature) -> void:
	a.next_attack = a.age+999.0
	a.memory.beat_at = a.age+999.0
	a.memory.feed_at = a.age+999.0


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _steps(seconds: float) -> void:
	for i in ceili(seconds*Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## The schools the rooms up to this boss's have shown him (encounters.json hints).
static func open_by(id: String) -> Array:
	var out := []
	for row: Dictionary in CreatureDirector.encounters():
		for school: String in row.get("hints",[]):
			if not school in out:
				out.append(school)
		if row.id == id:
			break
	return out


func _spec(school: String) -> SpellSpec:
	var spec := SpellSpec.new()
	spec.subject = school
	return spec


## Glass, flame, candles and the last glare, in that order, each one with schools he has.
func test_moth_mother() -> void:
	var d := await _open("moth_mother")
	var a := d.active[0]
	var m := a.memory
	var Mother := d.Boss.Mother
	var Acts := Mother.Acts
	var known := open_by("moth_mother")
	for school: String in ["water","earth","ice","air"]:
		t.check(school in known,"%s is open by her chapter" % school)
	var serial := [100]
	var throw_ := func(school: String) -> void:
		serial[0] += 1
		m.guard_until = 0.0
		d.impact(a,school,"bolt",1.0,Mother.aim(a),Vector3.RIGHT,"","lantern",serial[0])
	throw_.call("earth")
	t.eq(m.pane,0,"hot glass gives and does not crack")
	for i in 2:
		m.gutter_until = a.age+4.0
		throw_.call("earth")
		t.eq(m.pane,i+1,"one crack while it cools")
		t.check(not Mother.low(a),"one crack for one glare")
	t.eq(m.act,Acts.FLAME,"the glass is gone")
	for i in 2:
		m.gutter_until = a.age+4.0
		throw_.call("water")
		t.eq(m.stage,i+1,"water reaches the wick")
		m.gutter_until = 0.0
	t.eq(m.act,Acts.CANDLES,"an ember: the candles come down")
	t.check(a.alive,"and she lives")
	var rows: Array = Acts.cfg().candles
	t.eq(Acts.lit(a).size(),rows.size(),"all of them burn")
	m.gutter_until = a.age+4.0
	throw_.call("water")
	t.eq(m.stage,2,"while a candle burns the ember does not drown")
	# Every candle can be seen and hit from open floor near it.
	for c: Area3D in Acts.lit(a):
		var foot := Ground._flat(c.global_position)
		var places := 0
		for i in 16:
			var at := foot+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/16.0)*3.0
			if maxf(absf(at.x),absf(at.z)) > 8.5 or not d.projectiles._ray(at+Vector3.UP*0.5,at+Vector3.UP*1.4).is_empty():
				continue
			var hit: Dictionary = d.projectiles.raycast(at+Vector3.UP*1.4,c.global_position)
			places += int(hit.is_empty() or hit.get("collider") == c)
		t.check(places >= 4,"a candle at %s is hit from open floor (%d places)" % [foot.snappedf(0.1),places])
	# Fire carried to her gives one more glare, and no more.
	m.fuel = 0
	for i in int(Acts.cfg().fuel_full):
		Acts.fed(a)
	t.check(is_finite(m.blaze_at) and m.fuel == 0,"enough fire makes one glare")
	m.blaze_at = INF
	var with := ["water","earth","ice","air","water"]
	var left := rows.size()
	for c: Area3D in Acts.lit(a):
		(c.get_meta("spell_mark") as Callable).call(_spec(with[left%with.size()]),c.global_position)
		left -= 1
		t.eq(Acts.lit(a).size(),left,"%s puts a candle out" % with[(left+1)%with.size()])
		if left == 2:
			(c.get_meta("spell_mark") as Callable).call(_spec("fire"),c.global_position)
			t.eq(Acts.lit(a).size(),3,"fire lights it again")
			(c.get_meta("spell_mark") as Callable).call(_spec("water"),c.global_position)
	t.eq(m.act,Acts.LAST,"the hall is dark: she burns up what she has left")
	for round_ in int(Acts.cfg().last_times):
		_hold(a)
		Acts.burn_all(a)
		var h: Dictionary = m.orbit.h
		var post: Vector3 = Mother.shade_spot(a,h,m.screens[0])
		t.check(Ground.of(a).sheltered(h,post),"there is shade behind the great screen")
		d.wizard.f.teleport(post+Vector3.UP)
		h.tell = 0.2
		var lit := 0
		h.landed = 0
		var walk := 0.0
		var was := post
		for i in 200:
			if (m.orbit as Dictionary).is_empty() or d.finished:
				break
			await _steps(0.1)
			d.wizard.f.torso.hp = 100.0
			if h.phase == "live":
				lit += int(not Ground.of(a).sheltered(h,post))
			var now: Vector3 = Mother.shade_spot(a,h,m.screens[0]) if not m.screens.is_empty() and is_instance_valid(m.screens[0]) else was
			walk = maxf(walk,now.distance_to(was)/0.1)
			was = now
		t.check(lit > 30,"the shadow leaves the place where it began (%d tenths of a second)" % lit)
		t.check(int(h.landed) >= 2,"who stays there is burnt (%d times)" % int(h.landed))
		t.check(walk < 2.1,"and no faster than he walks (%.2f m/s)" % walk)
		t.check(Mother.low(a),"then the lamp is empty")
		t.check(a.alive,"and she is not dead before the water comes")
		throw_.call("water")
	t.check(m.stage >= 3 or not a.alive or d.finished,"the second water ends her")
	await _close(d)


## One blow to the binding in each part: the ribbon, the torn pages, the stone between the boards, and both once more.
func test_open_tome() -> void:
	var d := await _open("open_tome")
	var a := d.active[0]
	var m := a.memory
	var Tome := d.Boss.Atlas
	var Acts := Tome.Acts
	var known := open_by("open_tome")
	t.check("fire" in known and Acts.cfg().burn_with.has("fire"),"what burns its pages is open by its chapter")
	t.check(Acts.cfg().wedge_with.any(func(s: String) -> bool: return s in known),"and so is a stone")
	var serial := [500]
	var bind_ := func() -> void:
		serial[0] += 1
		a.last_spell_id = serial[0]
		a.last_part = "left_binding"
		Tome.hit(a,"earth","bolt",3.0,Tome.cover(a),"")
	m.goal = int(Acts.cfg().goal)
	bind_.call()
	t.eq(m.hits,0,"unjammed, its binding holds")
	t.check(Acts.ribbon(a),"in the first part the turning flings the ribbon out")
	Tome._jam(a)
	bind_.call()
	t.eq(Acts.act(a),Acts.PAGES,"one blow, one part")
	m.jam_until = 0.0
	await _steps(0.3)
	_hold(a)
	t.check(not Acts.ribbon(a),"now it keeps its ribbon in")
	t.eq(m.stage,0,"and reads on")
	# The torn pages lie where the floor was turned, never on the fold, and light one another.
	var g = Ground.of(a)
	for round_ in 4:
		d.wizard.f.teleport(Vector3(-4,1,-3 if round_%2 else 3))
		await _steps(0.1)
		Acts.turned(a,{"at":Vector3(0,0,a.home.z+(-6.0 if round_%2 else 6.0))})
	t.check(m.leaves.size() <= int(Acts.cfg().most) and m.leaves.size() >= 6,"the room fills, and not over (%d)" % m.leaves.size())
	for leaf: Dictionary in m.leaves:
		t.check(absf(leaf.at.z-a.home.z) >= 1.9 and absf(leaf.at.x) < 10.0 and absf(leaf.at.z) < 9.0,"a page lies on its half, not on the fold (%s)" % leaf.at.snappedf(0.1))
		t.check(Acts.taken(a,leaf.at),"nothing of his falls there")
	await _steps(1.0)
	var need := int(Acts.cfg().burn)
	for i in 40:
		if m.stage == 1:
			break
		if m.leaves.is_empty():
			Acts.turned(a,{"at":Vector3(0,0,a.home.z+6.0)})
		var one: Dictionary = m.leaves[0]
		(one.node.get_meta("spell_mark") as Callable).call(_spec("water"),one.at)
		if float(one.lit) < 0.0:
			(one.node.get_meta("spell_mark") as Callable).call(_spec("fire"),one.at)
		t.check(float(one.lit) >= 0.0,"fire burns a page")
		await _steps(float(Acts.cfg().burn_s)+0.2)
	t.check(m.stage == 1 and int(m.burnt) >= need,"enough of it has burnt: its boards hang loose (%d)" % m.burnt)
	bind_.call()
	t.eq(Acts.act(a),Acts.CLAP,"the second blow")
	m.jam_until = 0.0
	await _steps(0.3)
	for part in [Acts.CLAP,Acts.CLOSING]:
		if part == Acts.CLOSING:
			m.hits = Acts.CLOSING
			m.stage = 0
			m.wedges = 0
			m.jammed_at = -1
			if Tome.folded(a):
				m.fold.away()
				m.erase("fold")
		for i in int((Acts.cfg().wedges as Array)[part]):
			_hold(a)
			t.check(not Acts.wedge(a,["earth"],a.pos()),"while its boards are not open a stone is only a stone")
			var h: Dictionary = g.open(Ground.cfg("open_tome").clap,{"at":Vector3(-3,0,0)})
			Acts.clap(a,h)
			await _steps(0.6)
			var before: Array = d.clue.before()
			t.check(Acts.wedge(a,["fire"],a.pos()) and m.half,"fire bends the open boards")
			t.check(d.clue.before()!=before and m.wedges==i and m.stage==0 and h.phase=="tell",
				"the hint recognises progress, but one flame neither holds them nor cancels the clap")
			t.check(Acts.wedge(a,["earth"],a.pos()),"a stone does")
			t.check(m.wedges==i+1 and not m.half,"exactly one wedge and no partial hit carried forward")
			t.check(h.phase == "gone","and the clap is off")
		t.eq(m.stage,1,"they are stuck")
		if part == Acts.CLAP:
			bind_.call()
			t.eq(Acts.act(a),Acts.LAST,"the third blow")
			t.check(Acts.ribbon(a) or m.leaves.size() > int(Acts.cfg().bare),"it reads on with its ribbon flying")
	bind_.call()
	t.check(not a.alive or d.finished,"and the last blow closes it")
	await _close(d)


func test_open_tome_one_stone_or_two_distinct_spells() -> void:
	var d := await _open("open_tome")
	var a := d.active[0]
	var m := a.memory
	var Acts := d.Boss.Atlas.Acts
	m.goal = int(Acts.cfg().goal)
	m.hits = Acts.CLAP
	var g = Ground.of(a)
	# Use the normal contact dispatcher: separate pulses of a Ray have one spell ID.
	var weak := func(id: int) -> void:
		d.impact(a,"fire","beam",0.1,a.pos(),Vector3.RIGHT,"","left_binding",id)
	for i in 2:
		_hold(a)
		var h: Dictionary = g.open(Ground.cfg("open_tome").clap,{"at":Vector3(-3,0,0)})
		Acts.clap(a,h)
		t.eq(Acts.next(a).id,"boards_shut","the opening has not yet been signalled")
		t.check(not Acts.wedge(a,["fire"],a.pos()) and not m.get("half",false),"no early partial hits")
		await _steps(float(Acts.cfg().open_s)+0.1)
		var tip := Acts.next(a)
		t.check(tip.id=="boards" and tip.school=="earth" and tip.any,"the hint promises stone or another spell")
		if i==0:
			weak.call(701)
			var bent: Array = d.clue.before()
			weak.call(701)
			t.check(d.clue.before()==bent and m.get("half",false) and m.wedges==0 and h.phase=="tell",
				"a second pulse of the same Ray cannot finish the wedge")
			weak.call(702)
		else:
			weak.call(702)
			t.check(not m.half and m.wedges==1 and h.phase=="tell","a lingering pulse cannot bend fresh boards")
			t.check(Acts.wedge(a,["earth"],a.pos()),"a stone alone holds fresh boards")
		t.check(h.phase=="gone" and m.wedges==i+1 and not m.half,"one wedge cancels exactly one clap")
	await _close(d)


## Its staff stuck in the floor, and what else that takes: glass broken by its own blade, a school it does not wear, the true
## one of two.
func test_mirror_double() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	var m := a.memory
	var Prism := d.Boss.Prism
	var Acts := Prism.Acts
	var g = Ground.of(a)
	var known := open_by("mirror_double")
	t.check(known.size() > int(Acts.cfg().wears)+2,"by its chapter he has more schools than it can wear (%d)" % known.size())
	m.goal = (Acts.cfg().parts as Array).size()
	var serial := [700]
	var send := func(school: String) -> CastEvent:
		serial[0] += 1
		var ev := CastEvent.new()
		ev.spec = _spec(school)
		ev.spec.form = "bolt"
		ev.tip = d.hand()
		Prism.release(a,ev)
		d.projectiles._events[serial[0]] = ev
		a.last_spell_id = serial[0]
		a.last_part = "mantle"
		Prism.hit(a,school,"bolt",1.0,Prism.aim(a),Vector3.RIGHT,"")
		return ev
	var stick := func() -> void:
		m.cool_until = 0.0
		m.stuck_until = a.age+3.0
	var parts: Array = Acts.cfg().parts
	stick.call()
	send.call("earth")
	t.eq(m.stage,1,"stuck, any spell cracks it")
	t.eq(Acts.act(a),Acts.PANES,"and its glass goes up")
	await _steps(0.2)
	_hold(a)
	t.eq(m.panes.size(),(Acts.cfg().panes as Array).size(),"every pane stands")
	t.check(not Acts.holds(a),"its blade slides off the floor while they stand")
	Prism._crack(a,a.pos())
	t.eq(m.stage,1,"and nothing else cracks it")
	for pane: StaticBody3D in m.panes:
		t.check(pane.global_position.distance_to(Ground._flat(d.player())) > 1.2,"no pane goes up on him")
		t.check(Acts.taken(a,pane.global_position),"nothing of his falls into it")
	# His spell rings back from the glass, once, with a warning.
	var first: StaticBody3D = m.panes[0]
	(first.get_child(1).get_meta("spell_mark") as Callable).call(_spec("fire"),first.global_position+Vector3.UP)
	t.check(m.returns.size() == 1 and float(m.returns[0].due) > a.age+0.4,"a spell at the glass comes back, not at once")
	m.returns.clear()
	while not m.panes.is_empty():
		var pane: StaticBody3D = m.panes[0]
		var n: int = m.panes.size()
		Acts.cut_fell(a,{"shape":"wedge","at":pane.global_position+Vector3.RIGHT*2.0,"dir":Vector3.LEFT,"r0":0.0,"r1":3.3,"half":1.0})
		if not t.check(m.panes.size() < n,"its own cut breaks what stands in it"):
			break
	t.check(Acts.holds(a),"without them it is stuck again")
	stick.call()
	send.call("ice")
	t.eq(Acts.act(a),Acts.ECHO,"the glass is done")
	# What he sent last rings back, and is fresh again after `wears` others.
	for part in range(int(m.stage),parts.size()):
		_hold(a)
		var before: int = m.stage
		var used: Array = Acts.worn(a)
		t.eq(used.size(),int(Acts.cfg().wears),"it wears his last schools")
		stick.call()
		m.blind_until = 0.0
		send.call(used[0])
		t.eq(m.stage,before,"%s it wears, so %s comes back" % [used[0],used[0]])
		t.check(m.returns.size() > 0 and Prism.stuck(a),"and it is still stuck")
		m.returns.clear()
		var fresh: String = known.filter(func(s: String) -> bool: return not s in Acts.worn(a))[0]
		if parts[part] == Acts.TWINS:
			var h: Dictionary = g.open(Ground.cfg("mirror_double").chase,{"at":Vector3(-1,0,0),"dir":Vector3.LEFT})
			Acts.twin_cut(a,h,true)
			t.check(is_instance_valid(m.twin) and g.list.filter(func(b: Dictionary) -> bool: return b.name == "glass_sweep").size() >= 2,"two of it, two cuts")
			t.check(float(h.tell) >= float(Acts.cfg().twin_tell_s)-0.01,"and time to see both")
			(m.twin.get_meta("spell_mark") as Callable).call(_spec(fresh),m.twin.global_position)
			t.check(m.twin == null and not g.find("splinters").is_empty() and m.stage == before,"the one without a shadow bursts, and that is all")
			g.clear()
			stick.call()
		send.call(fresh)
		t.eq(m.stage,before+1,"%s it does not wear" % fresh)
	t.check(not a.alive or d.finished,"the last one breaks it")
	await _close(d)


## A year of lessons: he asks only what his pupil was taught, each from its seat, and only answers take it on.
func test_forgotten_lecturer() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	var m := a.memory
	var Lecturer := d.Boss.Lecturer
	var Acts := Lecturer.Acts
	var known := open_by("forgotten_lecturer")
	var parts: Array = Acts.cfg().parts
	m.goal = parts.size()
	var release := func(school: String, payload: String) -> CastEvent:
		var ev := CastEvent.new()
		ev.spec = _spec(school)
		ev.spec.form = "bolt"
		ev.spec.payload = payload
		ev.spec.speed_mps = 14.0
		ev.spec.radius_m = 0.11
		ev.tip = d.hand()
		ev.lock_point = Lecturer.aim(a)
		ev.aim_dir = ev.tip.direction_to(ev.lock_point)
		return ev
	# Chipped, he only starts another lesson.
	m.wear = 10.0
	m.body_losses = 10.0
	a.last_part = "mantle"
	Lecturer.hit(a,"earth",a.pos(),"")
	t.check(m.stage == 0 and a.alive,"blows alone do not end the year")
	var seen := {}
	for part in range(0,parts.size()):
		_hold(a)
		Ground.of(a).clear()
		m.move = ""
		Lecturer._lesson(a)
		var act: int = Acts.act(a)
		seen[act] = true
		t.check(m.subject in known and (m.payload == "" or m.payload in known) and (m.alternate == "" or m.alternate in known),"part %d asks what he was taught (%s %s %s)" % [act,m.subject,m.payload,m.alternate])
		t.check((m.seat as Vector3).is_finite() and a.telegraph >= Ground.walk_s(d,maxf(0.0,(m.seat as Vector3).distance_to(Ground._flat(d.player()))-0.7))+1.5,"time for the way to the seat and one spell (%.1f s)" % a.telegraph)
		if act == Acts.MEMORY:
			t.check(not Acts.wiped(a),"he shows both glyphs")
			a.age += float(Acts.cfg().show_s)+0.1
			t.check(Acts.wiped(a),"and rubs them out")
		if act == Acts.REPEAT:
			t.check(m.asked.any(func(r: Dictionary) -> bool: return r.subject == m.subject and r.payload == m.payload),"he asks again what was answered before")
		var before: int = m.stage
		var standing := d.player()
		var ev: CastEvent = release.call(m.subject,m.payload)
		if not Lecturer.seated(a,standing):
			t.check(Lecturer.judged(d,ev) == ev and m.stage == before,"who stands about is not heard")
		d.wizard.f.teleport(Vector3(m.seat.x,1.0,m.seat.z))
		await get_tree().physics_frame
		ev = release.call(m.subject,m.payload)
		t.check(Lecturer.judged(d,ev) != ev,"from the seat he is")
		if act == Acts.MEMORY:
			t.eq(m.stage,before,"half of it is not enough")
			d.wizard.f.teleport(Vector3(m.seat.x,1.0,m.seat.z))
			await get_tree().physics_frame
			Lecturer.judged(d,release.call(m.alternate,""))
		t.eq(m.stage,before+1,"part %d answered" % act)
	t.eq(seen.size(),5,"five different parts")
	await _close(d)


## Its heart is opened three times: one root, two roots, and the thorns it closes over it.
func test_pot_heart() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	var m := a.memory
	var Green := d.Boss.Green
	var Acts := Green.Acts
	var known := open_by("pot_heart")
	t.check(["telekinesis","levitation","air"].any(func(s: String) -> bool: return s in known) and "earth" in known and "fire" in known,"what tears a root, breaks the glass and burns thorns is open by its room")
	var root := func(slot: int, school: String) -> void:
		var spec := _spec(school)
		spec.form = "bolt"
		Green.root_hit(m.anchors[slot],spec,m.anchors[slot].global_position)
	var body := func(part: String, school: String) -> void:
		a.last_part = part
		Green.hit(a,school,"bolt",a.pos(),"")
	m.beat = 1
	await _steps(0.1)
	_hold(a)
	t.eq(m.heart_goal,int(Acts.cfg().goal),"three times")
	for part in 3:
		var one: int = range((m.anchors as Array).size()).filter(func(i: int) -> bool: return not i in m.spent)[0]
		if not one in m.get("loose",[]):
			root.call(one,"earth")
			t.check(m.stage == 0 and one in m.loose,"a stone does not tear a root out at once: it loosens it")
			root.call(one,"earth")   # (and the second one does)
		else:
			root.call(one,"earth")
		if int((Acts.cfg().roots as Array)[part]) > 1:
			t.eq(m.stage,0,"it drinks on through another")
			t.check(m.loose.size() in range(1,int(Acts.cfg().loosened)+2),"which it has torn half out itself (%d)" % m.loose.size())
			for slot: int in m.loose:
				t.check(not slot in m.spent,"and that is still alive")
			await _steps(0.1)
			_hold(a)
			root.call(m.loose[0],"earth")
		t.eq(m.stage,1,"part %d: it thirsts" % (part+1))
		body.call("glass_pot","earth")
		t.eq(m.stage,2,"the glass breaks")
		if part == 2:
			t.check(Acts.crowned(a),"the thorns close")
			body.call("heart","earth")
			t.check(Acts.crowned(a) and m.heart_hits == 2 and m.crown_worn == 1,"a stone does not reach it, but breaks half of them off")
			body.call("heart","fire")
			t.check(not Acts.crowned(a) and m.heart_hits == 2,"fire opens them, and is spent on it")
		body.call("heart","earth")
		if part < 2:
			t.eq(m.heart_hits,part+1,"the heart is hit")
			await _steps(float(m.reel_until)-a.age+0.2)
			_hold(a)
	t.check(m.spent.size() < (m.anchors as Array).size(),"it never runs out of roots before he does")
	t.check(not a.alive or d.finished,"the third time it breaks")
	await _close(d)


## Starved, weighed down, one of two, and fed until it bursts: each with schools he has by its room.
func test_devouring_cloud() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	var m := a.memory
	var Storm := d.Boss.Storm
	var Acts := Storm.Acts
	var known := open_by("devouring_cloud")
	for school: String in ["water","fire","earth","ice"]:
		t.check(school in known,"%s is open by its room" % school)
	var serial := [700]
	var send := func(c: Creature, school: String, payload := "") -> void:
		serial[0] += 1
		d.impact(c,school,"bolt",1.0,c.pos(),Vector3.RIGHT,payload,"vortex",serial[0])
	var settle := func() -> void:
		await _steps(float(d.active[0].memory.recover_until)-d.active[0].age+0.2)
		for c: Creature in d.active:
			_hold(c)
			Ground.of(c).clear()
	m.beat = 1
	await _steps(0.1)
	_hold(a)
	t.eq(m.break_goal,int(Acts.cfg().goal),"four times")
	var wall: Dictionary
	for i in int(Acts.cfg().bursts[Acts.EYE]):
		t.eq(m.breaks,0,"it is not broken yet")
		Storm._open(a)
		await _steps(0.1)
		wall = Ground.of(a).find("hail_wall")
		d.wizard.f.teleport(wall.at+Vector3.UP)
		send.call(a,"fire","water")
		_hold(a)
	t.eq(m.breaks,1,"steam from the calm breaks it")
	await settle.call()
	send.call(a,"fire")
	t.check(m.belly.is_empty(),"fire has no weight")
	var high := a.pos().y
	for i in int(Acts.cfg().need):
		t.check(not m.hungry,"still too high")
		send.call(a,["earth","water"][i%2])
	t.check(m.hungry and Acts.sunk(a),"what it has swallowed drags it down")
	await _steps(2.4)
	_hold(a)
	t.check(a.pos().y < high-1.1,"to where he reaches it (%.1f to %.1f)" % [high,a.pos().y])
	send.call(a,"earth")
	t.eq(m.breaks,1,"a stone does not burst it")
	send.call(a,"fire")
	t.check(m.breaks == 1 and not m.hungry and m.belly.size() == int(Acts.cfg().keep),"fire does, and half of it spills")
	for i in int(Acts.cfg().need)-int(Acts.cfg().keep):
		send.call(a,"earth")
	send.call(a,"fire")
	t.eq(m.breaks,2,"the second time it breaks")
	t.eq(d.active.size(),2,"there are two of it")
	await settle.call()
	var one: Creature = d.active[0]
	var two: Creature = d.active[1]
	send.call(one,"earth")
	t.check(two.memory.hungry and not one.memory.hungry,"one eats, the other gapes")
	send.call(two,"earth")
	t.eq(d.active.size(),2,"it takes what the first has just eaten")
	send.call(two,"fire")
	for i in int(Acts.cfg().bursts[Acts.TWINS])-1:
		t.eq(d.active.filter(func(c: Creature) -> bool: return c.alive).size(),2,"anything else bursts it, and both close up again")
		send.call(two,"earth")
		t.check(one.memory.hungry,"now the other gapes")
		send.call(one,"fire")
	await _steps(0.1)
	var left: Array = d.active.filter(func(c: Creature) -> bool: return c.alive)
	t.eq(left.size(),1,"until one of them breaks, and one is left")
	a = left[0]
	m = a.memory
	t.eq(m.breaks,3,"for its last part")
	await settle.call()
	Storm._open(a)
	await _steps(0.1)
	wall = Ground.of(a).find("hail_wall")
	t.check(not wall.is_empty(),"it draws in its own hail")
	d.wizard.f.teleport(wall.at+Vector3(float(wall.r1)-1.0,1.0,0.0))
	send.call(a,"earth")
	t.eq(m.belly.size(),0,"from outside the hail takes it")
	d.wizard.f.teleport(wall.at+Vector3.UP)
	for i in int(Acts.cfg().gorge):
		t.check(a.alive and not d.finished,"it eats on")
		send.call(a,["earth","fire","ice"][i%3])
	t.check(not a.alive or d.finished,"until it bursts")
	await _close(d)


## What a blow knocks out of him lies where he can walk to it, only he can lift it, and it never gives more than it took.
func test_lumps() -> void:
	var d := await _open("moth_mother")
	var g = Ground.of(d.active[0])
	var lumps = g.lumps
	var f: Fighter = d.wizard.f
	var spots := [Vector3(-9.0,1,8.5),Vector3(-9.2,1,-8.6),Vector3(0,1,0),Vector3(8.8,1,-7.0)]
	d.active[0].memory.taken = func(p: Vector3) -> bool: return p.x > 0.0 and p.z > -0.5
	var total := 0
	for spot: Vector3 in spots:
		f.teleport(spot)
		await _steps(0.3)
		for i in 5:
			lumps.owner_f = f
			lumps._open = {f.torso:{"hp":20.0,"cells":[],"tints":[]}}
			lumps._throw()
			lumps._open = {}
			var lump: Dictionary = lumps.list.back()
			var from := Ground._flat(f.torso.global_position)
			var at: Vector3 = lump.at
			total += 1
			t.check(at == from or lumps._free(f.torso.global_position,at),"it lies on free floor (%s)" % at.snappedf(0.1))
			t.check(at == from or not d.active[0].memory.taken.call(at),"never in what the boss has taken")
			t.check(absf(at.x) < 9.8 and absf(at.z) < 9.8,"inside the hall")
	t.eq(total,20,"every throw left one")
	lumps.list.clear()
	d.active[0].memory.erase("taken")
	f.teleport(Vector3(-3,1,0))
	await _steps(0.4)
	for part: VoxelPart in f.parts:
		lumps._hp[part] = part.hp
	var full: float = f.torso.hp
	g.open({"name":"t","shape":"disc","tell":0.6,"active":0.2,"r1":1.2,"J":20.0,"school":"nature","push":"none"},{"at":Vector3(-3,0,0)})
	await _steps(1.4)
	var low: float = f.torso.hp
	t.check(low < full and lumps.list.size() == 1,"the blow took something and it lies there (%.0f of %.0f, %s, fetched %d)" % [low,full,lumps.list.map(func(q): return [q.phase,q.hp,q.at]),lumps.fetched])
	if not lumps.list.is_empty():
		var lump: Dictionary = lumps.list[0]
		var other := Vector3(lump.at)
		t.check(lumps.owner_f == f,"it is his alone")
		f.teleport(other+Vector3.UP)
		await _steps(0.2)
		t.check(f.torso.hp > low and f.torso.hp <= full,"he has most of it back, and not more than he lost (%.0f)" % f.torso.hp)
		t.eq(lumps.fetched,1,"once")
	await _close(d)


## The whale never looks: a lid, a wall, ice in the flood and ice on its round each stop it, and only then does a blow count.
func test_ink_whale() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	var m := a.memory
	var Whale := d.Boss.Whale
	var Acts := Whale.Acts
	var known := open_by("ink_whale")
	for school: String in ["ice","earth"]:
		t.check(school in known,"%s is open by its room" % school)
	var strike := func(what: String) -> void:
		var before: int = m.hits
		a.memory.dazed_until = 0.0
		Whale.hit(a,"earth","",a.pos()+Vector3.UP*0.5)
		t.eq(m.hits,before,"awake it cannot be hurt")
		a.memory.dazed_until = a.age+4.0
		a.last_part = "whale"
		Whale.hit(a,"earth","",a.pos()+Vector3.UP*0.5)
		Whale.hit(a,"earth","",a.pos()+Vector3.UP*0.5)
		t.eq(m.hits,before+1,what)
		m.up_until = 0.0
		m.dazed_until = 0.0
		await _steps(0.9)
		_hold(a)
		for i in 60*6:
			await get_tree().physics_frame
			if m.mode == "swim":
				break
	m.beat = 1
	await _steps(0.1)
	_hold(a)
	t.eq(m.goal,Acts.cfg().parts.size(),"as many blows as its parts say")
	for i in [1,2]:
		m.pools.erase(m.all_pools[i])
		m.mouths[m.all_pools[i]].seal = "ice"
	Whale._ram_up(a,{"at":Ground._flat(m.all_pools[1].global_position)})
	for i in 60*8:
		await get_tree().physics_frame
		if Whale.dazed(a):
			break
	t.check(Whale.dazed(a),"his lid")
	await strike.call("once for the lid")
	await _steps(0.1)
	t.eq(m.pools.size(),m.all_pools.size(),"its lids have burst")
	for i in 2:
		t.eq(Acts.act(a),Acts.LEAP,"it leaps")
		m.current = m.all_pools[0]
		a.set_pose(Transform3D(a.torso.global_basis,Whale._point(m.current,Whale.BELOW)))
		var from: Vector3 = Ground._flat(m.current.global_position)
		var h := {"at":from,"dir":Vector3.LEFT,"tell":1.0,"age":0.9,"lock":0.5}
		m.mark = from+Vector3.LEFT*4.0
		if i == 0:
			Acts._aim(a,h)
			t.check(not h.rams,"with the open hall behind him it goes over and in again")
		h = {"at":from,"dir":Vector3.RIGHT,"tell":1.0,"age":0.9,"lock":0.5}
		m.mark = from+Vector3.RIGHT*8.0
		Acts._aim(a,h)
		t.check(h.rams,"with a wall behind him it hits that")
		Acts._jump(a,h)
		await _steps(float(Acts.cfg().leap_s)+0.3)
		t.check(Acts.helpless(a),"and lies there")
		await strike.call("once for the wall")
	await _steps(0.1)
	for i in 2:
		t.eq(Acts.act(a),Acts.FLOOD,"the hall floods")
		t.check(m.flooded and is_instance_valid(m.sea),"with ink")
		if i == 0:
			var n: int = m.islands.size()
			Acts._ram(a,{"at":m.islands[0].at})
			t.eq(m.islands.size(),n-1,"an island breaks and does it no harm")
			t.check(not Acts.helpless(a),"not in the least")
			t.check(not Acts.dry(a,Vector3(7.0,0.0,0.0)),"there is ink out there")
		var spec := SpellSpec.new()
		spec.subject = "ice"
		spec.form = "bolt"
		(m.sea.get_meta("spell_mark") as Callable).call(spec,Vector3(4.0,0.0,0.0))
		t.check(Acts.dry(a,Vector3(4.0,0.0,0.0)),"his ice is a place to stand")
		Acts._ram(a,{"at":Vector3(4.0,0.0,0.0)})
		await _steps(1.6)
		t.check(Acts.helpless(a) and m.ices.is_empty() and a.pos().y > 3.0,"and stops it, and it lies on the stone")
		await strike.call("once for the ice")
	await _steps(0.1)
	t.eq(Acts.act(a),Acts.CIRCLE,"it goes round the last island")
	t.eq(m.islands.size(),1,"there is only one")
	a.memory.beat_at = a.age+999.0
	for i in int(Acts.cfg().crashes):
		t.check(not Acts.helpless(a),"it swims on")
		var way: float = m.way
		Acts.freeze(a,Acts.ring_at(a,m.ring+m.way*0.9))
		for j in 60*6:
			await get_tree().physics_frame
			if m.ices.is_empty():
				break
		if i == 0:
			t.eq(m.way,-way,"ice in its way turns it round")
	await _steps(1.6)
	t.check(Acts.helpless(a),"and in the end throws it out")
	a.last_part = "whale"
	m.hits = m.goal-1
	Whale.hit(a,"earth","",a.pos()+Vector3.UP*0.5)
	t.check(not a.alive,"for the last time")
	await _close(d)


func test_tab_points_at_the_current_seat_and_one_answer_at_a_time() -> void:
	var d := await _open("forgotten_lecturer")
	var view := d.Presentation.new()
	view.d = d
	d.set_meta(&"story_beat", d.Boss.Lecturer.STORY_BEAT)
	var a := d.active[0]
	var m := a.memory
	var acts := d.Boss.Lecturer.Acts
	m.stage = (acts.cfg().parts as Array).find_custom(func(id): return int(id) == acts.MEMORY)
	t.eq(acts.act(a),acts.MEMORY,"the test reached MEMORY")
	m.move = "lesson"
	m.phase = "examination"
	m.subject = "fire"
	m.alternate = "ice"
	m.lesson = "fire"
	m.claimed = []
	m.seat = Ground._flat(d.player()) + Vector3.RIGHT * 7.0
	a.telegraph = 1.0
	t.check(view.Advice.current(d).is_empty(), "no help until asked")
	d.guide.asking = true
	t.check(not view._shown().has("school") and view._focus().distance_to(m.seat) < 0.1, "find the chalk before giving an answer")
	m.seat = Ground._flat(d.player())
	var first: Dictionary = view._shown()
	t.check(first.get("school") == "fire" and not first.has("combo"), "memory asks for a single glyph")
	m.claimed = ["fire"]
	m.lesson = "ice"
	m.seat += Vector3.RIGHT * 6.0
	t.check(not view._shown().has("school") and view._focus().distance_to(m.seat) < 0.1, "second seat before the second answer")
	m.seat = Ground._flat(d.player())
	t.eq(view._shown().get("school"),"ice","never repeat the accepted answer")
	m.stage = (acts.cfg().parts as Array).find_custom(func(id): return int(id) == acts.REPEAT)
	t.eq(acts.act(a),acts.REPEAT,"the test reached REPEAT")
	m.phase = "seminar"
	m.payload = "air"
	m.claimed = []
	var both: Dictionary = view._shown()
	t.check(both.get("combo",false) and both.get("school") == "fire" and both.get("payload") == "air", "only a real seminar asks for a combination")
	m.pause_until = a.age + 1.0
	t.check(not view._shown().has("school"), "wait while the board is paused")
	view.free()
	await _close(d)


func test_tab_tracks_the_cooling_lamp_and_a_lit_candle() -> void:
	var d := await _open("moth_mother")
	var view := d.Presentation.new()
	view.d = d
	d.set_meta(&"story_beat", 5)
	d.guide.asking = true
	var a := d.active[0]
	var m := a.memory
	var acts := d.Boss.Mother.Acts
	m.guard_until = 0.0
	m.gutter_until = 0.0
	t.check(not view._shown().has("school"), "no stone against hot glass")
	m.gutter_until = a.age + 2.0
	t.eq(view._shown().get("school"),"earth","the glass can crack now")
	m.act = acts.FLAME
	t.eq(view._shown().get("school"),"water","the glass has gone")
	m.act = acts.CANDLES
	var wick := Area3D.new()
	d.yard.add_child(wick)
	wick.global_position = a.pos() + Vector3.RIGHT * 3.0
	wick.set_meta("lit",true)
	m.candles = [wick]
	t.check(view._shown().get("school") == "water" and view._focus() == wick.global_position, "the last burning wick")
	wick.set_meta("lit",false)
	t.check(not view._shown().has("school"), "no shot at the dead wick")
	m.hard = true
	t.check(view.Advice.current(d).is_empty(), "Master keeps its own lesson")
	view.free()
	await _close(d)


func test_tab_never_recommends_the_colour_the_mirror_is_wearing() -> void:
	var d := await _open("mirror_double")
	var view := d.Presentation.new()
	view.d = d
	d.set_meta(&"story_beat", 6)
	d.guide.asking = true
	var a := d.active[0]
	var m := a.memory
	var acts := d.Boss.Prism.Acts
	m.stage = (acts.cfg().parts as Array).find_custom(func(id): return int(id) == acts.ECHO)
	t.eq(acts.act(a),acts.ECHO,"the test reached ECHO")
	m.stuck_until = a.age + 1.0
	m.order = 1
	m.recent = [{"id":1,"school":"fire","failed":false}]
	d.caster.symbols = [d.glyph("fire"),d.glyph("water")]
	t.eq(acts.worn(a),["fire"],"the mirror remembers the strike")
	t.check(acts.wears(a) and d.Boss.Prism.stuck(a),"the echo can reflect a worn colour")
	t.eq(view.Advice.current(d).get("plan",{}).get("school"),"water","prefer an unworn colour before drawing the page")
	t.eq(view._shown().get("school"),"water","the colours are read from the actual last spells")
	m.stuck_until = -1.0
	t.check(not view._shown().has("school"), "step clear until the staff sticks")
	d.activity = "expert"
	t.check(view.Advice.current(d).is_empty(), "the story clue is not an expert hint")
	view.free()
	await _close(d)
