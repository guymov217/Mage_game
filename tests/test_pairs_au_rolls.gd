extends "res://tests/aperture_kit.gd"
## Two live casts, displayed in opposite orders. Keep the deliberately
## unreliable tell separate from the school the attack actually chose.
const Draft := preload("res://scripts/duel/pairs/wild_draft.gd")
const Prism := preload("res://scripts/duel/pairs/prismatic_wager.gd")
const RollInk := preload("res://scripts/duel/pairs/reprise_roll.gd")


func _legacy_roll(p: Dictionary, serial: int, seed_: int, metres: float, confidence: float) -> Dictionary:
	var dice := VfxSeed.rng(serial,"size_pool",seed_)
	var far := dice.randf()<smoothstep(1.85,Tuning.f("size.grow_range_m"),metres)
	var pool: Array = p.far if far else p.close
	var school := RollInk.pick(pool,dice)
	var tell := school if dice.randf()<confidence else RollInk.pick(pool,dice,school)
	return {"id":school,"hint":tell,"far":far}


func test_same_ticket_keeps_the_intercept_distribution_and_the_original_tell() -> void:
	var bands: Dictionary = Tuning.value("combo.chaos.range_pools")
	var tell := float(Tuning.value("lab.prismatic_wager").tell)
	for serial in range(1,257):
		var ticket := Prism.issue(bands,serial,83,tell)
		for metres: float in [0.4,3.6,6.7,14.0,0.4]:
			if not t.check(Prism.resolve(ticket,metres)==_legacy_roll(bands,serial,83,metres,tell),
					"same seed, school, tell and range at an actual or intercepted distance"):
				return


func _wall_ticks(st: Stroke) -> int:
	return ceili(maxf(st.released_at,st.times[-1])*HZ)


func _pair_wall_hands(m: DuelMatch) -> void:
	m.casters[1].symbols = BOOK["prismatic_wager"].duplicate()
	for gate: StringName in [&"mark_gate",&"tether_gate"]:
		if m.casters[0].has_meta(gate) and not m.casters[1].has_meta(gate):
			m.casters[1].set_meta(gate,m.casters[0].get_meta(gate))
	var paths := [pair_stroke(m,BOOK["wild_draft"],"wall"),pair_stroke(m,BOOK["prismatic_wager"],"wall")]
	var stop := maxi(_wall_ticks(paths[0]),_wall_ticks(paths[1]))
	var cursors := [1,1]
	for frame in range(1,stop+1):
		for seat in 2:
			var path: Stroke = paths[seat]
			var at := frame - (stop-_wall_ticks(path))
			if at<=0:
				continue
			var ci: CasterInput = m.inputs[seat]
			if at==1:
				ci.press(ci.wand_hand())
			while cursors[seat]<path.size() and path.times[cursors[seat]]<=float(at)/HZ:
				ci.look(path.points[cursors[seat]]-path.points[cursors[seat]-1])
				cursors[seat]+=1
		await Kit.steps(self,1)
	for seat in 2:
		var ci: CasterInput = m.inputs[seat]
		ci.unpress(ci.wand_hand())
	await Kit.steps(self,6)


func _fire_wall(m: DuelMatch, seat: int) -> Node:
	var ci: CasterInput = m.inputs[seat]
	var there := m.wizard(1-seat).f.torso.global_position.slide(UP)
	aim_at(m,there+Vector3.RIGHT*(2.0 if seat==1 else -2.0),seat)
	ci.press(ci.wand_hand())
	await Kit.steps(self,2)
	ci.unpress(ci.wand_hand())
	await Kit.steps(self,2)
	return pairs_of(m).last


func _view(c: Node, id: String, expected: String, seat: int) -> Array:
	if not t.check(is_instance_valid(c) and is_instance_valid(c.actor) and c.ev.slot==seat and c.actor.ev==c.ev
			and c.actor.cast_id==c.cast_id and c.ev.fired_at>c.ev.charged_at and c.home.room.spent(c.ev),
			id+" has one actual actor attached to the fired hand"):
		return []
	var school: String = c.actor.spec.subject if seat==0 else c.actor.spec.payload
	var ink := RollInk.color(expected)
	if not t.check(school==expected and c.settled==c.actor.spec.subject+"+"+c.actor.spec.payload and c.settled_ink==ink,
			id+" material belongs to the selected school"):
		return []
	var original := [c.cast_id,c.actor.get_instance_id(),c.actor.rng.state,c.rng.state,c.tier,c.hint,c.settled,c.settled_ink]
	var child := []
	var crest := []
	var combined := []
	c.actor.paint(child)
	c.paint_roll(crest)
	c.paint(combined)
	t.check(not child.is_empty() and not crest.is_empty() and combined==child+crest,
		id+" shows the real delegated wall and one crest")
	t.check(not crest.is_empty() and crest[0][2]==ink,id+" first crest voxel uses the actual school")
	t.check(c.release_look().light==RollInk.color(c.hint),id+" the separate preview still has the original tell")
	t.check(original==[c.cast_id,c.actor.get_instance_id(),c.actor.rng.state,c.rng.state,c.tier,c.hint,c.settled,c.settled_ink],
		id+" sampling cannot reroll either actor or advance a random stream")
	return combined


