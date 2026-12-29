extends "res://tests/travel_kit.gd"
const ID := "blind_moon"
const ORDER := "levitation+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	for mode: String in ["accept","immune","counter"]:
		await _moon_delivery(mode)


# Observe the paid moon immediately before HitQueue drains its exact
# contact. The controls change only receiver immunity or the moon itself.
class MoonDelivery extends Node:
	var queue: HitQueue
	var actor: Node
	var victim: Fighter
	var moon: Dictionary
	var serial: int
	var slot: int
	var mode: String
	var wound: HitEvent
	var limb: VoxelPart
	var at := Vector3.ZERO
	var clean := false
	var delivered := 0
	var denied := false
	var immune := false

	func _physics_process(_dt: float) -> void:
		if wound!=null or not is_instance_valid(actor) or not is_instance_valid(queue):
			return
		for row: Dictionary in queue._q:
			if row.f!=victim or int(row.cast)!=serial or row.ev.caster_id!=slot or row.ev.get_meta(&"pair","")!="levitation+shadow":
				continue
			wound = row.ev
			limb = row.part
			at = moon.at
			clean = (not victim.untouchable and moon in actor.gates and moon.mode=="sail"
					and moon.get("awaiting")==wound and actor._measure_hits.waiting.has(wound)
					and not actor.told.has("paid_off") and not actor.told.has("blindfold")
					and not actor.home.blinded(victim) and actor.flashes.is_empty())
			if mode=="immune":
				victim.untouchable = true
			elif mode=="counter":
				actor.absorb_moon(moon,actor.spec.power*1.41)
			break

	func read(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
		if h!=wound or f!=victim or p!=limb:
			return
		delivered += 1
		immune = f.untouchable
		denied = result.is_empty() or result.get("blocked",false)
		if mode=="immune":
			f.untouchable = false


func _moon_delivery(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,7.4,5.0)
	var f := m.wizard(1).f
	var key := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt") or not t.check(not c.ev.auto_fired and c.gates.size()==1 and c.gates[0].mode=="sail",
			mode+" paid moving moon"):
		await Kit.close(self,m)
		return
	var home := pairs_of(m)
	var notes: Dictionary = c.told
	var masks: Dictionary = c.masks
	var flashes: Array = c.flashes
	var impacts := []
	var motions := []
	var w := MoonDelivery.new()
	w.queue = m.court.hits
	w.actor = c
	w.victim = f
	w.moon = c.gates[0]
	w.serial = int(c.cast_id)
	w.slot = int(c.source.slot)
	w.mode = mode
	w.process_physics_priority = w.queue.process_physics_priority-1
	m.court.add_child(w)
	w.queue.landed.connect(w.read)
	c.body_affected.connect(func(who: Fighter): impacts.append(who.get_instance_id()))
	Knockback.current.pushed.connect(func(who: Fighter,info: Dictionary) -> void:
		if who==f and info.get("school","")=="levitation":
			motions.append(info.v))
	var seen := await until(2*HZ,func():return w.delivered==1)
	f.untouchable = false
	if not t.check(seen and w.immune==(mode=="immune") and w.denied==(mode=="immune"),
			mode+" actual moon, attacker, cast, receiver, limb and result"):
		await Kit.close(self,m)
		return
	t.check(w.clean,mode+" no early park, flash, blindfold or push before the queue reply")
	if mode=="accept":
		t.check(notes.get("blindfold",0)==key and masks.has(key) and masks[key].f==f and home.blinded(f)
				and w.moon.mode=="park" and w.moon.at.is_equal_approx(w.at)
				and impacts==[key] and motions.size()==1 and motions[0].length()>0.0,
				"one real blindfold and push at the parked moon")
	else:
		await Kit.steps(self,HZ/12)
		t.check(not notes.has("pressure") and not notes.has("blindfold") and not notes.has("paid_off")
				and not home.blinded(f) and masks.is_empty() and flashes.is_empty() and impacts.is_empty() and motions.is_empty(),
				mode+" no early or delayed mask, flash or push")
		if mode=="immune":
			t.check(w.moon.mode=="sail" and w.moon.at.distance_to(w.at)>0.08 and not notes.has("parked"),
					"rejected contact resumes the same moving moon")
		else:
			t.check(notes.get("daybreak",-1)==w.moon.id and not notes.has("parked"),
					"the bright interception consumed this moon before it could park")
	t.eq(w.delivered,1,mode+" one actual receipt")
	await Kit.close(self,m)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await travel_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_light_loses_only_the_first_real_segment_and_gravity_drops_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var seen: Dictionary = c.told
		if t.check(await until(2*HZ,func():return seen.has("parked") and seen.has("pressure")),"moon comes to rest where it struck"):
			var at: Vector3 = c.gates.front().at
			var d: Vector3 = c.gates.front().n
			var side := d.cross(UP).normalized()*2.7
			t.check(c.obscures(at-d*2.0,at+d*2.0),"the forward sightline is lost")
			t.check(not c.obscures(at-d*2.0+side,at+d*2.0+side) and not c.obscures(at-d*4.0,at-d*2.0),"sidestep and short segments remain open")
			t.check(c not in m.court.solid.blade_walls,"ordinary matter passes")
			c.felt("gravity",at,0.51,1.0,at)
			t.check(seen.has("dropped") and not c.obscures(at-d*2.0,at+d*2.0),"gravity clears the lane")
	await Kit.close(self,m)


