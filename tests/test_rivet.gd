extends "res://tests/pair_wave_kit.gd"
## Rivet. All casts use the ordinary pen, and every follow-up lands on an
## actual part through HitQueue. A wound is opened by a real point hit.
const BATCH := ["rivet"]
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_every_rivet_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_rivet_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_rivet_too() -> void:
	await from_the_other_seat(BATCH)


func _blunt(f: Fighter, p: VoxelPart) -> void:
	var at := ClothKit.face(p,p.global_position-Vector3.RIGHT)
	var h := ClothKit.ev("blunt","earth",at,Vector3.RIGHT*12.0,0.6)
	h.caster_id = 0
	h.can_sever = false
	h.set_meta("bone_safe",true)
	HitQueue.current.push(h,f,p,h.momentum(),at,930,Vector3.RIGHT)
	await Kit.steps(self,4)


func test_one_paid_seal_stores_flow_and_only_the_plugged_part_can_burst() -> void:
	var m := await plain()
	await lane(m,5.8)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.rivet,"bolt",f.torso.global_position)
	if t.check(c != null,"a triangular shard then a hand"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after,"a real paid cast")
		if t.check(await until(HZ,func(): return told.has("lodged")),"a real body contact"):
			var s: RefCounted = c.seals.front()
			var p: VoxelPart = s.part
			var art := []
			c.paint(art)
			t.check(art.size() > 100,"the fingers close on the tail")
			# Put a fresh wound beside the shard before the cap closes.
			ClothKit.strike(f,p,m.wizard(0).f.torso.global_position,"stab","blades",15.0,0.05)
			if t.check(await until(HZ,func(): return told.has("sealed")),"the hand snapped the tail"):
				t.check(s.saved+s.artery > 0.0 and p.bleed+p.artery == 0.0,"the cap really holds back blood")
				t.check(RuneTrap.claim_control(f,0.1),"the hand held no limb")
				var other: VoxelPart = f.arm.L.fore if p != f.arm.L.fore else f.arm.R.fore
				await _blunt(f,other)
				t.check(not told.has("burst") and not s.done,"no burst from the wrong arm")
				var before := p.fracture
				var budget: float = c.budget
				var cap: float = budget*c.cfg.burst_k
				await _blunt(f,p)
				t.check(told.has("burst") and float(told.get("splintered",0.0)) > 0.0,"a queued splinter blow actually landed")
				t.check(float(told.get("splintered",0.0)) <= cap+0.001,"the follow-up stays within its reserved share")
				t.check(p.bleed+p.artery > 0.0 and p.fracture == before and not p.severed,"more blood without advancing a fracture")
				t.check(s.done and not p.has_meta(&"ice_rivet_owner"),"one trigger, no lingering owner")
	await Kit.close(self,m)


func test_arcane_stops_the_hand_but_cannot_undo_a_flush_cap() -> void:
	for early: bool in [true,false]:
		var m := await plain()
		await lane(m,5.5)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK.rivet,"bolt",f.torso.global_position)
		if t.check(c != null,"a drawn rivet"):
			var told: Dictionary = c.told
			if t.check(await until(2*HZ,func(): return told.has("lodged" if early else "sealed")),"the right phase"):
				var s: RefCounted = c.seals.front()
				var p: VoxelPart = s.part
				pairs_of(m).touch("arcane","blunt",s.on.at())
				t.eq(s.done,early,"Arcane breaks only a live grip")
				if not early:
					pairs_of(m).touch("fire","burn",s.on.at())
					t.check(s.done and told.has("melted") and not p.has_meta(&"ice_rivet_owner"),"fire removes a closed plug")
					t.check(p.bleed+0.001 >= float(s.saved) and p.artery+0.001 >= float(s.artery),"the original wound reopens")
				await _blunt(f,p)
				t.check(not told.has("burst"),"no hidden delayed blast after a counter")
		await Kit.close(self,m)


func test_fire_melts_the_actual_shard_in_flight() -> void:
	var m := await plain()
	await lane(m,7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.rivet,"bolt",f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1,"a flying dart"):
		var p: SolidPieces.Piece = c.thrown[0]
		var told: Dictionary = c.told
		pairs_of(m).touch("fire","burn",p.pos)
		t.check(not p.in_flight() and told.has("thawed"),"the dart itself disappeared")
		await Kit.steps(self,HZ)
		t.check(not told.has("lodged"),"no cap beyond the fire")
	await Kit.close(self,m)


func test_ward_stops_the_rivals_ice_before_it_lodges() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.rivet)
	if t.check(c != null,"the opponent casts Rivet"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("lodged") and not told.has("paid_off"),"a raised pane stops the grip")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_rivet_reaches_a_real_creature_through_the_director() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.rivet)
	if t.check(c != null,"a real paid ice and hand cast"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("paid_off")),"ice reaches the toad's skin")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"its own material takes the hit")
	await shut(d)
