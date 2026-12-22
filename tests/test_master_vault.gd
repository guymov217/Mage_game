extends "res://tests/bestiary_small_a_kit.gd"
## Master 10-12 in their production rooms. Force the move under test
## and inspect the actual paper flight, clasp, mana pool and charged orb.
const Atlas := preload("res://scripts/creatures/atlas_boss.gd")
const Eater := preload("res://scripts/creatures/bestiary/lantern_eater.gd")
const Leech := preload("res://scripts/creatures/bestiary/mana_leech.gd")


func _open(id: String, master := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,
			LookData.default_look(),"expert" if master else "")
	d.caster.show_placeholder = false
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	await steps(5)
	return d


func _close(d: CreatureDirector) -> void:
	d.caster.drop_charge("dropped")
	d.cancel()
	d.yard.queue_free()
	await steps(2)
	Physique.forced = ""


func test_the_page_fan_can_be_burnt_or_blown_aside() -> void:
	var d := await _open("open_tome")
	var a := first(d)
	Atlas._warn(a,"page_storm")
	var art := Atlas.Art.cells(a,Atlas.ribbon(a),Atlas.cover(a),Atlas.cover(a,1.0))
	t.check(art.size()>88 and art.size()<=768,"eight flight paths fit the live mesh")
	a.telegraph = 0.0
	Atlas.fire(a)
	var shots: Array = d.projectiles._shots
	t.eq(shots.size(),8,"eight independent pages")
	var page: Dictionary = shots[3]
	var before: Vector3 = page.v
	var old: Vector3 = page.pos
	var caster = d.projectiles
	var ids: Array[RID] = []
	caster._shot(old+Vector3.BACK*2.0,Vector3.UP,0.1,"fire",0.8,null,ids)
	t.check(not Atlas.counter_page(d,page),"a distant Fire Bolt does not erase the fan")
	caster._shot(old,Vector3.UP,0.1,"air",0.8,null,ids)
	t.check(not Atlas.counter_page(d,page),"Air redirects paper")
	var bent: Vector3 = page.v
	t.check(before.angle_to(bent)>0.7 and is_equal_approx(before.length(),bent.length()),"scattered page keeps speed")
	Atlas.counter_page(d,page)
	t.eq(page.v,bent,"a field cannot repeatedly turn one page")
	caster._shot(old,Vector3.UP,0.1,"fire",0.8,null,ids)
	t.check(caster._travel(page,1.0/120),"the actual flight step consumes a burning sheet")
	t.eq(shots.back().school,"fire","the counter still flies toward the tome")
	await _close(d)


func test_perch_warns_then_releases_or_times_out() -> void:
	var d := await _open("mana_leech")
	if not t.eq(d.active.size(),4,"two ground hunters and two droppers"):
		await _close(d)
		return
	var drop := d.active[2]
	var other := d.active[3]
	for a: Creature in [d.active[0],d.active[1]]:
		a.stagger = 8.0
	t.check(drop.memory.has("perch") and other.memory.has("perch"),"two physical perches")
	d.wizard.f.teleport(drop.memory.perch)
	for i in 190:
		if drop.telegraph>0.0:
			break
		await steps(1)
	t.check(drop.moves.cur.get("id","")=="ceiling_drop" and drop.telegraph>=0.29,"a warning over the chosen aisle")
	d.wizard.f.teleport(d.yard.spawns[0].position)
	d.challenge.left = 0.0
	await secs(drop.telegraph+0.04)
	t.check(not drop.memory.has("perch") and drop.torso.gravity_scale==1.0,"gravity releases the drop")
	t.check(d.challenge.phase=="rest" and not drop.memory.attached,"the player can leave the tile")
	other.memory.drop_at = other.age
	await steps(3)
	t.check(not other.memory.has("perch") and other.stagger>0.5 and not other.moves.busy(),"avoided ambush lands harmlessly")
	await _close(d)