func test_light_pulse_pays_for_one_intercept() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.0,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var seen: Dictionary = c.told
		if t.check(await until(2*HZ,func():return seen.has("parked")),"park a real moon"):
			var q: Dictionary = c.gates.front()
			var a: Vector3 = q.at-q.n*2.0
			var b: Vector3 = q.at+q.n*2.0
			var stop: Dictionary = c.moon_entry(a,b)
			t.check(a.distance_to(stop.at)<2.0,"the near surface, not the centre")
			c.absorb_moon(stop.gate,c.spec.power*0.6)
			t.check(c.obscures(a,b) and seen.has("swallowed"),"weak pulse consumed")
			c.absorb_moon(stop.gate,c.spec.power*1.41)
			t.check(not c.obscures(a,b) and seen.has("daybreak"),"strong pulse removes the obstruction")
	await Kit.close(self,m)


func test_before_mirage_is_a_look_and_the_final_ray_pays() -> void:
	const RayTest := preload("res://scripts/duel/pairs/burning_ray.gd")
	# Lab.paid normally accepts the student's seat alone. This drill needs
	# two real hand inputs, both still checked against the mana ledger.
	var m := await lab_match(BOOK.wand_pinch,{"pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var carrier := await cast_pair(m,BOOK.wand_pinch,"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(carrier,"wand_pinch","imbue"):
		# rival_casts rehearses with seat zero's reader before it draws
		# with seat one. Give that reader the moon glyphs for this stroke.
		var previous: Array = m.casters[0].symbols.duplicate()
		m.casters[0].symbols = BOOK[ID].duplicate()
		var c := await rival_casts(m,BOOK[ID],"bolt")
		m.casters[0].symbols = previous
		var shot: CastEvent = m.casters[1].last_event
		if OS.get_cmdline_user_args().has("--diag-cases-only"):
			print("MOON_RELEASE ",shot.to_dict() if shot!=null else {}," owned=",shot!=null and shot.has_meta(&"unique_pair"),
					" same_event=",is_instance_valid(c) and shot!=null and c.ev==shot," stale_carrier=",is_instance_valid(c) and c==carrier)
		if windy_paid(c,ID,"bolt") and t.check(is_instance_valid(carrier) and not carrier.retired and not c.gates.is_empty(), "both paid actors overlap in time"):
			t.check(shot==c.ev and carrier.source==m.wizard(0).f and c.source==m.wizard(1).f and not c.ev.auto_fired,
					"the second hand manually launched the moon at the first")
			var q: Dictionary = c.gates.front()
			var a: Vector3 = q.at-q.n*1.6
			var b: Vector3 = q.at+q.n*1.6
			var first: Dictionary = RayTest._shadow(carrier,a,b,false)
			t.check(first.at.is_finite() and not c.told.has("swallowed") and c.obscures(a,b),"a check for room before a mirage must never spend a moon")
			var stop: Dictionary = RayTest._shadow(carrier,a,b)
			t.check(stop.at.is_equal_approx(first.at) and c.told.get("swallowed")==q.id, "the real segment meets the same surface once")
	await Kit.close(self,m)
