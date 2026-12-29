extends "res://tests/aperture_kit.gd"
const ID := "wild_draft"
const ORDER := "chaos+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await _wind_cloth(ID, true, true)
	await _wind_cloth(ID, false, true)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func _wind_gap(c: Node, me: Fighter, f: Fighter, close: bool, label: String) -> void:
	super(c,me,f,close,label)
	var child: Node = c.actor
	var ticket := Lottery.opening(c.cfg.pool,c.cast_id,c.home.room.seed_of(),float(c.cfg.tell))
	if not t.check(is_instance_valid(child) and c.settled == ticket.id+"+size" and child.ev == c.ev
			and child.cast_id == c.cast_id and child.source == me and c.ev.spec.subject == "chaos"
			and c.ev.spec.payload == "size" and child.spec.subject == ticket.id and child.spec.payload == "size",
			"one real Wild Draft coat, actual child and original payer"):
		return
	var at := me.torso.global_position
	var part: VoxelPart = child.brushes(f,at,float(child.cfg.coat_m))
	var inside: bool = is_instance_valid(part) and child.sees(at,part.global_position)
	print("DRAFT_COAT ",c.settled," cast=",c.cast_id," close=",close," actual_reach=",child.cfg.coat_m,
		" distance=",at.distance_to(f.torso.global_position)," inside=",inside," target=",f.get_instance_id())
	t.check(inside == close, "the actual rolled coat can reach only the close sender")


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


const Lottery := preload("res://scripts/duel/pairs/wild_draft.gd")


func test_generated_pool_has_no_recursive_or_unpaid_actor() -> void:
	var pool: Array=Tuning.value("lab.wild_draft").pool
	var found := {}
	for school: String in pool:
		var order := school+"+size"
		t.check(school not in ["size","chaos","necromancy","blood"] and not found.has(school),"a legal single roll")
		found[school]=true
		t.check(not Grammar.matrix_entry(school,"size").is_empty(),"real design row")
		var registered: Dictionary=Pairs.table()[order]
		t.check(registered.forms.size()==8 and ResourceLoader.exists(registered.script),"a playable order for every ending")
	t.check(found.size()>=19,"broad pool from the registered matrix")


func test_school_size_and_colour_are_independently_repeatable() -> void:
	var config: Dictionary=Tuning.value("lab.wild_draft")
	var classes := {}
	var certain := 0
	for serial in range(1,1201):
		var a := Lottery.opening(config.pool,serial,1313,config.tell)
		var b := Lottery.opening(config.pool,serial,1313,config.tell)
		if a!=b:
			t.check(false,"roll replay diverged")
			return
		classes[a.id+str(a.tier)]=true
		if a.id==a.hint:
			certain+=1
	t.check(classes.size()==config.pool.size()*3,"every class can occur on every body")
	t.check(certain>600 and certain<840,"reveal carries useful but incomplete information")


func test_one_receipt_one_child_and_the_room_cap() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(is_instance_valid(c.actor),"a rolled cast is present"):
		var notes: Dictionary=c.told
		var order: String=c.settled
		t.check(c.actor.ev==c.ev and c.actor.cast_id==c.cast_id and c.actor.source==m.wizard(0).f,"the one release owns its actor")
		t.check(c.actor.spec.size_class==c.tier and order==c.actor.spec.subject+"+size","tier and actor are honest")
		t.check(c.actor.budget<=float(c.home.room.limits().max_J) and c.budget==c.actor.budget,"one capped budget")
		t.check(await until(2*HZ,func():return not hits.is_empty()),"the rolled order reaches this rival")
		t.check(notes.has("paid_off") and hits[0].h.get_meta(&"pair")==ORDER if not hits.is_empty() else false,"original two glyphs on the hit")
	await Kit.close(self,m)


func test_the_rolled_approach_cannot_skip_a_front_ward() -> void:
	await _ward_roll("space", "front")
	await _ward_roll("space", "exit")
	await _ward_roll("gravity", "front")
	await _ray_roll("gravity", "front")
	await _ray_roll("space", "front")


func test_the_exposed_side_is_still_an_attack_and_native_orders_keep_their_angle() -> void:
	await _ward_roll("space", "away")
	await _ward_roll("gravity", "away")
	await _ward_roll("space", "front", true)
	await _ward_roll("gravity", "front", true)
	await _ray_roll("gravity", "away")
	await _ray_roll("gravity", "front", true)


