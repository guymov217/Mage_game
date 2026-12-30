extends "res://tests/clutter_kit.gd"
const ID := "spark_skip"
const ORDER := "animation+lightning"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await _moving(ID,ORDER)


func _skip(mode: String) -> void:
	var m := await duel()
	await lane(m,5.89 if mode!="rail" else 13.8,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	if mode=="empty":
		await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		# PairForms replaces the live array when it culls spent bodies.
		if mode=="empty":
			await Kit.steps(self,HZ)
			t.check(notes.has("no_prop") and not notes.has("charges") and (not is_instance_valid(c) or c.thrown.is_empty()) and hits.is_empty(),"no charge without material")
		elif t.check(await until(HZ,func():return notes.has("charges")) and is_instance_valid(c) and not c.thrown.is_empty(),"a real charged object"):
			var p: SolidPieces.Piece = c.thrown.front()
			var start := p.pos
			var speed := p.vel.length()
			var axis := p.vel.normalized()
			if mode in ["earth","necromancy"]:
				c.felt(mode,p.pos,0.37,1.0,c.ev.tip)
			if mode=="rail":
				if t.check(await until(HZ,func():return notes.has("hop")),"the first side change happens in flight"):
					var gap := absf((p.pos-start).dot(axis.cross(UP).normalized()))
					t.check(gap>0.17 and absf(p.vel.length()-speed)<0.02,"a real lateral displacement at constant speed")
					t.check(p.caster==m.wizard(0).f and p.state==SolidPieces.FLY and p.contacts==0,"one body and no fabricated contact")
			elif mode=="necromancy":
				await Kit.steps(self,HZ)
				t.check(notes.has("seized") and hits.is_empty() and not p.in_flight(),"a stolen charge cannot land")
			elif mode=="earth":
				await Kit.steps(self,HZ)
				t.check(notes.has("grounded") and not notes.has("limp") and hits.size()==1 and hits.front().h.charge_e==0.0,"earth removes only the electrical part")
			elif t.check(await until(HZ,func():return notes.has("limp")),"a true wound catches a step"):
				t.check(f.slow_timer>0.0 and f.slow_factor<1.0 and hits.size()==1 and not notes.has("conducted"),"ordinary wood buys one brief limp")
				await Kit.steps(self,HZ)
				t.check(f.slow_timer<=0.0 and _slots(m,0)==0,"no extra seat or permanent control")
	await Kit.close(self,m)


func test_a_seeded_hop_changes_position_without_creating_momentum() -> void:
	await _skip("rail")


func test_wood_buys_a_limp_without_a_chain() -> void:
	await _skip("wood")


func test_earth_grounds_the_discharge_and_leaves_the_real_bench() -> void:
	await _skip("earth")


func test_necromancy_stops_an_incoming_charge() -> void:
	await _skip("necromancy")


func test_empty_room_means_no_projectile() -> void:
	await _skip("empty")


func test_capture_stops_the_old_zigzag_and_hides_the_piece_from_its_counter() -> void:
	var m := await duel()
	await lane(m,9.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not c.thrown.is_empty()),"one physical skip"):
			var p: SolidPieces.Piece = c.thrown.front()
			if t.check(p.in_flight() and c.beats.has(p.id),"the real flight still has its steering record"):
				var v := p.vel
				p.set_meta(&"catcher_hold",m.wizard(1))
				c.tick_extra(1.0/HZ)
				c.felt("earth",p.pos,0.32,1.0,c.ev.tip)
				t.check(not c.beats.has(p.id) and not notes.has("grounded") and p.vel==v,"captured object is no longer steered or grounded by the old hand")
				c.retire()
				t.check(p.in_flight(),"the old hand cannot delete the new owner's flight")
				p.remove_meta(&"catcher_hold")
	await Kit.close(self,m)
