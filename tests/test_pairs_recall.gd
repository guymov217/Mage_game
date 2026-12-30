extends "res://tests/twin_kit.gd"
const ID := "recall"
const ORDER := "space+time"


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


func _return_lane(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	await Kit.steps(self,HZ)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"an honest chime before the snap"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var old := foot_of(f)
		var now := old+Vector3.BACK*0.96
		if task=="arcane":
			c.arcane(q.exit,0.24)
		elif task=="chaos":
			c.felt("chaos",q.exit,0.19,1.0,c.ev.tip)
		elif task!="still":
			if task in ["step","unsafe","wood"]:
				# Move the planted stance too. A foot left behind stretches the pose through the opening.
				_arc_stance(f,now)
			else:
				f.teleport(now,true)
			if task=="rune":
				# The opponent has just left a dangerous tile. The new
				# position is outside the real, still waiting rune.
				var far := RuneTrap.radius_of("fire",0)
				var danger := old+Vector3.FORWARD*maxf(0.0,far-0.08)
				var rune := RuneTrap.carve(m.court,"fire",danger,0,1.0,m.wizard(0).f)
				t.check(is_instance_valid(rune) and rune.state=="wait" and c._unsafe(f,old) and not c._unsafe(f,now),"only the old footprint is hazardous")
			elif task=="wood":
				var block := BoxShape3D.new()
				# Obstruct the returning body's footprint without sealing the floor aperture.
				block.size = Vector3(0.32,0.39,0.32)
				var corner := old+Vector3(0.26,0,-0.26)
				var curb := Breakable.make(m.court,"ac_low_wall","wood",corner,0.0,block,UP*0.195,[],{},false,0.31)
				curb.has_chunk_model = false
				await Kit.steps(self,2)
				t.check(not c._safe(f,now,old),"the new curb obstructs the old body volume")
			elif task=="unsafe":
				t.check(not c._safe(f,now,old+Vector3.DOWN*0.73),"no recall across a fall")
				t.check(not c._safe(f,now,old+Vector3.LEFT*8.0),"no long warp")
		if task in ["chaos","arcane"]:
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and hits.is_empty(),"closed before entry")
		elif t.check(await until(HZ,func():return not hits.is_empty()),"exit-side contact"):
			t.eq(hits.size(),1,"one wound, no replay")
			if task=="still":
				t.check(notes.has("stood") and not notes.has("recalled"),"standing still defeats the passage")
			elif task=="rune":
				t.check(notes.has("refused") and not notes.has("recalled") and foot_of(f).distance_to(old)>0.61,"no recall onto a waiting enemy rune")
				t.eq(q.gate.passes,1,"a refused transit spends no extra body passage")
			elif task=="wood":
				t.check(notes.has("refused") and not notes.has("recalled") and foot_of(f).distance_to(old)>0.61,"new cover occupies the old footprint")
			else:
				t.check(notes.has("recalled") and foot_of(f).distance_to(old)<0.33,"one real crossing back to the recorded place "+str(notes.keys())+" foot="+str(foot_of(f))+" old="+str(old))
				t.eq(q.gate.passes,2,"opening and a single body pass")
				t.check(absf(f.torso.global_position.y-old.y)<1.91,"no falling chute on this order")
	await Kit.close(self,m)


func test_recall_recent_horizontal_step() -> void:
	await _return_lane("step")


func test_hold_ground() -> void:
	await _return_lane("still")


func test_blocked_destination() -> void:
	await _return_lane("wood")


func test_disallow_cliffs_and_long_warps() -> void:
	await _return_lane("unsafe")


func test_arcane_closes_the_exit() -> void:
	await _return_lane("arcane")


func test_chaos_breaks_the_recording() -> void:
	await _return_lane("chaos")


func test_unseen_enemy_rune_vetoes_recall() -> void:
	await _return_lane("rune")
