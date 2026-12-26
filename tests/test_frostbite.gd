extends "res://tests/pair_wave_kit.gd"
## The razor is paid and flown through the real room. Follow-ups use the
## actual HitQueue. No damage or freeze is installed directly by a test.
const BATCH := ["frostbite"]
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_every_frostbite_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_frostbite_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_frostbite_too() -> void:
	await from_the_other_seat(BATCH)


func test_a_frozen_cut_is_visible_and_thaws_once_at_normal_flow() -> void:
	var m := await plain()
	await lane(m,5.7)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.frostbite,"bolt",f.torso.global_position)
	if t.check(c != null,"a drawn blade and an ice triangle"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after,"paid cast")
		if t.check(await until(HZ,func(): return told.has("frozen")),"a frozen cut landed"):
			var s: Seam = c.seams.front()
			var p := s.part
			t.check(s.locked and p.frozen_until > VoxelPart.clock(),"immediate stiffness")
			t.check(not RuneTrap.claim_control(f,0.1),"one joint takes the normal control allowance")
			t.check(p.bleed+p.artery < 0.001,"no new flow while frozen")
			await Kit.steps(self,22)
			var art := []
			c.paint(art)
			t.check(art.size() > 65 and c.ice_points().size() == 1,"branching ice visible on the cut line")
			var at := s.on.at()
			pairs_of(m).touch("fire","burn",at)
			t.check(told.has("melted") and s.done and p.frozen_until <= VoxelPart.clock(),"fire frees the joint")
			t.check(not p.has_meta(Seam.MARK),"the seam no longer owns a wound")
			t.check(is_equal_approx(p.bleed,s.saved) and is_equal_approx(p.artery,s.artery),"only the actual cut reopens")
			pairs_of(m).touch("fire","burn",at)
			t.check(is_equal_approx(p.bleed,s.saved) and is_equal_approx(p.artery,s.artery),"no delayed double bleed")
	await Kit.close(self,m)


func test_ice_also_lets_go_on_its_own() -> void:
	var m := await plain()
	await lane(m,5.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.frostbite,"bolt",f.torso.global_position)
	if t.check(c != null,"a paid ice edge"):
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("frozen")),"the edge reaches him"):
			var s: Seam = c.seams.front()
			t.check(await until(HZ*3,func(): return told.has("thawed")),"no permanent freeze")
			t.check(s.done and not s.part.has_meta(Seam.MARK) and s.part.frozen_until <= VoxelPart.clock(),"no owner or lock after thaw")
			t.check(not told.has("snapped") and not s.part.severed,"no spontaneous shatter")
	await Kit.close(self,m)


func test_a_hot_crossing_removes_the_ice_but_not_the_flying_blade() -> void:
	var m := await plain()
	await lane(m,7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.frostbite,"bolt",f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1,"a flying crescent"):
		var p: SolidPieces.Piece = c.thrown.front()
		var told: Dictionary = c.told
		pairs_of(m).touch("fire","burn",p.pos)
		t.check(told.has("stripped") and p.in_flight(),"the blade stays in flight")
		t.check(await until(HZ,func(): return told.has("cut")),"the plain blade still reaches him")
		await Kit.steps(self,12)
		t.check(not told.has("frozen") and not told.has("locked"),"no ice arrives after melting")
	await Kit.close(self,m)


func test_ward_stops_both_the_cut_and_the_frost() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.frostbite)
	if t.check(c != null,"a rival casts Frostbite"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("frozen") and not told.has("paid_off"),"no frozen cut through Ward")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func _hit(f: Fighter, p: VoxelPart, J: float, id: int) -> HitEvent:
	var at := ClothKit.face(p,p.global_position-Vector3.RIGHT)
	var h := ClothKit.ev("blunt","earth",at,Vector3.RIGHT*12.0,J/12.0)
	h.caster_id = 0
	h.normal = -Vector3.RIGHT
	h.spell_name = "bolt"
	HitQueue.current.push(h,f,p,h.momentum(),at,id,Vector3.RIGHT)
	await Kit.steps(self,4)
	return h


func test_a_rune_splits_the_cut_but_only_one_knee_locks() -> void:
	var m := await plain()
	await lane(m,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK.frostbite,"rune",at)
	if t.check(c != null,"a paid snare"):
		var told: Dictionary = c.told
		var cuts: Array = c.seams
		await Kit.steps(self,HZ)
		f.teleport(at,true)
		if t.check(await until(HZ,func(): return cuts.size() == 2) and is_instance_valid(c),"both shins have a real incision"):
			var a: Seam = cuts[0]
			var b: Seam = cuts[1]
			t.check(told.has("sprung") and told.has("cut") and a.part in RuneTrap.shins_of(f) and b.part in RuneTrap.shins_of(f),"the snare reached both real shins")
			t.check(a.part != b.part and a.locked != b.locked,"two cuts share one knee lock")
			t.check(float(c._given.get(f.get_instance_id(),0.0)) <= float(c.budget)+0.001,"one shared blade budget")
			await Kit.steps(self,22)
			var p := a.part if a.locked else b.part
			await _hit(f,p,4.0,941)
			t.check(not p.severed and not told.has("snapped"),"a light hit cannot shatter")
			var h := await _hit(f,p,float(c.cfg.medium_J),942)
			t.check(p.severed and SpellHits.severed_once(h),"a separate active blunt bolt shatters the frozen shin")
			t.check(not (a.part.severed and b.part.severed),"the other knee stays attached")
	await Kit.close(self,m)


func test_only_a_large_active_hit_can_break_the_head_and_never_the_trunk() -> void:
	var cfg: Dictionary = Tuning.value("lab.frostbite")
	var h := ClothKit.ev("blunt","earth",Vector3.ZERO,Vector3.RIGHT*float(cfg.medium_J),1.0)
	h.caster_id = 0
	h.spell_name = "bolt"
	t.check(Seam.breaks(h,false,false,cfg) and not Seam.breaks(h,false,true,cfg),"a medium hit only qualifies against a limb")
	h.velocity = Vector3.RIGHT*float(cfg.large_J)
	t.check(Seam.breaks(h,false,true,cfg) and not Seam.breaks(h,true,false,cfg),"a heavy hit still cannot split the trunk")
	h.school = "blades"
	h.kind = "cut"
	t.check(Seam.breaks(h,false,true,cfg),"a large blade can break a frozen neck")
	h.kind = "blunt"
	h.school = "earth"
	for passive in ["rune","wall","raise","debris","rain","summon"]:
		h.spell_name = passive
		t.check(not Seam.breaks(h,false,false,cfg),"no shatter from "+passive)
	h.spell_name = "bolt"
	SpellHits.set_cast(h,{"severed_part":"shinL"})
	t.check(not Seam.breaks(h,false,false,cfg),"another tooth of the same cast cannot take a second part")


func test_frostbite_reaches_real_creature_skin_through_the_director() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.frostbite)
	if t.check(c != null,"a drawn Frostbite bolt"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("frozen")),"frost on a real section of the toad")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"the director removes matter")
	await shut(d)
