extends "res://tests/aperture_kit.gd"
const ID := "mute"
const ORDER := "shadow+sound"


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
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_silence_crosses_neither_edge_and_drawing_still_works() -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	var f := m.wizard(0).f
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("pressure") and notes.has("quiet")),"paid wisp touch"):
			var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
			var at: Vector3=notes.quiet
			var away := at+Vector3.LEFT*4.2
			var voice := AudioStreamPlayer3D.new()
			m.court.add_child(voice)
			lens.route(voice,at,-6.0,"cast.draw.core")
			t.check(voice.volume_db < -75.0 and voice.global_position.is_equal_approx(at),"actual 3D gain changes without moving the emitter")
			t.check(lens.mix(m.court,at,away,away).muted and lens.mix(m.court,away,at,at).muted,"the bubble cuts both directions")
			t.check(not lens.mix(m.court,away,away+UP,away).muted and not RuneTrap.takes(f).has("draw"),"outside voices and the wand are free")
			var ci: CasterInput=m.inputs[0]
			ci.press(ci.wand_hand())
			if t.check(ci.drawing,"real hand still draws"):
				ci.look(Vector2(74.0,-44.0))
				t.check(ci.stroke.size()>=2 and m.court.can_read_trace(m.wizard(1),m.wizard(0)),"the stroke is visible")
				pairs_of(m).touch("air","bolt",at)
				lens.route(voice,at,-6.0,"cast.draw.core")
				t.check(is_equal_approx(voice.volume_db,-6.0),"the same emitter recovers its gain")
				t.check(notes.has("aired") and ci.drawing and not lens.mix(m.court,away,at,at).muted,"air opens the bubble without cancelling input")
				ci.cancel()
				ci.unpress(ci.wand_hand())
			voice.queue_free()
	await Kit.close(self,m)


func test_personal_quiet_does_not_take_a_neighbours_footsteps() -> void:
	# Use the actual Imbue-enabled hand and the same stroke as the paid form sweep.
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,4.9,5.0)
	var w := _watch_sweep(pairs_of(m),m.casters[0],m.wizard(1).f,ID,"imbue")
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and _paid_sweep(w,m.casters[0],c,ID):
		t.check(c.coat>0.0 and c.told.has("quiet") and c.clouds.size()==1 and c.clouds[0].host==m.wizard(0).f,
			"the paid quiet chamber follows the wearer")
		var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
		var me := m.wizard(0)
		var at := me.f.torso.global_position
		var away := at+Vector3.LEFT*4.2
		t.check(lens.mix(m.court,at,away,away,"world.step",String(me.name)+"R").muted,"own step")
		t.check(lens.mix(m.court,at,away,away,"cast.draw.core",String(me.name)).muted,"own drawing")
		t.check(not lens.mix(m.court,at,away,away,"world.step",String(m.wizard(1).name)+"R").muted,"another foot at the same place")
		t.check(not lens.mix(m.court,away,at,at,"cast.release",String(m.wizard(1).name)).muted,"wearer can hear the rival")
	await Kit.close(self,m)


func test_only_nova_takes_the_next_start_and_expires() -> void:
	var m := await duel()
	await lane(m,2.35,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("held_voice")),"ripple touched the rival"):
			t.check(RuneTrap.takes(f).has("draw") and not RuneTrap.takes(f).has("step") and not RuneTrap.takes(m.wizard(0).f).has("draw"),"only the rival's next start")
			await Kit.steps(self,HZ)
			t.check(not RuneTrap.takes(f).has("draw"),"free hand despite lingering quiet")
	await Kit.close(self,m)


func test_removing_a_silence_cannot_release_somebody_elses_hush() -> void:
	for replacement: bool in [false,true]:
		var m := await duel()
		await lane(m,2.35,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
		if windy_paid(c,ID,"nova"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("held_voice")),"the live wave reached the rival"):
				var flags: Dictionary = RuneTrap._status[f.get_instance_id()]
				var stamp: float = flags.silenced
				if replacement:
					flags.silenced = stamp+0.41
				c.queue_free()
				await Kit.steps(self,2)
				t.eq(flags.has("silenced"),replacement,"on room teardown only a later claim can survive")
				if replacement:
					t.eq(flags.get("silenced",-1.0),stamp+0.41,"preserve the later deadline")
					flags.erase("silenced")
		await Kit.close(self,m)
