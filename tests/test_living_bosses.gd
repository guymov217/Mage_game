extends Node
## The story's bosses move the fight (docs/bestiary/living_bosses.md): the ground's shapes and blows, what opens each boss and
## from where, and how each one falls. The fights themselves are played with real input by tests/living_bosses.gd (a probe).
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Ending := preload("res://scripts/creatures/trial_ending.gd")
const BOSSES := ["pot_heart","devouring_cloud","open_tome","ink_whale","moth_mother","mirror_double","forgotten_lecturer"]
var t


func _open(id: String) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
	d.caster.show_placeholder = false
	if d.challenge:
		d.challenge.stop()
	for i in 3:
		await get_tree().physics_frame
	d.active[0].next_attack = INF       # (its will is held: the test opens what it needs)
	Ground.of(d.active[0]).clear()
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _steps(seconds: float) -> void:
	for i in ceili(seconds*Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Every boss has its numbers, every blow of its score is a blow, and every tell leaves a walking man his way out.
func test_data() -> void:
	var rules: Dictionary = Ground.cfg("rules")
	for id: String in BOSSES:
		var row: Dictionary = Ground.cfg(id)
		t.check(Ground.cfg("death").has(id) and Ground.cfg("life").has(id),"%s has a life and a death of its own" % id)
		for phase: Array in row.score:
			for name_: String in phase:
				var own: Dictionary = row.get("acts",{})   # (blows that belong to one part of the fight)
				if not t.check(row.has(name_) or own.has(name_),"%s: %s is a blow" % [id,name_]):
					continue
				var h: Dictionary = row.get(name_,own.get(name_))
				t.check(float(h.tell) >= float(rules.tell_floor_s),"%s.%s is told in time" % [id,name_])
				if float(h.get("lock",0.0)) > 0.0:
					var out := float(h.half if h.shape == "lane" else h.r1)+float(rules.body_m)
					t.check(out/float(h.lock) <= float(rules.walk_mps),"%s.%s: a walk leaves it after its aim stops (%.2f m/s)" % [id,name_,out/float(h.lock)])


func test_shapes() -> void:
	var lane := {"shape":"lane","at":Vector3.ZERO,"dir":Vector3.RIGHT,"r0":1.0,"r1":6.0,"half":0.5,"phase":"tell","tell":1.0,"age":0.0,"spin":0.0}
	t.check(Ground.inside(lane,Vector3(3,1,0.4)) and not Ground.inside(lane,Vector3(3,1,0.7)) and not Ground.inside(lane,Vector3(0.5,1,0)),"a lane")
	var ring := {"shape":"ring","at":Vector3.ZERO,"dir":Vector3.RIGHT,"r0":2.0,"r1":5.0}
	t.check(Ground.inside(ring,Vector3(0,0,3)) and not Ground.inside(ring,Vector3(0,0,1)) and not Ground.inside(ring,Vector3(0,0,6)),"a ring is safe inside and outside")
	var wedge := {"shape":"wedge","at":Vector3.ZERO,"dir":Vector3.RIGHT,"r0":0.0,"r1":4.0,"half":0.6}
	t.check(Ground.inside(wedge,Vector3(3,0,0)) and not Ground.inside(wedge,Vector3(-3,0,0)) and not Ground.inside(wedge,Vector3(5,0,0)),"a wedge")
	var arm := lane.duplicate()
	arm.merge({"shape":"arm","phase":"live","spin":1.0},true)
	t.check(not Ground.inside(arm,Vector3(0,0,-3)) and Ground.inside(arm,Vector3(0,0,-3),0.1,PI*0.5),"an arm comes round")


## A danger that stays under him hits him once through the hit queue, not again within the mercy, and never while he lies.
func test_blow_and_mercy() -> void:
	var d := await _open("pot_heart")
	var g = Ground.of(d.active[0])
	var blows := [0]
	g.struck.connect(func(_h: Dictionary, _landed: bool) -> void: blows[0] += 1)
	var row := {"name":"t","shape":"disc","tell":0.7,"active":0.3,"r1":1.0,"J":6.0,"school":"nature"}
	var here := Ground._flat(d.player())
	g.open(row,{"at":here})
	g.open(row,{"at":here})
	await _steps(0.5)
	t.eq(blows[0],0,"nothing strikes before its tell is over")
	await _steps(0.6)
	t.eq(blows[0],1,"two dangers in one place are one blow")
	await _steps(0.8)
	t.eq(g.list.size(),0,"and the floor is whole again")
	g.open(row,{"at":here+Vector3.BACK*3.0})
	await _steps(1.2)
	t.eq(blows[0],1,"he who is beside it is not touched")
	await _close(d)


## A ward that a blow will break runs out while the blow is still being announced, and only then.
func test_a_ward_shows_that_it_will_not_hold() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	a.next_attack = a.age+99.0
	a.memory.beat_at = a.age+99.0
	var g = Ground.of(a)
	g.clear()
	var whole := Tuning.f("defense.ward_durability")
	d.guard_button = MOUSE_BUTTON_RIGHT
	await _steps(0.2)
	t.check(d.warded(),"he holds a ward")
	var row := {"name":"t","shape":"disc","tell":1.5,"active":0.2,"r1":1.5,"J":0.0,"school":"ice"}
	g.open(row,{"at":Ground._flat(d.player())})
	await _steps(1.0)
	t.eq(d.ward_strength,whole,"a common blow lets it be")
	await _steps(1.2)
	row.ward_k = 2.0
	g.open(row,{"at":Ground._flat(d.player())})
	await _steps(0.5)
	t.check(d.ward_strength < whole*0.75,"it is seen to run out a second before the blow (%.2f)" % (d.ward_strength/whole))
	await _steps(0.9)
	t.check(d.ward_strength <= whole*(float(Ground.cfg("rules").ward_left)+0.05),"and is nearly gone when it falls")
	await _steps(1.2)
	d.ward_strength = whole
	d.broken_until = 0.0
	row.J = 8.0
	var sound: float = d.wizard.f.torso.hp
	g.open(row,{"at":Ground._flat(d.player())+Ground._flat(d.aim())})   # (from the front: he holds it that way)
	await _steps(1.9)
	t.check(d.ward_strength <= 0.0 or d.clock < d.broken_until,"the blow breaks it")
	t.check(d.wizard.f.torso.hp < sound,"and he is hurt behind it (%.1f, then %.1f)" % [sound,d.wizard.f.torso.hp])
	d.guard_button = 0
	await _close(d)


## A dash can carry him into the bound of the hall. He is given back, and the bound is solid to him again.
func test_nobody_stays_in_the_wall() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	a.next_attack = a.age+99.0
	a.memory.beat_at = a.age+99.0
	var bound = d.yard.ward
	for corner in [Vector3(-1.0,1.0,bound.z0-0.15),Vector3(bound.x1+0.1,1.0,bound.z1+0.1)]:
		d.wizard.f.teleport(corner)
		await _steps(1.5)
		var p: Vector3 = d.player()
		t.check(p.x > bound.x0 and p.x < bound.x1 and p.z > bound.z0 and p.z < bound.z1,"he is back in the hall from %s (%s)" % [corner,p])
		t.check(not bound in d.wizard.f.torso.get_collision_exceptions(),"and the wall holds him again (%s)" % [d.wizard.f.parts.map(func(q): return q.global_position.snappedf(0.01))])
	await _close(d)


## A hard hit just after the wall let him go used to send him hundreds
## of metres away before the inward shove could catch up.
func test_pot_wall_catches_outward_speed_without_stopping_a_slide() -> void:
	var d := await _open("pot_heart")
	var g = Ground.of(d.active[0])
	var f: Fighter = d.wizard.f
	var wall = d.yard.ward
	var slide := Vector3(-2.0,1.25,1.5)
	f.torso.linear_velocity = slide
	g._off_the_wall(0.0)
	t.eq(f.torso.linear_velocity,slide,"inside the room the ward does not change movement")
	f.teleport(Vector3(wall.x0-0.1,1.0,0.0))
	f.torso.linear_velocity = slide
	g._off_the_wall(0.0)
	t.check(wall in f.torso.get_collision_exceptions(),"the chest has entered the wall")
	t.eq(f.torso.linear_velocity,Vector3(0.0,slide.y,slide.z),"the wall preserves jumping and sliding")
	# Apply a real impulse after the collision exception is already in
	# force. Observe the live physics body throughout the recovery.
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			part.apply_central_impulse(Vector3.LEFT*135.0*part.mass)
	var farthest := 0.0
	for i in 2*Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		farthest = maxf(farthest,wall.x0-d.player().x)
	t.check(farthest < 3.0,"outward travel is arrested within a step (%.2f m)" % farthest)
	t.check(d.player().x > wall.x0 and d.player().x < wall.x1 and not wall in f.torso.get_collision_exceptions(),
		"back in the greenhouse with the ward solid again")
	await _close(d)


## A cut spine or a broken leg is felt to the end of a story fight, and does not leave him crawling. In a Master's trial it does.
func test_he_limps_and_does_not_crawl() -> void:
	for level in ["normal","hard"]:
		var d := await _open("pot_heart")
		var a := d.active[0]
		a.next_attack = a.age+99.0
		a.memory.beat_at = a.age+99.0
		Ground.of(a)
		d.difficulty = level
		var f: Fighter = d.wizard.f
		f.by_name.thighL.fracture = 2
		f.by_name.thighL.fractured = true
		await _steps(0.1)
		var left: float = f.leg_func("L")
		f.cord_legs = 0.0
		await _steps(0.1)
		if level == "hard":
			t.check(left < 0.1 and f.leg_func("R") < 0.1,"the Master's trials spare him nothing")
		else:
			t.check(left > 0.5 and left < 0.9,"a broken leg is a cracked one: he limps (%.2f)" % left)
			t.eq(f.leg_func("R"),float(Ground.cfg("rules").cord_least),"a cut spine leaves him slower")
			t.check(f.can_stand(),"and he stands")
		await _close(d)


## A danger under his feet that he does not see, because he looks up, warns him at the edge of his picture; one he sees does not.
func test_a_danger_out_of_his_picture() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	a.next_attack = a.age+99.0
	a.memory.beat_at = a.age+99.0
	var g = Ground.of(a)
	g.clear()
	var h: Dictionary = g.open({"name":"t","shape":"disc","tell":2.0,"active":0.2,"r1":1.5,"J":1.0,"school":"ice","look":"ink"},{"at":Ground._flat(d.player())})
	var cam = d.yard.magister
	cam.pitch = deg_to_rad(-12.0)
	await _steps(0.2)
	t.check(g.in_picture(h) and not g.unseen(h),"he looks down: he sees it")
	cam.pitch = deg_to_rad(30.0)
	await _steps(0.2)
	t.check(not g.in_picture(h),"he looks up: it is out of his picture")
	t.check(not g.unseen(h),"and far from striking")
	await _steps(0.8)
	t.check(g.unseen(h),"nearer to the blow the edge warns him")
	d.wizard.f.teleport(d.player()+Vector3(-4.0,0.0,0.0) if d.player().x > 0.0 else d.player()+Vector3(4.0,0.0,0.0))
	await _steps(0.2)
	t.check(not g.unseen(h),"but not when he does not stand in it")
	await _close(d)


## The tree hides its jar behind its trunk from where he stands, and a root torn out once is dead.
func test_pot_heart() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	var m := a.memory
	var Green := d.Boss.Green
	Green._lift(a,0)
	t.check(m.stage == 1 and not is_finite(float(m.guard_at)),"a root is out, and the first time it turns nothing away")
	m.stage = 0
	m.heart_hits = 1   # (from the first blow on its heart on it hides it)
	m.torn = 1
	Green._lift(a,0)
	t.eq(m.stage,1,"a root is out")
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	await _steps(2.3)
	var jar: Vector3 = Ground._flat(a.part_target("glass_pot")-m.crown)
	var him: Vector3 = Ground._flat(d.player()-m.crown)
	t.check(rad_to_deg(jar.angle_to(him)) > 100.0,"the jar went behind the trunk (%d deg round)" % roundi(rad_to_deg(jar.angle_to(him))))
	var yaw: float = a.torso.global_rotation.y
	d.wizard.f.teleport(m.crown+Vector3.BACK*6.0)
	await _steps(1.0)
	t.check(absf(angle_difference(yaw,a.torso.global_rotation.y)) < 0.15,"and stays there for a while, wherever he goes")
	Green._wither(a,0)
	m.stage = 0
	Green._lift(a,0)
	t.eq(m.stage,0,"a dead root does not come out again")
	Green._lift(a,3)
	t.eq(m.stage,1,"another one does")
	await _close(d)


## Steam reaches the storm's heart only from the calm under it.
func test_devouring_cloud() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	var m := a.memory
	m.plain = true   # (one steam, one break: the parts of the fight are in test_boss_acts.gd)
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	d.Boss.Storm._open(a)
	var wall: Dictionary = Ground.of(a).find("hail_wall")
	t.check(m.hungry and not wall.is_empty(),"the open eye stands in a wall of hail")
	if wall.is_empty():
		await _close(d)
		return
	d.wizard.f.teleport(wall.at+Vector3.LEFT*6.0+Vector3.UP)
	await get_tree().physics_frame
	d.impact(a,"fire","bolt",1.0,a.pos(),Vector3.RIGHT,"water","vortex",901)
	t.eq(m.breaks,0,"from outside the hail takes it")
	d.wizard.f.teleport(wall.at+Vector3.LEFT*1.0+Vector3.UP)
	await get_tree().physics_frame
	d.impact(a,"fire","bolt",1.0,a.pos(),Vector3.RIGHT,"water","vortex",902)
	t.eq(m.breaks,1,"from the calm it breaks the storm")
	await _close(d)


## The ribbon can be burnt only after a page has turned.
func test_open_tome() -> void:
	var d := await _open("open_tome")
	var a := d.active[0]
	var m := a.memory
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	m.ribbon_until = a.age
	await _steps(0.1)
	t.check(not d.Boss.Atlas.ribbon_out(a),"the ribbon is drawn in")
	d.impact(a,"fire","bolt",1.0,d.Boss.Atlas.ribbon(a),Vector3.RIGHT,"","bookmark",911)
	t.check(m.burn_until <= 0.0,"fire finds nothing to burn")
	m.beat = 0
	m.beat_at = a.age
	await _steps(0.1)
	var turn: Dictionary = Ground.of(a).find("page_turn")
	t.check(not turn.is_empty() and Ground.inside(turn,d.player()),"it turns the page he stands on")
	m.beat_at = a.age+99.0
	await _steps(float(turn.get("tell",1.0))+0.3)
	t.check(d.Boss.Atlas.ribbon_out(a),"and that throws the ribbon out")
	d.impact(a,"fire","bolt",1.0,d.Boss.Atlas.ribbon(a),Vector3.RIGHT,"","bookmark",912)
	t.check(m.burn_until > 0.0,"now it burns")
	await _close(d)


## The whale is helpless only after it has rammed a lid he sealed.
func test_ink_whale() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	var m := a.memory
	var Whale := d.Boss.Whale
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	var lid: Area3D = m.all_pools[1]
	m.pools.erase(lid)
	m.mouths[lid].seal = "ice"
	Whale._ram_up(a,{"at":Vector3(-7.0,0.0,6.0)})
	t.check(m.daze_at < 0.0,"bare stone does not hurt it")
	Whale._ram_up(a,{"at":Ground._flat(lid.global_position)})
	t.check(m.daze_at > 0.0,"his own lid does")
	for i in 60*8:
		await get_tree().physics_frame
		if Whale.dazed(a):
			break
	t.check(Whale.dazed(a) and m.mode == "breach","and it is thrown out of an open pool")
	await _close(d)


## The glare stops at whatever stands in it, and water reaches the wick only after it.
func test_moth_mother() -> void:
	var d := await _open("moth_mother")
	var a := d.active[0]
	var m := a.memory
	var Mother := d.Boss.Mother
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	await _steps(0.2)
	t.eq(m.screens.size(),int(Ground.cfg("moth_mother").screens[0]),"her moths have spun their screens")
	m.act = Mother.Acts.FLAME
	m.stage = 0
	m.guard_until = 0.0
	Mother._douse(a,false,a.pos())
	t.eq(m.stage,0,"a full flame boils water off")
	var g = Ground.of(a)
	var h: Dictionary = g.open(Ground.cfg("moth_mother").glare,{"at":Ground._flat(a.pos())})
	var screen: Node3D = m.screens[0]
	t.check(g.sheltered(h,Mother.shade_spot(a,h,screen)),"there is shade behind a screen")
	var lit := Ground._flat(a.pos())+Ground._flat(screen.global_position-a.pos()).rotated(Vector3.UP,0.0)*0.5
	t.check(not g.sheltered(h,lit),"and none before it")
	m.act = Mother.Acts.GLASS
	Mother._spent(a,h)
	m.act = Mother.Acts.FLAME
	t.check(m.gutter_until-a.age <= float(Ground.cfg("moth_mother").caught_s)+0.01,"caught in the open, he sees the flame only dip")
	Mother._douse(a,false,a.pos())
	t.eq(m.stage,1,"after the glare the water goes in")
	await _close(d)


## The screen that saves him burns at the first instant of the flash; the rest of the flash must not reach him through it.
func test_a_burnt_screen_spares_him_the_whole_glare() -> void:
	var d := await _open("moth_mother")
	var a := d.active[0]
	var m := a.memory
	var Mother := d.Boss.Mother
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	await _steps(0.2)
	var g = Ground.of(a)
	var hurt := [0]
	g.struck.connect(func(b: Dictionary, _landed: bool) -> void: hurt[0] += int(b.name == "lamp_glare"))
	for sheltered in [true,false]:
		var screen: Node3D = m.screens[0]
		var h: Dictionary = g.open(Ground.cfg("moth_mother").glare,{"at":Ground._flat(a.pos())})
		h.when = func(b: Dictionary) -> void: Mother._spent(a,b)
		h.tell = 0.3
		var spot := Mother.shade_spot(a,h,screen) if sheltered else Ground._flat(a.pos())+Vector3.LEFT*1.5
		hurt[0] = 0
		d.wizard.f.teleport(spot+Vector3.UP)
		t.eq(g.sheltered(h,spot),sheltered,"his place is what the test says")
		h.spared = false
		await _steps(0.3+float(h.active)+0.2)
		t.eq(hurt[0],0 if sheltered else 1,"spared for the whole flash" if sheltered else "caught in the open")
		t.eq(m.screens.has(screen),not sheltered,"the screen that saved him is gone, no other")
	await _close(d)


## After its last cut the double is stuck, and then any direct spell cracks it.
func test_mirror_double() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	var m := a.memory
	a.next_attack = a.age+99.0
	m.beat_at = a.age+99.0
	m.cool_until = 0.0
	m.cuts = 1
	m.next_cut = a.age
	await _steps(0.1)
	var cut: Dictionary = Ground.of(a).find("glass_sweep")
	t.check(not cut.is_empty() and Ground.inside(cut,d.player()) or Ground._flat(d.player()).distance_to(cut.at) > float(cut.r1),"the sweep is cut at him")
	t.check(not d.Boss.Prism.stuck(a),"it is not stuck yet")
	var away: Vector3 = Ground._flat(cut.at)+(cut.dir as Vector3)*(float(cut.r1)+1.2)+Vector3.UP
	if Ground._flat(away).length() > 9.0:
		away = Ground._flat(cut.at)-(cut.dir as Vector3)*2.0+Vector3.UP
	d.wizard.f.teleport(Ground._flat(cut.at)+(cut.dir as Vector3)*1.5+Vector3.UP)
	var taken: Dictionary = cut.duplicate()
	(cut.when as Callable).call(taken)
	t.check(not d.Boss.Prism.stuck(a),"a cut that lands in him does not hold it")
	d.wizard.f.teleport(away)
	await _steps(float(cut.tell)+0.1)
	t.check(d.Boss.Prism.stuck(a),"the last cut holds its staff")
	var before := int(m.stage)
	d.impact(a,"earth","bolt",1.0,a.pos(),Vector3.RIGHT,"","mantle",921)
	t.eq(int(m.stage),before+1,"and a plain spell cracks it")
	await _close(d)


## Every lesson has its seat.
func test_forgotten_lecturer() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	var m := a.memory
	var Lecturer := d.Boss.Lecturer
	a.next_attack = a.age+99.0
	Lecturer._lesson(a)
	t.check((m.seat as Vector3).is_finite() and not Ground.of(a).find("ruler").is_empty(),"a lesson rings a seat")
	var row: Dictionary = Ground.cfg("forgotten_lecturer")
	t.check(m.seat.distance_to(Ground._flat(d.player())) > 1.5,"away from where he stands")
	t.check(not Lecturer.seated(a,d.player()) and Lecturer.seated(a,m.seat),"only the seat is a seat")
	var h: Dictionary = Ground.of(a).find("ruler")
	t.check(not Ground.inside(h,m.seat,float(Ground.cfg("rules").body_m)) and Ground.inside(h,m.seat+Vector3.RIGHT*(float(row.ruler.r0)+0.4)),"and the ruler spares it")
	await _close(d)


## The light goes out first, the body gives way, and then it lies: nothing of it moves or threatens again.
func test_deaths() -> void:
	for id: String in BOSSES:
		var d := await _open(id)
		var a := d.active[0]
		var high: float = a.extent.y
		Ground.of(a).open({"name":"t","shape":"disc","tell":1.0,"active":0.3,"r1":2.0,"J":20.0},{"at":Ground._flat(d.player())})
		d.defeat(a)
		if not t.check(a.memory.has("fall"),"%s falls in its own manner" % id):
			await _close(d)
			continue
		var fall = a.memory.fall
		await _steps(float(fall.row.light_s)+0.1)
		t.check(Ground.of(a).live() == "","%s: its dangers are over" % id)
		await _steps(4.0)
		if not is_instance_valid(a):
			t.check(true,"%s is gone" % id)
			await _close(d)
			continue
		var late: float = Ending.cfg("times").boss.beat+Ending.cfg("times").boss.page
		t.check(fall.landed_at < late,"%s lies before its page leaves (%.1f of %.1f s)" % [id,fall.landed_at,late])
		t.check(fall.down,"%s lies within five seconds" % id)
		t.check(_top(a) < high*0.65,"%s is down where a standing thing was (%.1f of %.1f m)" % [id,_top(a),high])
		# (its matter may dry up and the last of it be taken away: then there is nothing left to idle)
		var was := _shape(a)
		await _steps(0.5)
		t.check(not is_instance_valid(a) or _shape(a) == was,"%s does not idle after it" % id)
		await _close(d)


func _top(a: Creature) -> float:
	var top := 0.0
	for node: MeshInstance3D in a.visual._parts:
		if node.visible and node.global_transform.basis.get_scale().x > 0.03:
			top = maxf(top,(node.global_transform*node.get_aabb()).end.y)
	return top


func _shape(a: Creature) -> Array:
	return a.visual._parts.map(func(node: MeshInstance3D) -> Vector3: return node.global_position.snappedf(0.02))
