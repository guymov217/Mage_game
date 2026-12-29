extends "res://tests/aperture_kit.gd"
const ID := "cloud_spark"
const ORDER := "shadow+lightning"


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
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


const Circuit := preload("res://scripts/duel/pairs/cloud_circuit.gd")


func test_actual_laboratory_wisp_on_a_previous_shared_steam_lane() -> void:
	for mist: bool in [true,false]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.0,5.0)
		var f := m.wizard(1).f
		var p := f.torso.global_position
		var off := (p - m.wizard(0).f.torso.global_position).cross(UP).normalized() * 0.95
		var site := (p + off).slide(UP)
		var matter := m.court.matter
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",site)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			var centre := p.lerp(site,0.5)
			if mist:
				matter.surface._cloud(matter,303,centre)
			else:
				matter.wet_part(f.torso,1.0)
			t.eq(Circuit.linked(c,Circuit.volumes(c),site+UP*0.08,p),mist,"a cloud conducts and a wet body does not")
			var trial := m.court.get_node("PartyMagic").lab as Node
			if t.check(is_instance_valid(c.wire) and trial.wire == c.wire and trial.last_body == c.thrown[0],"one registered lab observer on the real body"):
				t.check(await until(HZ,func(): return notes.has("cover")),"real miss strikes the floor")
				t.check(hits.is_empty() and trial.wire.line.is_empty(),"no extra blow or forward-order thread")
				t.eq(trial.wire.last.get("via",""),"cloud" if mist else "","only steam carries a brake")
				t.eq(notes.has("link"),mist,"one link receipt")
		await Kit.close(self,m)


func test_earth_cancels_a_paid_wall_before_the_crossing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",f.torso.global_position.slide(UP))
	if windy_paid(c,ID,"wall") and t.check(not c.mounts.is_empty(),"thunder bank"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.mounts[c.mounts.size()/2].at
		pairs_of(m).touch("earth","bolt",at)
		t.check(notes.has("ground") and not c.obscures(at,at+UP*0.01),"destroys the charged path")
		await Kit.steps(self,HZ)
		t.check(not notes.has("limp") and not notes.has("pressure"),"no delayed arc from a dead bank")
	await Kit.close(self,m)


func test_ordinary_wisp_in_clear_air_stops_at_contact() -> void:
	var m := await duel()
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func(): return notes.has("limp")),"direct control lands")
		await Kit.steps(self,HZ/4)
		t.check(hits.size()==1 and not notes.has("link"),"one strike with no clear-air link")
	await Kit.close(self,m)


func test_night_flue_is_a_cloud_but_blind_moon_is_only_an_occluder() -> void:
	const SmokeTest := preload("res://scripts/duel/pairs/cloud_circuit.gd")
	for plume: bool in [true,false]:
		# The player-facing Night Flue uses the registered Size then Shadow cast.
		var pair := "dusk_spire" if plume else "blind_moon"
		var m := await lab_match(BOOK[pair])
		await lane(m,10.6 if plume else 8.15,5.0)
		var c := await cast_pair(m,BOOK[pair],"bolt",m.wizard(1).f.torso.global_position)
		if windy_paid(c,pair,"bolt"):
			var notes: Dictionary = c.told
			var tell := "bloom" if plume else "parked"
			if t.check(await until(2*HZ,func():return notes.has(tell)), "a real screen from "+pair):
				# The actual column needs time to rise above the same 1.37 m sample.
				await Kit.steps(self,42 if plume else HZ/4)
				var fields: Array = c.plumes if plume else c.gates
				if not t.check(not fields.is_empty(),pair+" still has its paid screen"):
					await Kit.close(self,m)
					return
				var screen: Dictionary = fields.front()
				if plume:
					t.check(c.height(screen)>1.371,"smoke is physically above the sample")
				else:
					t.check(screen.mode=="park","the optical moon stopped")
				var at: Vector3 = screen.at+UP*1.37 if plume else screen.at
				t.check(c.obscures(at,at+UP*0.001),"both hide the sample")
				t.eq(SmokeTest._inside(c,[c],[],at),plume,"the cloud conducts, a solid optical orb never does")
				var pool: Array = SmokeTest.volumes(c)
				t.check(c in pool[0],pair+" is a live screen in this room")
				t.eq(SmokeTest._inside(c,pool[0],pool[1],at),plume,"same result through the room's live volume list")
				if plume:
					pairs_of(m).touch("air","bolt",at-UP*1.11)
					t.check(notes.has("scattered") and not c.obscures(at,at+UP*0.001),"Air clears the physical smoke column")
					t.check(not SmokeTest._inside(c,[c],[],at),"no residual charge path after the column disperses")
		await Kit.close(self,m)
