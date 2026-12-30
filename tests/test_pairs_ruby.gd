extends "res://tests/root_floor_kit.gd"
const ID := "ruby"
const ORDER := "blood+alchemy"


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


func _price(c: Node,pen: Caster,before: float) -> void:
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: float in ex.cost_parts.values():
		price *= float(factor)
	var health := price*12.0/16.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("ruby_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price*4.0/16.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _facet(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,before)
		var notes: Dictionary = c.told
		if mode=="close":
			c.felt("life",c.casting_arm().global_position,0.51,1.0,c.ev.tip)
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and hits.is_empty() and not notes.has("ruby"),"closing the price before contact stops the dart")
		elif t.check(await until(HZ,func():return notes.has("ruby")),"an accepted impact mounts one crystal"):
			t.check(Data.material("ruby").get("lasing",false) and c.gem.live(c) and c.gem.mount.kind=="skin","a live facet on the actual uncovered part")
			var p: VoxelPart = c.gem.mount.p
			var local: Vector3 = c.gem.mount.lp
			if mode=="undo":
				c.unmake(c.gem.point(),0.33)
				t.check(notes.has("undone") and c.gem.mount.is_empty() and not p.has_meta(&"ord_ruby"),"reversed Alchemy releases the original part")
			elif mode=="expire":
				await Kit.steps(self,HZ*6)
				t.check(not p.has_meta(&"ord_ruby") and hits.size()==1,"no beam without an actual ray")
			else:
				pen.symbols = BOOK.pinhole.duplicate()
				pen.pool.mana = Tuning.f("mana.max")
				aim_at(m,p.to_global(local))
				await draw_until(m.court,pen,BOOK.pinhole,"bolt",func(first: int) -> Stroke:return pair_stroke(m,BOOK.pinhole,"bolt",0.23,first))
				if t.check(m.court.caster.charged() and is_instance_valid(c) and c.gem.live(c),"another paid hand aims at the moving crystal"):
					var target := p.to_global(local)
					if mode=="dim":
						c.shade(target,0.51)
					aim_at(m,target+Vector3.BACK*2.91 if mode=="miss" else target)
					await tap(m.court,m.court.caster.wand_hand())
					await Kit.steps(self,1)
					var ray: Node = pairs_of(m).last
					if windy_paid(ray,"pinhole","bolt"):
						var light_notes: Dictionary = ray.told
						await Kit.steps(self,5)
						if mode=="hit":
							t.check(notes.get("seared")==f.get_instance_id() and hits.size()==2 and hits.back().h.heat>0.0,"one red beam burns under the facet")
							t.check(not light_notes.has("pressure"),"the white ray did not pay a duplicate contact")
						else:
							t.check(not notes.has("lased") and hits.size()==1,"a missed or darkened facet pays no secondary hit")
	await Kit.close(self,m)


func test_real_followup_ray_replaces_its_white_hit() -> void:
	await _facet("hit")


func test_missing_the_facet_never_lases() -> void:
	await _facet("miss")


func test_shadow_shuts_the_crystal() -> void:
	await _facet("dim")


func test_reverse_alchemy_releases_material() -> void:
	await _facet("undo")


func test_no_passive_second_hit_on_timeout() -> void:
	await _facet("expire")


func test_close_the_price_before_landing() -> void:
	await _facet("close")


func test_a_second_aligned_beat_cannot_pay_both_the_white_and_red_hits() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var red := gravity_hits(m,f,ORDER)
	var white := gravity_hits(m,f,"light+arcane")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ruby")),"a paid facet survived contact"):
			var mounted: VoxelPart = c.gem.mount.p
			var local: Vector3 = c.gem.mount.lp
			# Open the same follow-up book used for the single white ray.
			var pen: Caster = m.casters[0]
			pen.symbols = BOOK.pinhole.duplicate()
			var before: int = pen.events.size()
			var beam := await cast_pair(m,BOOK.pinhole,"beam",mounted.to_global(local),0.23,1)
			if windy_paid(beam,"pinhole","beam") and t.check(pen.events.size()==before+1 and beam.ev==pen.last_event and beam.ev.caster==m.wizard(0),"one new paid beam from the same hand"):
				var paid: int = beam.cast_id
				for i in range(HZ/2):
					if notes.has("held_ray") or not is_instance_valid(mounted):
						break
					aim_at(m,mounted.to_global(local))
					await Kit.steps(self,1)
				m.court.caster.unpress(m.court.caster.wand_hand())
				await Kit.steps(self,4)
				t.check(notes.get("held_ray",-1)==paid and notes.get("seared")==f.get_instance_id(),"the same paid beam reached the actual moving facet twice")
				t.check(red.size()==2 and red.back().h.heat>0.0 and white.is_empty(),"entry and one red burn only")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