func test_leech_cannot_refund_unpaid_mana() -> void:
	var d := await _open("mana_leech")
	var a := first(d)
	var bite := a.brain as Leech
	var fore: VoxelPart = d.wizard.f.arm[d.wizard.wand_side()].fore
	a.set_pose(Transform3D(Basis.IDENTITY,fore.global_position+Vector3.UP*0.06))
	bite.on_landed("leap_latch",d.wizard.f,fore,3.4)
	t.check(a.memory.attached and is_instance_valid(bite.latch),"the bite has a live pin")
	d.caster.pool.mana = 0.13
	bite._drain(0.5)
	bite._drain(0.5)
	t.check(is_zero_approx(d.caster.pool.mana) and is_equal_approx(bite.drunk,0.13),"only paid mana fills the sacs")
	d.guard_button = MOUSE_BUTTON_RIGHT
	bite._drain(0.01)
	t.check(not d.active.has(a) and not a.memory.attached and d.caster.pool.mana<=0.131,"Ward crush releases and cannot mint mana")
	await _close(d)


func _charge(d: CreatureDirector, school: String) -> void:
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.subject = school
	ev.spec.form = "bolt"
	ev.caster = d.wizard
	ev.tip = d.hand()
	d.caster._charge(ev)


func _near(d: CreatureDirector) -> Creature:
	var a := first(d)
	var cap := a.part_target("cap")
	var off := cap+(d.hand()-cap).normalized()*1.4-d.hand()
	d.wizard.f.teleport(d.player()+off)
	a.brain.target = d.wizard.f
	return a


func test_gulp_only_takes_the_warned_charge() -> void:
	for reply in ["bait","swap","ward","cap"]:
		var d := await _open("lantern_eater")
		var a := _near(d)
		var brain := a.brain as Eater
		d.set_meta("held_orb",{"school":"fire"})
		t.check(not brain._can_gulp(),"metadata is not a held spell")
		_charge(d,"fire")
		t.check(brain._can_gulp() and a.moves.start("orb_gulp",d.wizard.f),"the held charge can be targeted")
		brain._begin("orb_gulp")
		var original := d.caster.charge
		var strength := d.ward_strength
		match reply:
			"swap":
				d.caster.drop_charge("dropped")
				_charge(d,"earth")
			"ward":
				d.guard_button = MOUSE_BUTTON_RIGHT
			"cap":
				a.last_part = "cap"
				brain.hit(a,"telekinesis","bolt",0.4,a.pos(),Vector3.RIGHT,"")
				t.check(not a.moves.busy() and a.moves.list.has("orb_gulp"),"interrupt without deleting recovery data")
		if reply!="cap":
			a.moves.tick(a.telegraph+0.01)
		if reply=="bait":
			t.check(not d.caster.charge and brain.exposed() and a.memory.gulped.size()==1,"Fire poisons the eater and spends the orb")
		elif reply=="swap":
			t.check(d.caster.charge!=original and d.caster.charge.school=="earth","a different orb needs a fresh warning")
		else:
			t.check(d.caster.charge==original and a.memory.gulped.is_empty(),"the original spell is safe after "+reply)
			if reply=="ward":
				t.check(is_equal_approx(strength-d.ward_strength,10.0),"the front Ward pays once")
		await _close(d)


func test_smoke_stays_on_the_warned_head_position_and_air_clears_it() -> void:
	var d := await _open("lantern_eater")
	var a := _near(d)
	var b := a.brain as Eater
	t.check(a.moves.start("soot_breath",d.wizard.f),"soot windup")
	b._begin("soot_breath")
	var old: Vector3 = a.memory.breath_at
	d.wizard.f.teleport(d.player()+Vector3.BACK*2.2)
	a.moves.tick(a.telegraph+0.01)
	t.check(not b.cloud.is_empty() and b.cloud.at==old,"the puff stays behind on a step")
	var focus := d.caster.pool.focus
	b._cloud(0.1)
	t.check(d.caster.pool.focus==focus and not d.has_effect("dark"),"no focus drain outside the cloud")
	b.cast(a,"air","burst",1.0,old,"")
	t.check(b.cloud.is_empty(),"Air disperses the soot")
	await _close(d)


func test_vault_lessons_keep_their_original_encounters() -> void:
	for key in ["mana_leech","lantern_eater"]:
		var d := await _open(key,false)
		t.check(d.active.size()==1 and not d.active[0].brain.get("master") and d._vault_hunt==null,"regular encounter remains unchanged")
		await _close(d)
