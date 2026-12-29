extends "res://tests/aperture_kit.gd"
const ID := "whisper_back"
const ORDER := "shadow+psychic"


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
		foe.facing = PI * 0.5
		t.eq(offer.call(), "", "wait for a turned back at range")
		foe.facing = -PI * 0.5
		t.eq(offer.call(), "bolt", "unwatched at range")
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
	if is_instance_valid(c) and form == "rune":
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
	if is_instance_valid(c) and ending == "rune":
		_look(m,false)
	return c


func test_paid_touch_unseen_only_and_light_clears() -> void:
	for seen: bool in [true,false]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.4,5.0)
		var f := m.wizard(1).f
		_look(m,seen)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			_look(m,seen)
			if t.check(await until(HZ, func():return marks.has("pressure")), "either direction earns one blow"):
				t.eq(marks.has("watched"),seen,"use the view at impact")
				t.eq(marks.has("whisper"),not seen,"only one orientation earns confusion")
				if not seen and t.check(f.has_meta(&"psychic_step"),"walking is confused"):
					var aim := m.wizard(1).face_yaw
					var step: Vector3 = f.get_meta(&"psychic_step").drive(Vector3.RIGHT)
					t.check(step.x < 0.0 and is_equal_approx(aim,m.wizard(1).face_yaw),"movement only")
					pairs_of(m).touch("light","bolt",f.torso.global_position)
					t.check(not f.has_meta(&"psychic_step") and marks.has("silenced"),"illumination restores direction")
		await Kit.close(self,m)


func test_watched_rune_waits_before_the_turn() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.4,5.0)
	var f := m.wizard(1).f
	var at := f.torso.global_position.slide(UP)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		_look(m,true)
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(is_instance_valid(c) and not c.trap.is_empty() and not marks.has("sprung"), "steady gaze keeps trap quiet")
		_look(m,false)
		t.check(await until(HZ,func():return marks.has("whisper")),"the same paid rune springs on turning")
		t.check(marks.has("pressure") and marks.has("sprung"),"real blow from that trap")
	await Kit.close(self,m)