func _ward_roll(school: String, face: String, ordinary := false) -> void:
	# Select only the initial room seed. The release, trajectory, Ward
	# and actual delegate must all belong to the live match.
	var fresh := Pairs.new()
	var serial: int = fresh.serial + 1
	fresh.free()
	var config: Dictionary = Tuning.value("lab.wild_draft")
	var match_seed := -1
	for j in range(1, 2001):
		var deal := Lottery.opening(config.pool, serial, j, config.tell)
		if deal.id == school and deal.tier == 1:
			match_seed = j
			break
	if not t.check(match_seed > 0, "an ordinary-size " + school + " ticket exists"):
		return
	var id := ("warp_weft" if school == "space" else "plummet_bulk") if ordinary else ID
	var m := await duel({"seed":match_seed})
	await lane(m, 5.9, 5.0)
	var f := m.wizard(0).f
	var me := m.wizard(1).f
	var hits := gravity_hits(m, f, school + "+size" if ordinary else ORDER)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self,22)
	var shield := DuelWard.of_fighter(f)
	var caster: Caster = m.casters[1]
	var before := caster.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := caster.events.slice(before).filter(func(x: CastEvent): return x.mana_before > x.mana_after or x.blood_debt > 0.0)
	if t.check(_story_receipt(c,id,"bolt") and c.source==me and paid.size()==1 and paid[0]==c.ev and c.cast_id==serial and (ordinary or c.settled==school+"+size"), "the opposing hand paid for exactly the selected roll"):
		var roll: Node = c if ordinary else c.actor
		if t.check(is_instance_valid(roll) and roll.marks.size()==1 and is_instance_valid(shield) and shield.up, "one announced arrival in front of an active Ward"):
			var notes: Dictionary = c.told
			var strikes: Dictionary = c.struck
			var q: Dictionary = roll.marks[0]
			var gate: Dictionary = q.gate if school=="space" else {}
			var away := (f.torso.global_position-me.torso.global_position).slide(UP).normalized()
			if face=="exit":
				aim_at(m,q.exit)
			elif face=="away":
				if school=="space":
					away += (f.torso.global_position-(q.exit as Vector3)).slide(UP).normalized()
				aim_at(m,f.torso.global_position+away*4.0)
			var saved: Array = roll.fields
			if face!="away" and not ordinary:
				if t.check(await until(HZ,func():return notes.has("caught_roll")), "the original approach meets the shield"):
					# Drop and turn away. A switched aim or another sample
					# may not let the discarded portal target a second time.
					ci.unpress(1 - ci.wand_hand())
					aim_at(m,f.torso.global_position+away*4.0)
					await Kit.steps(self, 2*HZ)
					t.check(notes.get("caught_roll")==f.get_instance_id() and shield.strikes.size()==1 and notes.has("ward"), "one and only one Ward payment")
					t.check(strikes.is_empty() and hits.is_empty() and not notes.has("paid_off") and not notes.has("pressure") and saved.is_empty() and not notes.has("opened") and not notes.has("landed"), "the intercepted arrival never reopens or hits")
			else:
				await Kit.steps(self, HZ)
				t.check(not notes.has("ward") and not notes.has("caught_roll") and strikes.has(f.get_instance_id()) and notes.get("paid_off")==f and not hits.is_empty(), "the open flank and ordinary School attacks retain their real direction")
			if school=="space":
				t.eq(gate.get("passes",0),1,"one portal crossing")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self,m)


