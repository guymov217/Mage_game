extends "res://tests/conductor_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "repelling_palm"
const ORDER := "arcane+metal"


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


func _repel(case_: String) -> void:
	var m := await duel()
	await lane(m,4.55,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	if case_=="ally":
		for body: Fighter in [me,f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
	me.set_armor_pieces(["lorica"])
	f.set_armor_pieces([] if case_=="cloth" else ["lorica","manica"])
	await Kit.steps(self,6)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="cloth":
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("aligned") and not notes.has("repelled"),"cloth only takes the force hit")
		elif case_=="ally":
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and notes.has("guarded") and not notes.has("repelled"),"the allied plate has protection without displacement")
		elif t.check(await until(HZ,func():return notes.has("repelled")),"a real repulsive force between plates"):
			var dv: Vector3 = notes.repelled
			t.check(dv.x>0.0 and dv.dot(f.torso.global_position-me.torso.global_position)>0.0,"motion is away from the steel")
			var q: Dictionary = c.poles[f.get_instance_id()]
			if case_=="strip":
				f.set_armor_pieces([])
			else:
				c.felt(case_,q.p.global_position,0.41,1.0,c.ev.tip)
			await Kit.steps(self,3)
			t.check((not is_instance_valid(c) or c.poles.is_empty()) and hits.size()==1,"dropping the field never reapplies a hit")
	await Kit.close(self,m)


func test_bare_cloth_ignores_the_magnetic_rider() -> void:
	await _repel("cloth")


func test_shed_the_plate_to_stop_a_slide() -> void:
	await _repel("strip")


func test_lightning_scrambles_the_alignment() -> void:
	await _repel("lightning")


func test_space_swallows_the_pole() -> void:
	await _repel("space")


func test_allied_steel_takes_no_damage() -> void:
	await _repel("ally")


func test_a_coated_caster_can_repel_a_real_enemy_slug() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,6.44,5.0)
	var me := m.wizard(0).f
	me.set_armor_pieces(["lorica"])
	await Kit.steps(self,5)
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",me.torso.global_position,0.16)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid hook from this hand"):
		var notes: Dictionary = c.told
		var shot := await rival_casts(m,BOOK["keel"])
		if windy_paid(shot,"keel","bolt") and t.check(shot.source==m.wizard(1).f and shot.thrown.size()==1,"a real opposing iron cast"):
			var slug: SolidPieces.Piece = shot.thrown[0]
			t.check(slug.state==SolidPieces.FLY and slug.caster==m.wizard(1).f and slug.school=="metal","the rival launched one flying metal slug")
			if t.check(await until(HZ,func():return notes.has("deflected")),"a moving slug encountered the real magnetic field"):
				t.check(notes.deflected==slug.id and is_instance_valid(c) and (notes.has("turned_home") or float(c.angles.get(slug.id,0.0))>0.0),"the same enemy slug was turned")
	await Kit.close(self,m)


func test_a_live_coat_does_not_turn_an_allied_familiars_iron() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	me.set_armor_pieces(["lorica"])
	await Kit.steps(self,5)
	var c := await cast_at(d,a,BOOK[ID],"imbue")
	if windy_paid(c,ID,"imbue") and t.check(c.poles.has(me.get_instance_id()),"a physical coat on the payer"):
		var part: VoxelPart = c.poles[me.get_instance_id()].p
		var at := part.global_position
		var from := at+Vector3.FORWARD*0.68
		var p := SpellPhysics.bolt({"school":"metal","from":from,"to":at,"caster":a,"speed":9.0,"size":1,"charge":1.0})
		if t.check(p!=null and p.state==SolidPieces.FLY and p.caster==a and c.sees(at,p.pos),"a visible live missile attributed to the creature"):
			var original := p.vel
			var saved := a.memory.duplicate()
			me.set_meta(&"duel_side",0)
			me.set_meta(&"duel_players",4)
			a.memory["summoner"] = 1 if me.slot==0 else 0
			t.check(not c._deflect(p,at,me,1.0/HZ) and p.vel==original,"friendly fire keeps its trajectory")
			a.memory["summoner"] = me.slot
			t.check(not c._deflect(p,at,me,1.0/HZ) and not c.angles.has(p.id),"an owned familiar spends no angular budget")
			a.memory["summoner"] = 3
			t.check(c._deflect(p,at,me,1.0/HZ) and p.vel!=original and is_equal_approx(original.length(),p.vel.length()),"the hostile equivalent bends without changing speed")
			me.remove_meta(&"duel_side")
			me.remove_meta(&"duel_players")
			if saved.has("summoner"):
				a.memory["summoner"] = saved.summoner
			else:
				a.memory.erase("summoner")
	await shut(d)


## The room leaves the palm: iron first, the chair after it, each thrown whole and broken on what it meets.
func test_the_iron_and_the_chair_leave_the_palm() -> void:
	var m := await duel()
	await lane(m,7.6,5.0)
	var me := m.wizard(0).f
	var pan := Stuff.thing(m,foot_of(me)+Vector3(0.3,0,1.6),Vector3(0.22,0.3,0.22),"iron")
	var chair := Stuff.thing(m,foot_of(me)+Vector3(1.9,0,-0.9))
	var log_ := Stuff.thing(m,foot_of(me)+Vector3(-1.2,0,1.2),Vector3(0.4,0.4,0.4),"straw")
	await Kit.steps(self,4)
	var a := pan.global_position
	var b := chair.global_position
	var l := log_.global_position
	var c := await cast_pair(m,BOOK[ID],"nova",me.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		t.check(notes.has("lifted") and int(notes.lifted)>=2 and not notes.has("cleared"),"both hang a hand's breadth first (%s)" % notes.get("lifted"))
		var fast := {"pan":0.0,"chair":0.0}
		var far := {"pan":0.0,"chair":0.0}
		for i in HZ*2:
			await get_tree().physics_frame
			for x: RefCounted in c.loads if is_instance_valid(c) else []:
				var who := "pan" if x.b==pan else "chair"
				if x.alive() and (x.b==pan or x.b==chair):
					fast[who] = maxf(fast[who],(x.vel as Vector3).slide(UP).length())
					far[who] = maxf(far[who],(x.b.global_position-(a if who=="pan" else b)).slide(UP).length())
		print("   PALM: speeds ",fast," ways ",far," notes ",notes.keys())
		t.check(notes.has("cleared") and fast.pan>6.0 and fast.chair>3.5 and fast.pan>fast.chair,"the iron leaves first and fastest")
		t.check(far.pan>1.2 and far.chair>1.2,"out of the ring")
		t.check(is_instance_valid(log_) and log_.global_position.is_equal_approx(l),"straw does not know about it")
	await Kit.close(self,m)


## A slug that meets the opened palm goes home.
func test_an_iron_shot_turns_home_to_its_sender() -> void:
	var m := await duel()
	await lane(m,6.4,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",me.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("cleared")),"the palm is open"):
			var from := f.torso.global_position
			SpellPhysics.bolt({"school":"metal","from":from-Vector3.RIGHT*0.7,"to":me.torso.global_position,"caster":f,"speed":14.0,"size":1,"charge":1.0})
			t.check(await until(HZ,func():return notes.has("turned_home")),"it turns about in the air")
			t.check(await until(HZ,func():return notes.has("home_hit")),"and strikes the one who sent it")
	await Kit.close(self,m)
