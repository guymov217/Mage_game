extends "res://tests/aperture_kit.gd"
const ID := "hopvine"


func test_refusal_after_solid_contact() -> void:
	var m := await duel()
	await lane(m,7.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one growing seed"):
		var marks: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown.front()
		var initial := Vector2(shot.mass_kg,shot.radius)
		var report := {}
		var tag := c.get_instance_id()
		m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
			if piece==shot and hit.get("fighter")==f and hit.get("first",false):
				report["part"] = hit.part
				report["grown"] = piece.mass_kg > initial.x and piece.radius > initial.y
				print("SEED ",initial," -> ",Vector2(piece.mass_kg,piece.radius)," ",hit.part.part_name)
				f.untouchable = true)
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, result: Dictionary):
			if body==f and h.get_meta(&"measured_cast",0)==tag:
				report["refused"] = report.get("part")==p and body.untouchable and result.get("blocked",false) \
					and float(result.get("dmg",0))==0.0 and result.get("removed",[]).is_empty())
		t.check(await until(HZ,func():return report.has("refused")), "queue reached")
		f.untouchable = false
		await Kit.steps(self,HZ/2)
		t.check(report.get("grown",false) and report.get("refused",false), "real growing carrier refused on its own part")
		t.check(not marks.has("paid_off") and not f.has_meta(&"psychic_step"), "no deferred binding")
	await Kit.close(self,m)


func test_trial_rechecks_summoner_after_the_hit() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"bolt")
	var seen := []
	d.impact_landed.connect(func(_h: HitEvent, beast: Creature, limb: VoxelPart, result: Dictionary, trial: int):
		if beast==a and trial==w.trial and not result.is_empty():
			seen.append(limb.part_name)
			a.memory["summoner"] = d.wizard.f.slot)
	var c := await cast_at(d,a,BOOK[ID])
	if _paid_sweep(w,d.caster,c,ID):
		var marks: Dictionary = c.told
		t.check(await until(2*HZ,func():return not seen.is_empty()),"trial accepted a real shot")
		await Kit.steps(self,10)
		t.check(a.last_spell_id==w.trial and a.visual.cell_count()<w.before,"actual cell loss")
		t.check(not w.affected and not marks.has("pressure") and not a.has_meta(&"psychic_step"),"no stale rider")
	await shut(d)


func test_imbue_stitches_once_and_knows_the_attacker() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.0,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		f.torso.bleed = 1.0
		f.by_name.shinR.bleed = 1.0
		await Kit.steps(self,9)
		t.check(c.coat>0.0 and c.told.has("stitched") and f.torso.bleed==0.0 and f.by_name.shinR.bleed>0.0, "the mantle closes one cut")
	await Kit.close(self,m)
	await windy_sleeve(ID)


func test_live_seed_and_knee_silhouette() -> void:
	var m := await duel()
	await lane(m,7.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one visible carrier"):
		var shot: SolidPieces.Piece = c.thrown[0]
		var lens: Dictionary = shot.get_meta(&"waxing_lens")
		var young: Array = c._picture(c.age,shot.vel.length(),lens)
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("coil")), "coil landed"):
			var grown: Array = c._picture(c.age,shot.vel.length(),lens)
			t.check(grown.size()>30 and float(grown[0][1])>float(young[0][1])*2.0, "seed swells with the physical lens")
			await Kit.steps(self,HZ/4)
			var out := []
			c.paint(out)
			var box := AABB(f.by_name.shinL.global_position,Vector3.ZERO)
			for block: Array in out:
				box = box.expand(block[0])
			t.check(out.size()>100 and box.size.y>0.45 and box.has_point(f.by_name.shinR.global_position), "live spiral surrounds both shins")
			c.retire()
			out.clear()
			c.paint(out)
			t.check(out.is_empty(),"no residual coil on retirement")
	await Kit.close(self,m)


func test_boss_keeps_its_own_movement() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"bolt")
	var c := await cast_at(d,a,BOOK[ID])
	if _paid_sweep(w,d.caster,c,ID):
		var marks: Dictionary = c.told
		t.check(a.boss and await until(2*HZ,func():return _sweep_loss(w,a)), "the guardian takes its own hit")
		t.check(not marks.has("coil") and not marks.has("trip") and not a.has_meta(&"psychic_step"), "no boss immobilization")
	await shut(d)