func test_two_paid_walls_keep_their_own_colours_under_interleaved_sampling() -> void:
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var book: Dictionary = Tuning.value("lab.wild_draft")
	var match_seed := -1
	for j in range(1,8193):
		var offer := Draft.opening(book.pool,serial,j,book.tell)
		if offer.id=="earth" and offer.hint!=offer.id and offer.tier==1:
			match_seed=j
			break
	if not t.check(match_seed>0,"find a deceptive tell before the match"):
		return
	var m := await duel({"seed":match_seed})
	await lane(m,7.0)
	var before := [m.casters[0].events.size(),m.casters[1].events.size()]
	await _pair_wall_hands(m)
	if t.check(m.inputs[0].charged() and m.inputs[1].charged(),"both pen paths actually charged"):
		var first := await _fire_wall(m,0)
		var second := await _fire_wall(m,1)
		await Kit.steps(self,42)
		if windy_paid(first,"wild_draft","wall") and windy_paid(second,"prismatic_wager","wall"):
			var ticket := Prism.issue(Tuning.value("combo.chaos.range_pools"),second.cast_id,match_seed,float(second.cfg.tell))
			var band := Prism.resolve(ticket,second.ev.tip.distance_to(second.ev.lock_point))
			if t.check(first!=second and first.cast_id==serial and first.hint!="earth" and band.id!="earth"
					and first.actor!=second.actor and first.settled_ink!=second.settled_ink,"distinct live choices"):
				var a := _view(first,"wild_draft","earth",0)
				var b := _view(second,"prismatic_wager",band.id,1)
				for _sample in 3:
					t.check(_view(second,"prismatic_wager",band.id,1)==b,"reverse-order prism sampling")
					t.check(_view(first,"wild_draft","earth",0)==a,"no colour leak from the other hand")
				t.check(second.ticket==ticket and second.tape==band,"no ticket exchange on redraw")
				for seat in 2:
					var paid := 0
					for ev: CastEvent in m.casters[seat].events.slice(before[seat]):
						if ev.mana_after<ev.mana_before or ev.blood_debt>0.0:
							paid+=1
					t.eq(paid,1,"redraw does not charge another spell")
	await Kit.close(self,m)


func test_live_wager_can_only_show_the_band_of_its_paid_carrier() -> void:
	var id := "prismatic_wager"
	var m := await duel({"seed":157})
	await lane(m,9.12,5.0)
	var f := m.wizard(1).f
	var witness := _watch_sweep(pairs_of(m),m.casters[0],f,id,"bolt")
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if not windy_paid(c,id,"bolt") or not _paid_sweep(witness,m.casters[0],c,id):
		await Kit.close(self,m)
		return
	var carrier: SolidPieces.Piece = c.active
	var notes: Dictionary = c.told
	var ticket: Dictionary = c.ticket.duplicate(true)
	var samples := 0
	var sampled := {}
	for _step in range(2*HZ):
		if not is_instance_valid(c) or carrier==null or not carrier.in_flight():
			break
		var band := Prism.resolve(ticket,carrier.pos.distance_to(c.ev.tip))
		var ink := RollInk.color(band.id)
		var picture: Array = c._portrait(0.27,0.0)
		if not t.check(is_instance_valid(c) and c.ticket==ticket and c.active==carrier and c.cast_id==carrier.cast
				and c.settled.is_empty() and carrier.caster==c.source and picture.size()==30
				and picture==c._portrait(0.27,0.0) and picture[1][2]==ink and picture[11][2]==ink
				and picture[21][2]==ink,"all three bands follow one ticket and one physical carrier"):
			break
		samples+=1
		sampled[band.far]=true
		await Kit.steps(self,1)
	if t.check(samples>=2 and sampled.has(false) and sampled.has(true) and notes.has("settled_m") and is_instance_valid(c),
			"one actual journey from the close band through the far band"):
		var chosen := Prism.resolve(ticket,float(notes.settled_m))
		t.check(c.ticket==ticket and c.tape==chosen and c.settled=="size+"+chosen.id
			and c.settled_ink==RollInk.color(chosen.id) and is_instance_valid(c.actor) and c.actor.cast_id==c.cast_id and c.actor.ev==c.ev,
			"the swept contact chooses its own band without issuing another ticket")
		t.check(await until(HZ,func():return witness.affected and witness.landed and witness.struck.has(witness.target)),
			"the same paid shot reaches the opponent")
	await Kit.close(self,m)
