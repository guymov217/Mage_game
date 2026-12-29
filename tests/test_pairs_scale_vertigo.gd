extends "res://tests/aperture_kit.gd"
const LENS := &"scale_vertigo"
const ID := "scale_vertigo"
const ORDER := "size+psychic"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_bot_opportunities() -> void:
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_moving_target() -> void:
	await moving_aperture(ID,ORDER)



func test_next_paid_ground_placement() -> void:
	var baseline := 0.0
	for mode in ["baseline","short","long"]:
		var m := await duel()
		await lane(m,6.0,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		if mode != "baseline":
			var lens := await small_cast(m,ID,aim) if mode == "long" else await cast_pair(m,BOOK[ID],"bolt",aim)
			if windy_paid(lens,ID,"bolt"):
				t.eq(lens.reverse,mode=="long","polarity of paid Size")
				t.check(await until(HZ,func(): return f.has_meta(LENS)),"the initiating hit survives its own receipt")
		var rune := await rival_casts(m,BOOK[ID],"rune")
		if windy_paid(rune,ID,"rune") and t.check(not rune.trap.is_empty(),"physical rune placed"):
			var origin := f.torso.global_position
			var placed: Vector3 = (rune.trap.at-origin).slide(UP)
			var intended: Vector3 = (rune.ev.get_meta(LENS,rune.ev.lock_point)-origin).slide(UP)
			var k := Tuning.f("combo.vertigo.range_mult")
			var scale_k := 1.0 if mode == "baseline" else (k if mode == "short" else 1.0/k)
			print("VERTIGO ",mode," ",intended.length()," -> ",placed.length())
			t.check(intended.length()>3.0 and placed.distance_to(intended*scale_k)<0.08,"actual ground range and azimuth")
			if mode == "baseline":
				baseline = placed.length()
			else:
				t.check(f.has_meta(LENS) and rune.ev.has_meta(LENS),"only the impaired seat applied the correction")
				t.check(placed.length()<baseline if mode=="short" else placed.length()>baseline,"against the unimpaired throw")
		await Kit.close(self,m)


func test_counters_and_retirement() -> void:
	for counter in ["away","light","hit","timeout","retire"]:
		var m := await duel()
		await lane(m,6.0,5.0)
		var f := m.wizard(0).f
		if counter == "away":
			aim_at(m,f.torso.global_position-Vector3.RIGHT*5.0)
		var c := await rival_casts(m,BOOK[ID])
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return notes.has("pressure")),"physical arrival")
			if counter == "away":
				t.check(notes.has("averted") and not f.has_meta(LENS),"look away")
			elif t.check(f.has_meta(LENS),"active before "+counter):
				match counter:
					"light":
						pairs_of(m).touch("light","bolt",f.torso.global_position)
					"hit":
						await Kit.steps(self,24)
						var second := await rival_casts(m,BOOK[ID])
						if windy_paid(second,ID,"bolt") and t.check(second != c,"second paid cast"):
							t.check(await until(HZ,func():return notes.has("cleared_by")),"next physical hit")
							t.eq(notes.get("cleared_by"),"hit","later accepted hit broke it")
					"timeout":
						await Kit.steps(self,ceili(HZ*float(notes.distorted))+2)
					"retire":
						c.retire()
				t.check(not f.has_meta(LENS),"cleared on "+counter)
		await Kit.close(self,m)


func test_direct_bolt_keeps_its_line() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(0).f
	var foe := m.wizard(1).f
	var hits := gravity_hits(m,foe,ORDER)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return f.has_meta(LENS)),"seen"):
		var reply := await cast_pair(m,BOOK[ID],"bolt",foe.torso.global_position)
		if windy_paid(reply,ID,"bolt"):
			t.check(f.has_meta(LENS) and not reply.ev.has_meta(LENS),"no range change on direct release")
			t.check(await until(HZ,func():return hits.size()==1),"straight reply hits the intended man")
	await Kit.close(self,m)


