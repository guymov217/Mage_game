extends "res://tests/root_floor_kit.gd"
const ID := "listening_vine"
const ORDER := "life+sound"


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


func _site(case_: String) -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="wind" and t.check(not c.thrown.is_empty(),"a real travelling seed"):
			var p: SolidPieces.Piece = c.thrown.front()
			c.gust(p.pos,0.31)
		if t.check(await until(HZ,func():return notes.has("root")),"the pod left a listening sprout"):
			var foot: Vector3 = notes.root
			t.check(c._hears(foot+Vector3.RIGHT*0.11),"the planted stem receives local contact")
			t.check(not c._hears(foot+Vector3.UP*1.15),"a different floor stays private")
			t.check(not c._hears(foot+Vector3.RIGHT*(Tuning.f("combo.life_sound.radius_m")+0.4)),"bounded earshot")
			if case_ in ["fire","blade"]:
				var at := foot+Vector3.UP*0.14
				if case_=="fire":
					c.flame(at,0.34)
				else:
					c.blade(at-Vector3.RIGHT,at+Vector3.RIGHT,0.21)
				t.check(notes.has("severed") and not c._hears(foot),"removing the real stem removes its sensing")
			elif case_=="team":
				var mask := MagisterCam.caster_layer(me.slot)
				t.check(c.layer_for_team()==mask,"a duel rival sees no private trace")
				for body: Fighter in [me,f]:
					body.set_meta(&"duel_side",0)
					body.set_meta(&"duel_players",4)
				t.check(c.layer_for_team()==(mask|MagisterCam.caster_layer(f.slot)),"only the two actual teammate layers")
				t.check(not c.eligible(f),"a teammate cannot set the ear off")
			elif case_=="wind":
				t.check(notes.has("hushed") and not notes.has("stagger") and not notes.has("pop"),"air carries off the pop, the pod still plants")
			elif case_=="move":
				await Kit.steps(self,HZ)
				notes.erase("footstep")
				var ci: CasterInput = m.inputs[1]
				ci.human = false
				aim_at(m,me.torso.global_position,1)
				var before_walk := f.torso.global_position
				ci.move_axis = Vector2(0,1)
				var heard: bool = await until(HZ,func():return notes.has("footstep"))
				ci.move_axis = Vector2.ZERO
				print("ROOT_WALK ",(f.torso.global_position-before_walk).slide(UP).length()," ",f.state," heard ",notes.get("footstep")," sole ",c._sole(f))
				t.check(heard and c._hears(notes.footstep),"real grounded motion leaves a trace")
				c.stop_listening()
				t.check(c.ears.is_empty() and c.traces.is_empty(),"replacing the oldest zone removes private marks")
			else:
				await Kit.steps(self,HZ)
				notes.erase("footstep")
				var before := f.on_ground
				f.on_ground = false
				t.check(not c._sole(f).is_finite(),"feet no longer in contact")
				f.on_ground = before
				for i in 3:
					c._listen()
				t.check(not notes.has("footstep"),"one unchanged position cannot draw more steps")
			await Kit.steps(self,2)
			t.check(hits.size()==1 and not notes.has("silenced"),"steps add neither repeated wounds nor silence")
	await Kit.close(self,m)


func test_real_grounded_displacement_leaves_one_trace() -> void:
	await _site("move")


func test_airborne_or_stationary_has_no_new_trace() -> void:
	await _site("still")


func test_team_only_layers() -> void:
	await _site("team")


func test_fire_removes_the_stem() -> void:
	await _site("fire")


func test_cut_the_stem() -> void:
	await _site("blade")


func test_wind_blows_away_the_pop() -> void:
	await _site("wind")


func _rune_allies(tag: String) -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[tag],"rune",foot)
	if windy_paid(c,tag,"rune") and t.check(not c.trap.is_empty(),tag+" planted a real rune"):
		var notes: Dictionary = c.told
		for body: Fighter in [f,me]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),tag+" waits with no friendly receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),tag+" teammate actually inside")
			for body: Fighter in [f,me]:
				body.remove_meta(&"duel_side")
				body.remove_meta(&"duel_players")
			t.check(await until(HZ,func():return notes.get("sprung")==f),tag+" same paid rune elects a hostile entrant")
			t.check(await until(HZ,func():return notes.has("pressure")),tag+" actual hostile contact")
	await Kit.close(self,m)


func test_a_team_crossing_does_not_trigger_the_listening_rune() -> void:
	await _rune_allies(ID)
