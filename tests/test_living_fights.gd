extends Node
## Eight ordinary fights of the story go on after the first good answer (docs/bestiary/living_fights.md). Here: what turns
## each of them, where it can be hurt and what it does to him who stands still. The fights themselves are played with real
## input by tests/living_bosses.gd (a probe).
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Course := preload("res://scripts/creatures/courses/course.gd")
const Paper := preload("res://scripts/creatures/chapter_ai.gd")
var t
var _spared: CreatureDirector      # (he stands still for a look at the whole fight, and is kept whole)


func _open(id: String, plain := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
	d.caster.show_placeholder = false
	d.set_meta("story_beat",int(Ground.cfg("fights")[id]))
	if plain:
		d.set_meta("plain",true)
	if d.challenge:
		d.challenge.stop()
	await _steps(0.05)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _steps(seconds: float) -> void:
	for i in ceili(seconds*Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Until it is so, or the time is over.
func _until(what: Callable, seconds: float) -> bool:
	for i in ceili(seconds*Engine.physics_ticks_per_second):
		if what.call():
			return true
		await get_tree().physics_frame
		if is_instance_valid(_spared):
			_spared.wizard.f.blood = 100.0
			for p: VoxelPart in _spared.wizard.f.parts:
				p.hp = maxf(p.hp,90.0)
	return bool(what.call())


## A spell's touch, as the director reports it to the course.
func _touch(d: CreatureDirector, a: Creature, school: String) -> bool:
	a.last_spell_id += 1
	return d.course.took(a,school,"","bolt",a.pos())


func test_data() -> void:
	var fights: Dictionary = Ground.cfg("fights")
	t.eq(fights.size(),8,"eight fights have a course")
	var names := {}
	for id: String in fights:
		t.check(ResourceLoader.exists("res://scripts/creatures/courses/%s.gd" % id) and CreatureDirector.index_of(id) >= 0,"%s has its own file" % id)
		_blows(id,Ground.cfg(id),names)


## Every danger in the row (whatever it is nested in) is told in time and belongs to one creature only.
func _blows(id: String, row: Dictionary, names: Dictionary) -> void:
	for key: String in row:
		if not row[key] is Dictionary:
			continue
		var h: Dictionary = row[key]
		if h.has("J") and h.has("name"):
			t.check(not names.has(h.name),"%s: %s is its own" % [id,h.name])
			names[h.name] = id
			if h.has("tell"):
				t.check(float(h.tell) >= float(Ground.cfg("rules").tell_floor_s),"%s.%s is told in time" % [id,h.name])
			if float(h.get("lock",0.0)) > 0.0:
				var out := float(h.half if h.get("shape","") == "lane" else h.r1)+float(Ground.cfg("rules").body_m)
				t.check(out/float(h.lock) <= float(Ground.cfg("rules").walk_mps),"%s.%s: a walk leaves it after its aim stops" % [id,h.name])


## The Master's room, a practice and a lesson keep the plain creature.
func test_only_the_story() -> void:
	var d := await _open("living_bell",true)
	t.check(d.course == null,"a plain fight has no course")
	await _close(d)
	d = CreatureDirector.open(self,CreatureDirector.index_of("living_bell"),true,false,AcademySession.saved_look())
	await _steps(0.05)
	t.check(d.course == null,"nor has a fight outside the story")
	await _close(d)


## A body pressed through the boards would fall for ever, out of every spell's reach, and the fight could not be won.
func test_nothing_falls_out_of_the_hall() -> void:
	for id: String in ["root_lurker","foldling_crane"]:
		var d := await _open(id)
		var a := d.active[0]
		var pose := a.torso.global_transform
		pose.origin += Vector3.DOWN*(a.pos().y+3.0)
		a.set_pose(pose)
		await _steps(0.5)
		t.check(a.alive and a.pos().y > float(Ground.cfg("fight_rules").under_m),"%s comes up through the floor again (%.1f m)" % [id,a.pos().y])
		await _close(d)


func test_the_crane_calls_the_pages() -> void:
	var d := await _open("foldling_crane")
	_spared = d
	t.check(d.course != null,"the story's crane has a course")
	var most := 0
	var waves: Array = d.course.row.waves
	for i in waves.size():
		for a: Creature in d.active.duplicate():
			d.defeat(a)
		t.eq(d.active.size(),(waves[i].pages as Array).size(),"fall %d lets its pages loose" % i)
		most = maxi(most,d.active.size())
		await _steps(0.1)
		t.check(not d.finished,"and the fight goes on")
	t.eq(most,3,"never more than three at once")
	var flew := await _until(func() -> bool: return Ground.of(d.active[0]).list.any(func(h: Dictionary) -> bool: return h.name == "crane_pass"),25.0)   # (a lesson of the first chapter may hold the fight for a while)
	t.check(flew,"the last cranes fly in line")
	for a: Creature in d.active.duplicate():
		d.defeat(a)
	await _steps(0.1)
	t.check(d.finished,"the last page ends it")
	await _close(d)


func test_the_root_goes_under() -> void:
	var d := await _open("root_lurker")
	var a := d.active[0]
	await _until(func() -> bool: return a.memory.get("mode","") == "fight" or d.clock > 3.0,4.0)
	d.defeat(a)
	t.check(a.alive and d.course.part == 1,"cut, it goes down and lives")
	var c = d.course
	t.check(await _until(func() -> bool: return Ground.of(a).list.any(func(h: Dictionary) -> bool: return h.name == "root_run"),4.0),"it runs at him under the boards")
	var struck := await _until(func() -> bool: return d.wizard.f.torso.hp < 99.0,9.0)
	t.check(struck,"he who stands still is thrown up")
	t.check(await _until(func() -> bool: return c.hunt.is_empty(),14.0),"and it comes up again to be cut")
	t.check(a.alive and a.visual.cell_count() > 5000,"grown anew (%d)" % a.visual.cell_count())
	c.part = int(c.row.heads)-1
	d.defeat(a)
	t.check(not a.alive,"the last cut is the last")
	await _close(d)


func test_the_mirrors_pass_a_light() -> void:
	var d := await _open("mirror_shard")
	var c = d.course
	var pair := d.active.duplicate()
	t.check(await _until(func() -> bool: return c.whirling(),4.0),"they whirl and a ray joins them")
	t.check(c.guards(pair[0]) and _touch(d,pair[0],"earth"),"a stone rings off the whirl")
	var spin: float = absf(c.ray.arms[0].spin)
	_touch(d,pair[0],"ice")
	t.check(absf(c.ray.arms[0].spin) < spin,"frost slows the light")
	t.check(await _until(func() -> bool: return not c.whirling(),7.0),"the light is spent")
	t.check(pair[0].age < float(pair[0].memory.facet_frost_until),"and the frost has held till then")
	d.defeat(pair[0])
	t.check(pair[0].alive and pair[0].memory.skin == 1,"the first blow takes its skin")
	d.defeat(pair[0])
	t.check(not pair[0].alive and c.standing().size() == int(c.row.blocks),"the second breaks it, and its splinters stand")
	t.check(await _until(func() -> bool: return Ground.of(pair[1]).list.any(func(h: Dictionary) -> bool: return h.name == "mirror_leg"),7.0),"the last sends its light through them")
	d.defeat(pair[1])
	d.defeat(pair[1])
	t.check(not pair[1].alive,"it breaks in its turn")
	await _steps(0.3)
	t.check(c.standing().is_empty(),"and nothing of it stays standing (%d)" % c.standing().size())
	await _close(d)


func test_the_ink_rises() -> void:
	var d := await _open("mana_leech")
	var c = d.course
	for i in c.row.tides.size():
		var guard := 0
		while c.part <= i and guard < 40:
			guard += 1
			if not d.active.is_empty():
				d.defeat(d.active[0])
			await _steps(0.1)
		t.eq(c.part,i+1,"tide %d comes" % (i+1))
		var dry := 0
		for x in range(-7,8):
			for z in range(-7,8):
				dry += int(not c._wet(Vector3(x,0,z)))
		t.check(dry > 4 and dry < 200,"part of the floor stays dry (%d of 225)" % dry)
	var turns := 0
	while not d.finished and turns < 60:
		turns += 1
		if not d.active.is_empty():
			d.defeat(d.active[0])
		await _steps(0.25)
	t.check(d.finished,"the brood has an end")
	await _close(d)


func test_the_moths_write() -> void:
	var d := await _open("glyph_moth")
	var c = d.course
	t.eq(c.silk.size(),(c.row.cocoons as Array).size(),"the next ones hang in their silk")
	t.check(await _until(func() -> bool: return not c.figure.is_empty(),4.0),"the flock writes")
	var lanes: Array = c.figure.who.values()
	t.eq(lanes.size(),c.loose().size(),"each moth has its own line")
	var here: Vector3 = c.him()
	t.check(lanes.any(func(w: Dictionary) -> bool: return Ground.inside(w.lane,here,0.35)),"and one goes through where he stands")
	var n: int = c.silk.size()
	var one: Creature = c.loose()[0]
	d.defeat(one)
	t.check(one.alive and not c.dusty(one),"in its dust it does not burn: the dust does")
	d.defeat(one)
	t.check(one.alive,"nor of the same fire")
	await _steps(float(c.row.shook_s)+0.1)
	d.defeat(one)
	t.check(not one.alive,"without the dust it burns")
	t.check(await _until(func() -> bool: return c.silk.size() < n,5.0),"a thin flock: one hatches")
	n = c.silk.size()
	var asleep: Creature = c.silk.keys()[0]
	d.defeat(asleep)
	t.check(asleep.alive and c.silk.size() == n-1,"fire on the silk only wakes the one in it")
	await _close(d)


func test_the_echo_walks_in_his_steps() -> void:
	var d := await _open("wandering_echo")
	_spared = d
	var a := d.active[0]
	var c = d.course
	await _steps(1.0)
	for i in c.row.walks.size():
		d.defeat(a)
		t.check(a.alive and not c.walk.is_empty(),"break %d: it winds up and walks" % (i+1))
		t.eq(c.walk.heads.size(),(c.row.walks[i].behind as Array).size(),"so many echoes")
		var ends: float = c.walk.until
		_touch(d,a,"ice")
		t.check(float(c.walk.until) < ends,"a spell shortens its way")
		if i == 0:
			t.check(await _until(func() -> bool: return d.wizard.f.torso.hp < 99.9,6.0),"he who stays is caught up with")
		t.check(await _until(func() -> bool: return c.walk.is_empty(),9.0),"it unrolls and can be broken")
	d.defeat(a)
	t.check(not a.alive,"the fourth break is the last")
	await _close(d)


func test_the_toad_brews() -> void:
	var d := await _open("alchemy_toad")
	_spared = d
	var a := d.active[0]
	var c = d.course
	t.check(await _until(func() -> bool: return c.bout.get("phase","") == "leap",8.0),"it leaps")
	await _steps(0.4)
	t.check(a.pos().y > 1.5,"high over the hall (%.1f)" % a.pos().y)
	t.check(c.guards(a),"and is only scratched in the air")
	for i in c.row.brews.size()-1:
		t.check(await _until(func() -> bool: return c.bout.get("phase","") == "winded",14.0),"brew %d leaves it out of breath" % (i+1))
		for k in int(c.brew().hurts):
			_touch(d,a,"earth")
		t.check(c.part == i+1 and c.bout.is_empty(),"so many blows spoil it, and it mixes the next")
	t.check(await _until(func() -> bool: return c.bout.get("phase","") == "winded",16.0),"the last one runs out too")
	d.defeat(a)
	t.check(not a.alive,"and there it falls")
	await _close(d)


func test_the_bell_rolls() -> void:
	var d := await _open("living_bell")
	_spared = d
	var a := d.active[0]
	var c = d.course
	await _steps(0.5)
	d.defeat(a)
	t.check(a.alive and not c.roll.is_empty(),"off its beam it goes on")
	t.check(await _until(func() -> bool: return c.roll.phase == "roll",6.0),"it takes its run and rolls")
	t.check(_touch(d,a,"earth") and c.crack == 0,"rolling, a blow only rings on it")
	for i in int(c.row.cracks):
		t.check(await _until(func() -> bool: return c.roll.phase == "hum",26.0),"it lies on its side and hums")
		var at: Vector3 = a.part_target("shell")
		t.check(at.y > -0.05 and at.y < 2.0,"on the floor, not in the air (%.2f)" % at.y)
		_touch(d,a,"earth")
		t.eq(c.crack,i+1,"a blow there cracks it")
	t.check(not a.alive,"the third crack goes all the way")
	await _close(d)
