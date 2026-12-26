extends "res://tests/duel_a_kit.gd"
## A paid player stroke aimed short of the opponent. Only the outlying
## payload prong can reach him. No direct damage, control or impulse calls.
const Kit := preload("res://tests/duel_c_kit.gd")
const Example := preload("res://tests/test_school_contact.gd")
const Rise := preload("res://scripts/spells/duel_raise.gd")
const Field := preload("res://scripts/duel/school_floor.gd")
const Contact := preload("res://scripts/duel/school_contact.gd")


func _play(a: String,mode: String) -> void:
	var pair := [Grammar.school(a).symbol,Grammar.school("light").symbol]
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
		"round_s":120.0,"final_test_at_s":110.0,"school_symbols":pair})
	if not t.check(await Kit.fight(self,m),"lab opens"):
		await Kit.close(self,m)
		return
	var f := m.wizard(1).f
	f.teleport(Vector3(6,0,-1.5),true)
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	await Kit.steps(self,48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var cs: Caster = m.casters[0]
	var pen := Example.new()
	var stroke := pen._path(m,pair,"raise")
	pen.free()
	if not t.check(stroke!=null,"clean mixed Raise "+str(pair)):
		await Kit.close(self,m)
		return
	await draw(m.court,stroke)
	var feet := RuneTrap.feet_of(f)
	var mark: Vector3 = feet[0]+Vector3.BACK*1.02
	if mode=="miss":
		mark = (feet[0]+feet[1])*0.5 + Vector3.RIGHT*1.02
	mark.y = 0
	if not t.check(cs.charge!=null and cs.fire({"point":mark}),"release on clear stone"):
		await Kit.close(self,m)
		return
	var field: Field
	for child in m.court.get_children():
		if child is Rise and child.spec==cs.last_event.spec:
			field = child.coupling
	if not t.check(field!=null and cs.pool.mana<Tuning.f("mana.max"),"paid field in arena"):
		await Kit.close(self,m)
		return
	var live: Contact = m.court.get_node("PartyMagic").lab.contact
	var before := f.torso.global_position
	var peak := 0.0
	var shift := 0.0
	var pending := false
	var ward := Knockback.rune_ward_check
	if mode=="ward":
		Knockback.rune_ward_check = func(who: Fighter) -> float: return 80.0 if who==f else -INF
	for i in 138:
		await Kit.steps(self,1)
		var delta := f.torso.global_position-before
		peak = maxf(peak,delta.y)
		shift = maxf(shift,delta.slide(Vector3.UP).length())
		if not live.pending.is_empty() and not pending:
			pending = true
			t.check(field.sampled,"secondary branch after warning, outside the native column")
	Knockback.rune_ward_check = ward
	t.check(field.sampled and not field.lines.is_empty(),"one marked sample")
	t.eq(field.replaces,a=="levitation","only the native cast keeps its original column")
	if mode!="hit":
		t.check(not pending and live.last.is_empty(),mode+" prevents any response")
	elif t.check(pending and live.last.get("outcome")=="resolved","branch contacts living opponent"):
		var first: Vector3 = live.last.first
		var second: Vector3 = live.last.reply
		t.check(first.length()+second.length()<=float(live.last.budget)+0.0001,"one paid movement cap")
		t.check(not second.is_zero_approx() and shift>0.01,"real horizontal motion")
		if a=="levitation":
			t.check(first.y>0 and peak>0.01,"rising first beat")
		else:
			t.check(first.is_zero_approx(),"outer lane never duplicates native hit")
	print("   ",a," + light ",mode," peak ",peak," shift ",shift," report ",live.last)
	await Kit.close(self,m)


func test_live_mixed_prongs_hit_miss_and_respect_ward() -> void:
	await _play("levitation","hit")
	await _play("levitation","miss")
	await _play("levitation","ward")


func test_native_raise_branch_spends_only_its_payload() -> void:
	await _play("fire","hit")