func test_held_ray_and_single_receipt() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		await Kit.steps(self,48)
		t.check(c.held>=0.39 and not c.jet.is_empty() and c.ev.held_fn.call(),"held controller and live lane")
		t.check(hits.size()==1 and f.has_meta(LENS) and c.used.size()==1,"single approved hit and control")
		var ci := m.court.caster
		ci.unpress(ci.wand_hand())
		await Kit.steps(self,4)
		t.check(c.held<0.0 and c.jet.is_empty(),"release ends the lane")
	await Kit.close(self,m)


func test_geometry_at_twelve_metres() -> void:
	await distinct_walls([ID,"waxing","vertigo"])


func test_wardrobe_gaze_without_a_trigger_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		f.teleport(foot_of(me)+Vector3.RIGHT*1.85,true)
		aim_at(m,me.torso.global_position,1)
		t.check(await until(HZ,func():return f.has_meta(LENS)),"staring at the wearer admits one real aura hit")
		t.check(notes.has("pressure") and c.coat<=0.0,"coat spent on contact")
	await Kit.close(self,m)
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var aura := await coat_in_room(d,beast,BOOK[ID])
	if windy_paid(aura,ID,"imbue"):
		var before: int = beast.visual.cell_count()
		var notes: Dictionary = aura.told
		d.wizard.f.teleport(beast.pos().slide(UP)+beast.brain.gaze_axis().slide(UP).normalized()*1.58,true)
		t.check(await until(HZ,func():return notes.has("pressure")),"director accepts the aura")
		t.check(beast.visual.cell_count()<before and not beast.has_meta(LENS),"real damage without seizing a creature's controls")
	await shut(d)


func test_denied_contact_does_not_install_control() -> void:
	var m := await duel()
	await lane(m,7.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"real lens"):
		var piece: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var pending: Dictionary = c._measure_hits.waiting
		var receipt := {}
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
			if p==piece and hit.get("fighter")==f and pending.size()==1:
				receipt["event"] = pending.keys()[0]
				f.untouchable = true)
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, result: Dictionary):
			if who==f and receipt.get("event")==h:
				receipt["denied"] = result.is_empty() or result.get("blocked",false))
		t.check(await until(HZ,func():return receipt.get("denied",false)),"denied between contact and delivery")
		f.untouchable = false
		await Kit.steps(self,5)
		t.check(pending.is_empty() and not f.has_meta(LENS) and not notes.has("pressure") and not notes.has("distorted"),"no stale payment")
	await Kit.close(self,m)


func test_paid_gravity_marker_and_light() -> void:
	for cleanse in [false,true]:
		var m := await duel()
		await lane(m,6.0,5.0)
		var f := m.wizard(0).f
		var c := await rival_casts(m,BOOK[ID])
		if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return f.has_meta(LENS)),"live range effect"):
			if cleanse:
				pairs_of(m).touch("light","bolt",f.torso.global_position)
			var aim := foot_of(f)+Vector3.RIGHT*4.6
			var meteor := await cast_pair(m,BOOK["meteor"],"bolt",aim)
			if windy_paid(meteor,"meteor","bolt") and t.check(not meteor.marks.is_empty(),"paid delayed drop"):
				var start := f.torso.global_position
				var intended: Vector3 = (meteor.ev.get_meta(LENS,meteor.ev.lock_point)-start).slide(UP)
				var actual: Vector3 = (meteor.marks[0].at-start).slide(UP)
				var k := 1.0 if cleanse else Tuning.f("combo.vertigo.range_mult")
				print("VERTIGO meteor light=",cleanse," ",intended.length()," -> ",actual.length())
				t.eq(meteor.ev.has_meta(LENS),not cleanse,"Light restores the next placement")
				t.check(intended.length()>3.0 and actual.distance_to(intended*k)<0.08,"scheduled ground marker")
		await Kit.close(self,m)
