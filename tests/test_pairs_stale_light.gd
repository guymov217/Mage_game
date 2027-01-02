extends "res://tests/root_floor_kit.gd"
const ID := "stale_light"
const ORDER := "light+time"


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


## He is struck, and then goes sideways at a run.
func _fan(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("delayed") and not hits.is_empty()),"ordinary damage at the real release"):
			t.check(not pairs_of(m).blinded(f),"he sees everything")
			# (The blow itself moves him a little: give him the time of a whole fan to stand.)
			for i in (HZ*19/10 if task=="stand" else HZ):
				if task!="stand":
					for p: VoxelPart in f.parts:
						if not p.severed and not p.missing:
							p.linear_velocity = Vector3(0,p.linear_velocity.y,-2.4)
				await Kit.steps(self,1)
			var fan: Node3D = c.fan_of(f)
			if task=="stand":
				t.check(fan==null or fan.figs.size()<=1,"who stands still draws no way")
			elif t.check(fan!=null and fan.figs.size()>=3,"a fan of himself hangs behind him"):
				var third: Dictionary = fan.figs[1]
				t.check((third.at as Vector3).distance_to(f.torso.global_position)>0.5,"well behind where he is")
				if task in ["shot","twice"]:
					var before := hits.size()
					for i in (4 if task=="twice" else 1):
						var at: Vector3 = fan.figs[mini(1,fan.figs.size()-1)].at if not fan.figs.is_empty() else third.at
						# (From the side where no desk of the room stands between.)
						var to := Vector3.RIGHT
						for side: Vector3 in [Vector3.RIGHT,Vector3.LEFT]:
							if c.sees(at-side*0.9,at) and c.sees(at,at-side*1.1):
								to = side
								break
						m.court.solid.spawn({"caster":me,"school":"earth","form":"bolt","mat":"stone_pebble","cast":8446+i,"pos":at-to*0.9,"vel":to*22.0,"g":0.0,"size_m":0.1,"mass_kg":0.9})
						await Kit.steps(self,14)
					t.check(notes.has("late_hit") and hits.size()>before,"a shot at where he was strikes him now")
					t.check(float(notes.get("late_J",99.0))<0.9*22.0*0.34,"at a third: %.1f" % float(notes.get("late_J",0.0)))
					t.check(hits.size()-before<=int(c.cfg.strikes),"two of one cast at most")
				elif task=="clear":
					pairs_of(m).touch("chaos","bolt",f.torso.global_position)
					t.check(notes.has("cleared"),"chaos breaks the fan")
					await Kit.steps(self,3*HZ)
					t.check(not notes.has("folded"),"and nothing folds into him")
				elif task=="retire":
					c.retire()
					t.check(c.fans.is_empty() and not m.court.solid.blade_walls.has(c),"nothing left behind")
				else:
					t.check(await until(3*HZ,func():return notes.has("folded")),"they fold back into him one after another")
	await Kit.close(self,m)


func test_a_fan_of_him_hangs_and_folds() -> void:
	await _fan("fold")


func test_a_shot_at_where_he_was_counts() -> void:
	await _fan("shot")


func test_two_at_most() -> void:
	await _fan("twice")


func test_who_stands_still_draws_nothing() -> void:
	await _fan("stand")


func test_chaos_breaks_the_fan() -> void:
	await _fan("clear")


func test_retirement() -> void:
	await _fan("retire")


func test_my_own_fan_swallows_the_first_shot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.61,5.0)
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",foe.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(await until(HZ,func():return c.told.has("follows")),"a fan follows me"):
		for i in HZ:
			for p: VoxelPart in me.parts:
				if not p.severed and not p.missing:
					p.linear_velocity = Vector3(0,p.linear_velocity.y,-2.4)
			await Kit.steps(self,1)
		var fan: Node3D = c.fan_of(me)
		if t.check(fan!=null and not fan.figs.is_empty(),"it hangs behind me"):
			var whole := _voxels(me)
			m.court.solid.spawn({"caster":foe,"school":"earth","form":"bolt","mat":"stone_pebble","cast":8551,"pos":fan.figs[0].at+Vector3.RIGHT*1.2,"vel":Vector3.LEFT*22.0,"g":0.0,"size_m":0.1,"mass_kg":0.9})
			await Kit.steps(self,16)
			t.check(c.told.has("swallowed") and _voxels(me)==whole,"the shot at it never reaches me")
	await Kit.close(self,m)
