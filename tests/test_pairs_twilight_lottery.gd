extends "res://tests/held_strike_kit.gd"
const ID := "twilight_lottery"
const ORDER := "shadow+chaos"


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
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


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
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


# This trap waits until the real gaze axis turns. Keep the complete
# wound and sweep assertions in the generic helpers. Turn at their
# normal movement stage, after they have paid for the rune.
class TurningToad extends Node:
	var watcher: Creature
	var rune: Node

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(watcher) or not is_instance_valid(rune) or rune.trap.is_empty():
			queue_free()
			return
		if rune.age < float(rune.trap.arm) + 0.03:
			return
		watcher.face(watcher.pos() * 2.0 - rune.source.torso.global_position,dt)


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	var c := await super(d,a,symbols,form)
	if is_instance_valid(c) and form == "rune" and c.settled == "shadow+psychic":
		var turn := TurningToad.new()
		turn.process_physics_priority = 900
		turn.watcher = a
		turn.rune = c
		a.add_child(turn)
	return c


func _look(m: DuelMatch, toward: bool) -> void:
	var delta := m.wizard(0).f.torso.global_position - m.wizard(1).f.torso.global_position
	var angle := atan2(delta.x,delta.z) + (0.0 if toward else PI)
	m.inputs[1].cam.yaw = angle
	m.wizard(1).face_yaw = angle


func cast_pair(m: DuelMatch, symbols: Array, ending: String, at: Vector3, size := 0.23, wait := 6) -> Node:
	var c := await super(m,symbols,ending,at,size,wait)
	if is_instance_valid(c) and ending == "rune" and c.settled == "shadow+psychic":
		_look(m,false)
	return c


const Lottery := preload("res://scripts/duel/pairs/twilight_lottery.gd")


func test_every_wisp_has_a_real_order_and_a_repeatable_imperfect_tell() -> void:
	var config: Dictionary = Tuning.value("lab.twilight_lottery")
	var seen := {}
	var minds := 0
	var true_hints := 0
	for serial in range(1,1601):
		var a := Lottery.opening(config,serial,17)
		if a!=Lottery.opening(config,serial,17):
			t.check(false,"the same room and release must replay the same actor")
			return
		seen[a.id] = true
		minds += int(a.mind)
		true_hints += int(a.hint==a.id)
	t.check(minds>1040 and minds<1250 and true_hints>849 and true_hints<1070,"mind weight and imperfect colour are independent")
	t.eq(seen.size(),config.mind.size()+config.other.size(),"all nine live schools drawn")
	for id: String in config.mind+config.other:
		var row: Dictionary = Pairs.table()["shadow+"+id]
		t.check(id not in ["blood","chaos","shadow","necromancy"] and not Grammar.matrix_entry("shadow",id).is_empty(),"no recursive or unpaid order")
		t.check(row.forms.size()==8 and ResourceLoader.exists(row.script),"a playable actor in every ending")


func test_a_real_lamp_reveals_a_false_hint_without_bending_or_rerolling() -> void:
	var config: Dictionary = Tuning.value("lab.twilight_lottery")
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var seed_ := -1
	for j in range(1,1000):
		var draw := Lottery.opening(config,serial,j)
		if draw.id=="sound" and draw.hint!=draw.id:
			seed_ = j
			break
	if not t.check(seed_>0,"a misleading sound roll exists"):
		return
	var m := await duel({"seed":seed_})
	await lane(m,9.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.settled=="shadow+sound","one native wisp"):
		var p: SolidPieces.Piece = c.thrown[0]
		var mark: Dictionary = c.told
		var arrived: Vector3 = p.vel.normalized()
		t.check(mark.tell!="sound" and not mark.has("exposed") and c.actor.ev==c.ev and c.cast_id==c.actor.cast_id,"one payment with a misleading, still hidden hint")
		t.check(c.budget==c.actor.budget and c.budget<=float(c.home.room.limits().max_J),"shared room limit")
		var lamp := OmniLight3D.new()
		lamp.omni_range = 3.62
		lamp.light_energy = 2.2
		m.court.add_child(lamp)
		lamp.global_position = p.pos+arrived*1.38+UP*0.44
		t.check(await until(HZ/5,func():return mark.get("exposed")=="sound"),"real light reveals the true school")
		t.check(p.in_flight() and p.vel.normalized().dot(arrived)>0.998 and not mark.has("turned"),"a fixture only reveals")
		if t.check(await until(HZ,func():return not hits.is_empty()),"paid wisp made contact"):
			# The landed callback precedes Loom Wisp's accepted-contact step.
			var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
			if t.check(await until(4,func():return mark.has("quiet") and mark.get("paid_off")==f),"accepted contact opens the quiet chamber"):
				var at: Vector3 = mark.quiet
				var away := at+Vector3.LEFT*4.2
				t.check(lens.mix(m.court,at,away,away).muted and not lens.mix(m.court,away,away+UP,away).muted,
					"the actual sound field mutes only the covered emitter")
			t.check(hits.size()==1 and hits[0].h.get_meta(&"pair")==ORDER and mark.has("quiet")
					and mark.get("pressure")==f.get_instance_id() and mark.get("rolled")=="shadow+sound",
					"the real mute chamber lands on the original receipt")
	await Kit.close(self,m)


func test_a_light_strike_turns_the_real_carrier_and_time_ends_it() -> void:
	var m := await duel()
	await lane(m,8.9,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one swept wisp"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var mark: Dictionary = c.told
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(mark.has("turned") and mark.get("exposed")==c.ticket.id and p.vel.angle_to(before)>0.01,"reveal plus real deflection")
		var bent := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(p.vel==bent,"no repeated steering")
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(mark.has("rewound") and not p.in_flight() and hits.is_empty() and not mark.has("paid_off"),"no delegated contact after a rewind")
	await Kit.close(self,m)