# Repeat the reported first Wild Draft draw from the player's seat.
# Keep the Ray paid and held through the real warning. A native sky
# attack still falls from above, even with a raised front Ward.
func _ray_roll(school: String, face: String, ordinary := false) -> void:
	# Reproduce the actual first sound-probe duel. An explicit zero would
	# override Kit.start's default and buy an entirely different actor.
	var match_seed := int(Kit.DEFAULTS.seed)
	if school == "space":
		var fresh := Pairs.new()
		var serial: int = fresh.serial + 1
		fresh.free()
		var config: Dictionary = Tuning.value("lab.wild_draft")
		for j in range(1, 2001):
			var deal := Lottery.opening(config.pool, serial, j, config.tell)
			if deal.id == school and deal.tier == 1:
				match_seed = j
				break
		if not t.check(match_seed > 0, "a side gate can be rolled"):
			return
	var id := "plummet_bulk" if ordinary else ID
	var book: Dictionary = Tuning.value("lab.wild_draft")
	var m := await duel({"seed":match_seed})
	await lane(m, 5.9 if school == "space" else 5.0, 5.0)
	var target := m.wizard(1).f
	var owner := m.wizard(0).f
	var defender: CasterInput = m.inputs[1]
	var pen: Caster = m.casters[0]
	var hits := gravity_hits(m, target, school+"+size" if ordinary else ORDER)
	defender.press(1 - defender.wand_hand())
	await Kit.steps(self, 22)
	var shield := DuelWard.of_fighter(target)
	var before := pen.events.size()
	var cells := _voxels(target)
	var c := await cast_pair(m, BOOK[id], "beam", target.torso.global_position, 0.23, 5)
	var paid := pen.events.slice(before).filter(func(e: CastEvent): return e.mana_before > e.mana_after or e.blood_debt > 0.0)
	if is_instance_valid(c) and not ordinary:
		var ticket := Lottery.opening(book.pool,c.cast_id,c.home.room.seed_of(),float(book.tell))
		print("DRAFT_RAY ",face," school=",school," seed=",c.home.room.seed_of()," cast=",c.cast_id,
			" actual=",c.settled," owner=",c.source.slot," held=",pen.beam_held()," paid=",paid.size())
		t.check(c.home.room.seed_of() == match_seed and ticket.id == school and ticket.tier == c.tier
			and c.settled == ticket.id+"+size", "the real Wild Draft ticket selected this school")
	if t.check(_story_receipt(c,id,"beam") and c.source == owner and not c.ev.auto_fired and paid.size() == 1 and paid[0] == c.ev
			and (ordinary or c.settled == school+"+size") and pen.beam_held(), "one paid, held "+school+" Ray"):
		var roll: Node = c if ordinary else c.actor
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		var blocked: Dictionary = c.blocked
		var who := target.get_instance_id()
		if t.check(is_instance_valid(roll) and roll.ev == c.ev and roll.cast_id == c.cast_id
				and is_instance_valid(shield) and shield.up and shield.strikes.is_empty()
				and notes.has("marker") and hits.is_empty(), "a marked lane before any contact"):
			var hp := shield.hp
			var mana := pen.pool.mana
			var way: Vector3 = c.ev.tip.direction_to(target.torso.global_position)
			var price := float(Tuning.arr("defense.ward_bolt_damage")[0]) * clampf(roll.spec.power,0.0,1.5)
			if face == "away":
				aim_at(m,target.torso.global_position + way.slide(UP).normalized()*4.0,1)
			t.check(shield.covers_dir(way) == (face=="front"),"actual approach angle")
			await Kit.steps(self, 90)
			t.check(pen.beam_held() and pen.pool.mana < mana, "the real channel drains through contact")
			if not ordinary and face == "front":
				t.check(shield.up and shield.strikes.size() == 1 and blocked.has(who) and notes.get("caught_roll") == who
					and notes.has("ward") and price > 0.0 and is_equal_approx(hp - shield.hp,price), "one paid interception for every overlapping mark")
				t.check(not strikes.has(who) and hits.is_empty() and _voxels(target) == cells
					and not notes.has("pressure") and not notes.has("paid_off"), "no body hit behind the Ward")
				defender.unpress(1 - defender.wand_hand())
				await Kit.steps(self, HZ)
				t.check(shield.strikes.size() == 1 and hits.is_empty() and not strikes.has(who)
					and not notes.has("paid_off"),"a later lane sample cannot reopen the blocked receiver")
			else:
				t.check(not notes.has("caught_roll") and not notes.has("ward") and shield.strikes.is_empty()
					and strikes.has(who) and not hits.is_empty() and notes.get("paid_off") == target,
					"real overhead or exposed contact remains damaging")
	m.court.caster.unpress(m.court.caster.wand_hand())
	defender.unpress(1 - defender.wand_hand())
	await Kit.close(self,m)
