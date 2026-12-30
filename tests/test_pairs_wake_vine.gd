extends "res://tests/root_floor_kit.gd"
const ID := "wake_vine"
const ORDER := "life+lightning"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _same(m: DuelMatch) -> void:
	for body: Fighter in [m.wizard(1).f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)


func _remedy(wet: bool,down: bool) -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	_same(m)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		f.daze(1.6)
		f.stagger = 1.5
		f.slow(2.5,0.53)
		if wet:
			Matter.current.wet_part(f.torso,0.74)
		if down:
			f.fall(1.88,true)
		if t.check(await until(HZ,func():return notes.has("wake")),"the paid seed found the impaired ally"):
			t.check(f.daze_t<0.01 and f.stagger<0.01 and hits.is_empty(),"no injury or leftover daze")
			t.check(f.slow_timer>0.0 and notes.has("leak")==wet,"existing slow stays and water conducts")
			if down:
				await Kit.steps(self,3)
				t.check(notes.has("rising") and f.state in ["rising","stand"],"the ordinary standing transition starts early")
	await Kit.close(self,m)


func test_raise_a_fallen_ally_without_healing_it() -> void:
	await _remedy(false,true)


func test_wet_ally_conducts_the_excess() -> void:
	await _remedy(true,false)


func test_dry_daze_is_cleared_but_not_the_slow() -> void:
	await _remedy(false,false)


func test_imbue_consumes_one_stun_only() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.72,5.0)
	var me := m.wizard(0).f
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var notes: Dictionary = c.told
		me.daze(1.6)
		await Kit.steps(self,2)
		t.check(notes.has("rescued") and me.daze_t==0.0,"coat spent")
		me.daze(1.6)
		await Kit.steps(self,2)
		t.check(me.daze_t>1.2,"the second daze remains")
	await Kit.close(self,m)


func _hostile(earth: bool) -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if earth and t.check(not c.thrown.is_empty(),"real travelling pod"):
			var p: SolidPieces.Piece = c.thrown.front()
			c.felt("earth",p.pos,0.42,1.0,c.ev.tip)
		if earth:
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and notes.has("grounded") and not notes.has("limp"),"ground before entry")
		elif t.check(await until(HZ,func():return notes.has("limp")),"shock took a real control claim"):
			t.check(f.stagger>0.0 and not notes.has("wake"),"the hostile outcome")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and f.stagger<=0.02,"one body, one shock")
	await Kit.close(self,m)


func test_discharge_into_earth_before_impact() -> void:
	await _hostile(true)


func test_brief_limp_no_chain() -> void:
	await _hostile(false)


func test_healthy_crossing_leaves_a_real_rune_for_a_later_patient() -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),ID+" paid live rune"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		_same(m)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),ID+" no healthy receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),ID+" teammate inside")
			f.daze(1.6)
			f.stagger = 1.5
			t.check(await until(HZ,func():return notes.get("wake")==f.get_instance_id()),"daze revives the waiting rune")
			t.check(f.daze_t<0.01 and f.stagger<0.01,"daze relieved")
			t.check(notes.get("sprung")==f and hits.is_empty(),ID+" same patient and no injury")
	await Kit.close(self,m)
