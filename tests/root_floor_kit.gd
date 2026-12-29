extends "res://tests/dark_floor_kit.gd"


func terrain_offer(key: String,crossing: String) -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"bot book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var seen := {"pos":me.pos+Vector3.LEFT*8.7,"vel":Vector3.ZERO,"slot":0,"down":false,"ward":false,"drawing":false,"airborne":false}
		var ask := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,seen):
				if row.pair==key:
					return row.form
			return ""
		t.eq(ask.call(),"bolt","long lane")
		seen.ward = true
		t.eq(ask.call(),"","do not challenge Ward")
		seen.ward = false
		seen.pos = me.pos+Vector3.LEFT*5.0
		t.eq(ask.call(),"beam","a settled target")
		seen.vel = Vector3.RIGHT*4.1
		t.eq(ask.call(),crossing,"read the crossing")
		seen.airborne = true
		t.eq(ask.call(),"","wait for feet to land")
		seen.airborne = false
		seen.pos = me.pos+Vector3.LEFT*2.13
		t.eq(ask.call(),"nova","close rush")
		seen.ward = true
		t.eq(ask.call(),"","hold the charge")
	await Kit.close(self,m)


func root_answer(id: String,key: String,cut: bool) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,8.5,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,key)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and not c.tracks.is_empty() and c.tracks[0].at>=3),"a real moving root"):
			var at: Vector3 = c.tracks[0].pts[2]+UP*0.052
			if id=="root_jack" and not cut:
				# A pitched slab can cover a knot. Aim once, at the first
				# exposed advancing tip, before the crack reaches the rival.
				var exposed := func() -> bool:
					if not is_instance_valid(c) or c.tracks.is_empty() or not hits.is_empty():
						return false
					var line: Dictionary = c.tracks[0]
					var head: Vector3 = line.pts[line.at]
					return not line.lost and c.sees(head+UP*0.56,head+UP*0.075)
				if not t.check(await until(HZ/2,exposed) and not marks.has("paid_off"),
						"a visible live tip ahead of the first contact"):
					await Kit.close(self,m)
					return
				at = c.tracks[0].pts[c.tracks[0].at]+UP*0.14
			if cut:
				var side: Vector3 = c.flat_aim().cross(UP)*0.42
				c.blade(at-side,at+side,0.16)
			else:
				pairs_of(m).touch("fire","burn",at)
			t.check(marks.has("cut" if cut else "burnt"),"the live centreline parted")
			await Kit.steps(self,HZ*2)
			t.check(hits.is_empty() and not marks.has("knot"),"the interrupted front cannot arrive")
	await Kit.close(self,m)


func root_counter(id: String,school: String,event: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var mark := f.torso.global_position
	mark.y = 0.0
	f.teleport(mark+Vector3.FORWARD*4.9,true)
	var c := await cast_pair(m,BOOK[id],"rune",mark)
	if windy_paid(c,id,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		if t.check(is_instance_valid(c) and not c.trap.is_empty() and c.struck.is_empty(),"untouched rune"):
			pairs_of(m).touch(school,"bolt",c.trap.at)
			t.check(c.trap.is_empty() and not notes.has(event),"the root burned before the first foot")
			f.teleport(mark,true)
			await Kit.steps(self,HZ)
			t.check(not notes.has("paid_off"),"no late activation")
	await Kit.close(self,m)
