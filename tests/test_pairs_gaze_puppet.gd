extends "res://tests/glass_rule_kit.gd"
const ID := "gaze_puppet"
const ORDER := "psychic+necromancy"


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
	await glass_rule_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_release_at_a_moving_wizard() -> void:
	await moving_lens(ID,ORDER)


const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")


func test_turned_living_body_lets_the_lens_pass() -> void:
	var m := await duel()
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*7.0,1)
		await Kit.steps(self,HZ)
		t.check(log_.has("passed") and not log_.has("pressure") and hits.is_empty(),"no psychic hit on a turned back")
	await Kit.close(self,m)


func test_facing_living_eyes_take_one_confusion() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		if t.check(await until(HZ,func():return log_.has("confused")),"direct eye contact"):
			t.check(Mind.owns(c,f) and log_.get("brow")==f.head,"one turn attached to the touched brow")
			t.eq(Mind.current(f).drive(Vector3.RIGHT),Vector3.LEFT,"actual voluntary drive reversed")
			await Kit.steps(self,2*HZ)
			t.check(Mind.current(f)==null and not log_.has("puppet"),"bare floor never invents a puppet")
	await Kit.close(self,m)


func test_watched_limb_pauses_resumes_and_is_released_by_life() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.47,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		var p: VoxelPart = f.by_name.forearmL
		var cells := PackedInt32Array()
		for i: int in p.fx.size():
			if p.alive[i] and p.fy[i]<=3:
				cells.append(i)
		f.sever(p,{"removed":[],"severed":[]},cells,true)
		p.global_position = foot_of(f)+Vector3.FORWARD*2.04+UP*0.27
		p.linear_velocity = Vector3.ZERO
		if t.check(await until(HZ,func():return log_.has("driven")),"an actual detached arm under the caster's eyes"):
			var actor: Node = c.dolls[0]
			aim_at(m,m.wizard(0).f.torso.global_position+Vector3.LEFT*6.0)
			await Kit.steps(self,12)
			t.check(not actor.active and log_.has("unwatched") and actor.part==p,"looking away suspends its drive without replacing the limb")
			aim_at(m,p.global_position)
			await Kit.steps(self,5)
			t.check(actor.active and c.taken==1,"the same arm comes back under control")
			pairs_of(m).touch("life","bolt",p.global_position)
			t.check(actor.done and c.dolls.is_empty() and log_.has("dust"),"Life takes that summon slot away")
	await Kit.close(self,m)


func test_light_deflects_the_actual_ripple() -> void:
	var m := await duel()
	await lane(m,7.11,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one moving lens"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(c.told.has("deflected") and p.has_meta(&"unfocused") and p.vel.angle_to(v)>0.01,"a physical change to the travelling lens")
	await Kit.close(self,m)
