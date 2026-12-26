extends "res://tests/pair_wave_kit.gd"
## Batch D. A pin, a torch, a moved puddle, a quarried block, a line of shards and a twisted wrist.
const BATCH := ["talons", "torch", "lift_water", "quarry", "throughshot", "cold_twist"]
const FORMS := ["bolt","burst","beam","wall","nova","rune","raise","imbue"]
const TorchArt := preload("res://scripts/duel/pairs/torch_art.gd")


func test_every_form_reaches_him() -> void:
	t.eq(Pairs.forms_of(BOOK.talons),FORMS,"all eight C then barb endings are advertised")
	t.eq(Pairs.forms_of(BOOK.torch),FORMS,"all eight C then M endings are advertised")
	t.eq(Pairs.forms_of(BOOK.lift_water),FORMS,"all eight C then wave endings are advertised")
	t.eq(Pairs.forms_of(BOOK.quarry),FORMS,"all eight C then square endings are advertised")
	t.eq(Pairs.forms_of(BOOK.throughshot),FORMS,"all eight C then spiral endings are advertised")
	t.eq(Pairs.forms_of(BOOK.cold_twist),FORMS,"all eight C then triangle endings are advertised")
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_jittered_bolts_reach_the_pair_without_preselecting_strokes() -> void:
	# The form sweeps use practised hands. These are independent first
	# attempts in fresh duels, without reading ahead or replacing a stroke.
	for id: String in BATCH:
		var symbols: Array = BOOK[id]
		var payload := GlyphBank.school_of(symbols[-1])
		for i in 3:
			var m := await plain()
			await lane(m, 6.0)
			var seed_id := 12 + i * 12
			var pen := Guide.GuidePen.new(seed_id)
			var tilt: float = [0.0, -4.0, 7.0][i]
			pen.direction = Picker.flick(symbols[-1]).rotated(deg_to_rad(tilt))
			var noise := 0.16 + 0.12 * i
			var path := pen.draw({"symbols": symbols, "ending": "bolt", "size": 0.21 + 0.02 * i,
				"speed": 1.12 + 0.12 * i, "noise": noise, "comma_s": 0.55, "events": true, "hz": HZ,
				"screen": get_viewport().get_visible_rect().size})
			var ci := m.court.caster
			await draw(m.court, path, ci.wand_hand())
			if ci.charged():
				await tap(m.court, ci.wand_hand())
			var ev: CastEvent = m.casters[0].last_event
			var u := pairs_of(m)
			var cast: Variant = u.last if is_instance_valid(u) else null
			var got := "none"
			if ev != null and ev.spec != null:
				got = "%s+%s/%s" % [ev.spec.subject, ev.spec.payload, ev.spec.form]
			var ok: bool = ev != null and ev.stroke != null and ev.spec != null and ev.spec.subject == "telekinesis" \
				and ev.spec.payload == payload and ev.spec.form == "bolt" and ev.mana_before > ev.mana_after \
				and is_instance_valid(cast) and cast.ev == ev
			var trial := "%s seed=%d noise=%.2f tilt=%.0f got=%s" % [id, seed_id, noise, tilt, got]
			print("WAVE_D_FIRST_TRY %s launched=%s" % [trial, ok])
			t.check(ok, "first pass must release the paid pair, " + trial)
			await Kit.close(self, m)


func test_the_pin_makes_three_parallel_shallow_cuts() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var cuts := []
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,_part: VoxelPart,_res: Dictionary) -> void:
		if who==f and h.kind=="cut" and h.get_meta(&"pair","")=="telekinesis+blades":
			cuts.append(h))
	var c := await cast_pair(m,BOOK.talons,"bolt",f.torso.global_position)
	if t.check(c!=null,"a drawn C then barb becomes Talons"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke!=null and c.ev.mana_before>c.ev.mana_after and c.ev.spec.subject=="telekinesis"
			and c.ev.spec.payload=="blades","the two glyphs were read and paid for in that order")
		if t.check(await until(HZ,func(): return told.has("pinned")),"the palm closed"):
			await Kit.steps(self,4)
			t.check(f.slow_timer>0.0 and f.slow_factor<=0.01 and m.wizard(1).hauled.is_empty(),
				"pinned in place without hauling the arm")
			t.check(await until(HZ,func(): return cuts.size()==3),"three separate queued cutting strokes")
			if cuts.size()==3:
				var axis := SpellHits.edge_of(cuts[0])
				t.check(axis.is_normalized(),"a real cutting edge")
				for h: HitEvent in cuts:
					t.check(not h.can_sever and SpellHits.edge_of(h).is_equal_approx(axis),"parallel and cannot sever")
				t.check(c.left_for(f)>=0.0,"all cuts share one impact budget")
			t.check(await until(HZ,func(): return told.has("paid_off")),"a single shove on release")
			t.eq(told.get("cuts",0),3,"no repeated cuts from a Bolt")
	await Kit.close(self,m)


func test_earth_blunts_the_edges_and_arcane_breaks_the_grip() -> void:
	for counter: String in ["arcane","earth"]:
		var m := await plain()
		await lane(m,6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK.talons,"bolt",f.torso.global_position)
		if t.check(c!=null,"draw the pair"):
			var told: Dictionary = c.told
			if t.check(await until(HZ,func(): return told.has("pinned")),"a counter can answer the closing hand"):
				var grip: Node = c.swipes[0].grip
				pairs_of(m).touch(counter,"blunt",f.torso.global_position,4.0)
				if counter=="arcane":
					t.check(told.has("dispelled") and grip.done,"Arcane opens the hand")
				else:
					t.check(told.has("blunted") and not grip.done,"Earth spares the skin but leaves the grip")
				await Kit.steps(self,HZ)
				t.eq(told.get("cuts",0),0,"no cuts after the counter")
		await Kit.close(self,m)


func test_a_raised_ward_stops_the_rivals_hand() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.talons)
	if t.check(c!=null and c.thrown.size()==1,"the opponent drew and fired Talons"):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		await Kit.steps(self,HZ)
		t.check(p.ward_hit and p.ward_f==m.wizard(0).f.get_instance_id(),"the palm made contact with this Ward")
		t.check(not told.has("pinned") and not told.has("cuts") and not told.has("paid_off"),"no grip through the Ward")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_burst_rakes_without_seizing() -> void:
	var m := await plain()
	await lane(m,2.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.talons,"burst",f.torso.global_position)
	if t.check(c!=null,"a short burst"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.get("cuts",0)==3 and not told.has("pinned"),"three short rakes, no pin")
	await Kit.close(self,m)


func _wood(m: DuelMatch) -> Breakable:
	# Clear of the real marble column at (-3, 3.5).
	var screen := m.court.add_wood_screen(foot_of(m.wizard(0).f) + Vector3(1.7, 0, 1.45), 0.0)
	await Kit.steps(self, 3)
	return screen


func test_talons_cannot_end_a_duel_with_a_chest_hit() -> void:
	var m := await duel()
	await lane(m,7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.talons,"bolt",f.torso.global_position-UP*0.12)
	if t.check(c!=null,"a low shot at the centre of the chest"):
		var told: Dictionary = c.told
		await until(10*HZ,func(): return not f.alive)
		t.check(told.get("cuts",0)==3,"all three tines actually landed")
		t.check(f.alive and f.blood>50.0,"no lethal or delayed bleeding from one rake, blood %.1f" % f.blood)
	await Kit.close(self,m)


func test_torch_silhouette_changes_with_fuel_and_tumbles() -> void:
	var silhouettes := []
	for kind: String in ["ember", "wood", "paper"]:
		var shape := TorchArt.flying(0.10, 19.0, kind)
		var geometry := shape.map(func(cube): return [cube[0], cube[1]])
		t.check(not silhouettes.has(geometry), "distinct geometry without colour for " + kind)
		t.check(geometry.size() > 30 and geometry.size() < 240, "bounded carrier geometry")
		silhouettes.append(geometry)
	var spun := TorchArt.flying(0.24, 19.0, "wood")
	t.check(silhouettes[1] != spun.map(func(cube): return [cube[0], cube[1]]), "the flying brand tumbles")


func test_torch_steals_a_real_slat_and_the_other_seat_returns_it() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var screen := await _wood(m)
	var hp := screen.hp
	var foe := m.wizard(1).f
	var c := await cast_pair(m, BOOK.torch, "bolt", foe.torso.global_position)
	if t.check(c != null, "C then M is cast"):
		var told: Dictionary = c.told
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after and c.ev.spec.subject == "telekinesis"
			and c.ev.spec.payload == "fire", "a paid, drawn Torch in that order")
		t.check(told.get("plucked", -2) == screen.pid and screen.hp < hp, "a real piece of nearby cover taken")
		if t.check(await until(HZ, func(): return told.has("landed")), "the slat lies burning"):
			t.check(told.get("lit") == foe and told.get("paid_off") == foe, "the blunt hit lights the struck wizard")
			var stick: Dictionary = c.fallen[0]
			var remaining: float = stick.left
			var after := screen.hp
			t.check(c.hazard(stick.at).is_finite(), "a burning brand is a hazard")
			# The first impact can knock the defender down behind the low wall.
			t.check(await until(3 * HZ, func(): return foe.state == "stand" and foe.torso.global_position.y>0.95),
				"the defender regains their footing while the slat burns")
			var reply := await rival_casts(m, BOOK.torch)
			if t.check(reply != null, "the other wizard drew Torch"):
				t.check(told.get("taken", -2) == screen.pid and reply.told.get("reclaimed", -3) == screen.pid,
					"the opposing hand took the same piece")
				t.check(stick.left < remaining and screen.hp == after, "no new fuel and no fresh chip")
				var answered: Dictionary = reply.told
				t.check(await until(2 * HZ, func(): return answered.has("paid_off")), "the return throw reaches its original owner")
	await Kit.close(self, m)


func test_arcane_drops_the_torch_and_water_quenches_it() -> void:
	var m := await plain()
	await lane(m, 7.0)
	await _wood(m)
	var c := await cast_pair(m, BOOK.torch, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null and c.shots.size() == 1, "one torch in flight"):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.shots[0].piece
		pairs_of(m).touch("arcane", "blunt", p.pos)
		if t.check(told.has("dispelled") and not p.in_flight() and c.fallen.size() == 1, "the hand drops the burning slat"):
			var at: Vector3 = c.fallen[0].at
			t.check((at - p.pos).slide(UP).length() < 0.1, "under the hand")
			pairs_of(m).touch("water", "blunt", at)
			t.check(told.has("quenched") and not c.hazard(at).is_finite(), "water leaves no hazard")
			await Kit.steps(self, HZ)
			t.check(not told.has("lit"), "the original shot never arrives")
	await Kit.close(self, m)


func test_stone_gives_one_weak_ember_and_no_fallen_brand() -> void:
	var m := await plain()
	await lane(m, 6.0)
	for b: Breakable in Breakable.all.duplicate():
		if is_instance_valid(b) and not b.broken and b.kind in ["wood", "paper", "straw", "cloth"]:
			b.away()
	await Kit.steps(self, 3)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.torch, "bolt", f.torso.global_position)
	if t.check(c != null and c.shots.size() == 1, "one ember in a bare room"):
		var told: Dictionary = c.told
		var k: float = c.shots[0].stick.k
		t.check(told.has("ember") and not told.has("plucked") and k < 1.0, "there was no fuel to take")
		if t.check(await until(HZ, func(): return told.has("paid_off")), "the ember still hits"):
			t.check(not told.has("landed") and c.fallen.is_empty(), "no slat appears from bare stone")
			t.check(c.left_for(f) > c.budget * (1.0 - k), "weaker burn within its share")
			if t.check(c.burns.has(f.get_instance_id()), "the ember left a burn"):
				var mark: Dictionary = c.burns[f.get_instance_id()]
				pairs_of(m).touch("water", "blunt", mark.part.global_position)
				t.check(not mark.fx.alight() and c.burns.is_empty(), "water on the wizard ends the burn too")
	await Kit.close(self, m)


func test_torch_does_not_burn_through_a_ward() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.torch)
	if t.check(c != null and c.thrown.size() == 1, "the rival throws a torch"):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		await Kit.steps(self, HZ)
		t.check(p.ward_hit and p.ward_f == m.wizard(0).f.get_instance_id(), "the torch struck this Ward")
		t.check(not told.has("lit") and not told.has("paid_off"), "the Ward catches the hand and flame together")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_real_water_bolt_leaves_a_puddle_that_the_hand_transfers() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var u := pairs_of(m)
	var from := foot_of(m.wizard(0).f) + Vector3(1.35, 0.0, 0.35)
	var foe := m.wizard(1).f
	stone_at(m, from, "water")
	if t.check(await until(HZ, func(): return u.soaked(from)), "a plain Water Bolt really hit the floor"):
		u.touch("lightning", "blunt", from)
		u.touch("ice", "blunt", from)
		var initial: float = u.water_floor.pools[0].left
		var c := await cast_pair(m, BOOK.lift_water, "bolt", foe.torso.global_position)
		if t.check(c != null and c.shots.size() == 1, "C then wave is a real flight"):
			var told: Dictionary = c.told
			t.check(told.has("lifted") and not u.soaked(from), "the old floor dries at release")
			if t.check(await until(HZ, func(): return told.has("laid")), "the lifted water lands"):
				t.check(told.get("drenched") == foe and told.has("conducted"), "the foe gets the wet sheet and its charge")
				t.check(u.soaked(told.laid) and not u.soaked(from) and u.water_floor.pools.size() == 1, "one puddle in its new place")
				var moved: Dictionary = u.water_floor.pools[0]
				t.check(float(moved.left) < initial and moved.charge > 0.0 and moved.chill > 0.0, "remaining life, charge and chill survive")
				u.touch("fire", "burn", told.laid)
				t.check(not u.soaked(told.laid), "fire dries the new floor")
	await Kit.close(self, m)


func test_ice_shatters_the_airborne_sheet_and_arcane_drops_it() -> void:
	for school: String in ["ice", "arcane"]:
		var m := await plain()
		await lane(m, 7.0)
		var u := pairs_of(m)
		var start := foot_of(m.wizard(0).f) + Vector3(0.4, 0, 1.3)
		u.water_floor.lay(start, 0.85, 8.0)
		var c := await cast_pair(m, BOOK.lift_water, "bolt", m.wizard(1).f.torso.global_position)
		if t.check(c != null and c.shots.size() == 1 and c.told.has("lifted"), "a sheet to counter"):
			var told: Dictionary = c.told
			var p: SolidPieces.Piece = c.shots[0].p
			u.touch(school, "blunt", p.pos)
			await Kit.steps(self, HZ)
			if school == "ice":
				t.check(told.has("plate") and told.has("shattered") and told.has("paid_off"), "the plate shatters on him")
				t.check(not told.has("drenched") and u.water_floor.pools.is_empty(), "no water is left to soak him")
			else:
				t.check(told.has("released") and told.has("laid") and not told.has("paid_off"), "the hand dropped it early")
				t.check(not p.in_flight() and (p.pos - told.laid as Vector3).slide(UP).length() < 0.1, "right under the hand")
		await Kit.close(self, m)


func test_the_hand_cannot_take_a_puddle_through_a_screen() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var u := pairs_of(m)
	var here := foot_of(m.wizard(0).f) + Vector3(1.5, 0.0, 0.0)
	var beyond := here + Vector3(0, 0, 1.65)
	m.court.add_wood_screen(here + Vector3(0, 0, 0.8), 0.0)
	await Kit.steps(self, 3)
	u.water_floor.lay(beyond, 1.2, 7.0)
	t.check(u.soaked(beyond) and not u.soaked(here + Vector3(0, 0, 0.6)), "wet ground stops at real cover")
	var c := await cast_pair(m, BOOK.lift_water, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null, "a hand on dry stone"):
		var told: Dictionary = c.told
		t.check(told.has("handful") and u.soaked(beyond), "the screen protects the real pool")
		t.check(await until(HZ, func(): return told.has("drenched")), "a weak handful can still reach the foe")
		t.check(not told.has("laid"), "bare stone never creates a full puddle")
	await Kit.close(self, m)


func test_quarry_chips_real_cover_and_reuses_the_dropped_stone() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var before := {}
	for b: Breakable in m.court.columns + m.court.low_walls:
		before[b.pid] = b.hp
	var victim := m.wizard(1).f
	var c := await cast_pair(m, BOOK.quarry, "bolt", victim.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1, "the C and square send a real stone"):
		var prop: Breakable
		for b: Breakable in m.court.columns + m.court.low_walls:
			if b.pid == c.told.get("chipped", -1):
				prop = b
		if t.check(prop != null and prop.hp < before[prop.pid], "the stone came out of real cover"):
			var hp := prop.hp
			var missing := 0
			for piece: Dictionary in prop._chunks:
				if not piece.alive:
					missing += 1
			t.check(missing > 0, "the cover has a real hole")
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("arcane", "blunt", p.pos)
			t.check(not p.in_flight() and c.told.has("released") and c.laid.size() == 1, "Arcane drops the block")
			var again := await cast_pair(m, BOOK.quarry, "bolt", victim.torso.global_position)
			if t.check(again != null and again.told.has("reused"), "the next hand recovers the block"):
				t.check(prop.hp == hp and not again.told.has("chipped"), "recovery never charges the wall twice")
				var told: Dictionary = again.told
				t.check(await until(HZ, func(): return told.has("paid_off") and told.has("landed")), "a shove and ammunition at the new impact")
	await Kit.close(self, m)


func test_air_can_blow_the_thrown_block_off_course() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.quarry, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1, "a stone to deflect"):
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel
		var told: Dictionary = c.told
		pairs_of(m).touch("air", "blunt", p.pos + UP * 0.1)
		t.check(told.has("deflected") and old.angle_to(p.vel) > 0.32 and is_equal_approx(old.length(), p.vel.length()),
			"the gust changes course without adding power")
		await Kit.steps(self, HZ)
		t.check(not told.has("struck"), "the deflected block misses the target")
	await Kit.close(self, m)


func _stone_screen(m: DuelMatch, foot: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2, 2.7, 2.6)
	var wall := Breakable.make(m.court, "ac_low_wall", "stone", foot, 0.0, shape, UP * 1.35, [], {}, false)
	await Kit.steps(self, 3)
	return wall


func test_throughshot_hits_the_back_only_with_nearby_stone() -> void:
	for close: bool in [true, false]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		await _stone_screen(m, foot_of(f) + Vector3.RIGHT * (1.16 if close else 3.9))
		var c := await cast_pair(m, BOOK.throughshot, "bolt", f.torso.global_position)
		if t.check(c != null, "a C and a spiral throw the object"):
			var told: Dictionary = c.told
			if t.check(await until(HZ, func(): return told.has("broke")), "the ring opens at contact"):
				t.check(told.has("paid_off") and not c.chips.is_empty(), "the body is shoved and fragments fly")
				for chip: Dictionary in c.chips:
					t.check(chip.dir.dot(c.ev.aim_dir) > 0.95, "the fragments start in a narrow forward spray")
				await Kit.steps(self, HZ)
				t.check(told.has("rebound") == close and told.has("in_back") == close,
					"the near wall can return fragments, the distant wall cannot")
		await Kit.close(self, m)


func test_throughshot_stops_at_cover_or_a_broken_grip() -> void:
	for dispel: bool in [false, true]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		if not dispel:
			await _stone_screen(m, foot_of(f) - Vector3.RIGHT * 1.45)
		var c := await cast_pair(m, BOOK.throughshot, "bolt", f.torso.global_position)
		if t.check(c != null and c.thrown.size() == 1, "one object to intercept"):
			var told: Dictionary = c.told
			if dispel:
				pairs_of(m).touch("arcane", "blunt", c.thrown[0].pos)
			await Kit.steps(self, HZ)
			t.check(told.has("dispelled" if dispel else "caught_by_cover"), "a physical counter stopped it")
			t.check(not told.has("broke") and not told.has("paid_off"), "no invisible spray through a wall")
		await Kit.close(self, m)


func test_the_twisted_arm_turns_a_real_bolt_behind_him() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var w := m.wizard(0)
	var ci := m.court.caster
	var wand := w.held_wand()
	var start := Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
	t.check(wand != null and (w.tip() - w.f.torso.global_position).dot(start) > 0.0, "the wand starts in front")
	var c := await rival_casts(m, BOOK.cold_twist)
	if t.check(c != null, "the rival drew C then triangle"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("reversed")), "the hand turned and froze the wand"):
			var facing := Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
			var caster: Caster = m.casters[0]
			t.check(caster._twist_direction().dot(facing) < -0.9, "the locked wand is facing backwards")
			var path := pair_stroke(m, ["M"], "bolt", 0.19)
			await draw(m.court, path, ci.wand_hand())
			if t.check(ci.charged(), "the affected hand can still draw Fire"):
				# Measure the live rigid body, independently of the outgoing event's aim.
				var reach := (w.tip() - w.f.torso.global_position).dot(facing)
				var axis := (w.tip() - wand.grip_world()).normalized().dot(facing)
				t.check(w.held_wand() == wand and reach < 0.0 and axis < -0.25,
					"the physical wand sweeps behind the shoulder (tip %.2f m, axis %.2f)" % [reach, axis])
				aim_at(m, m.wizard(1).f.torso.global_position)
				var forward := Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
				await tap(m.court, ci.wand_hand())
				var ev := caster.last_event
				t.check(ev != null and ev.spec.subject == "fire" and ev.spec.form == "bolt" and ev.aim_dir.dot(forward) < -0.9
					and ev.mana_before > ev.mana_after and (ev.tip - w.f.torso.global_position).dot(forward) < 0.0,
					"his real paid Fire Bolt leaves over his shoulder")
			t.check(await until(2 * HZ, func(): return not w.f.has_meta(&"cold_twist")), "thaw restores ordinary aim")
			t.check(await until(HZ, func(): return (w.tip() - w.f.torso.global_position).dot(facing) > 0.0),
				"the wand comes forward again after thawing")
	await Kit.close(self, m)


func test_free_hand_and_element_counters_to_the_twist() -> void:
	for counter: String in ["arcane", "fire", "swap"]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var w := m.wizard(0)
		var side := w.wand_side()
		var c := await rival_casts(m, BOOK.cold_twist)
		if t.check(c != null, "the rival threw the frost hand"):
			var told: Dictionary = c.told
			if t.check(await until(HZ, func(): return told.has("turning")), "the hand reaches the wand"):
				if counter == "arcane":
					pairs_of(m).touch("arcane", "blunt", told.turning.global_position)
					await Kit.steps(self, HZ)
					t.check(told.has("dispelled") and not told.has("froze") and not w.f.has_meta(&"cold_twist"),
						"Arcane interrupts the wind-up before ice sets")
				elif t.check(await until(HZ, func(): return told.has("reversed")), "the frost set around the old wand arm"):
					if counter == "fire":
						pairs_of(m).touch("fire", "burn", told.turning.global_position)
						t.check(told.has("thawed") and not w.f.has_meta(&"cold_twist"), "fire releases the wrist immediately")
					else:
						t.check(m.court.caster.swap_hand(), "a real hand swap can start")
						await Kit.steps(self, HZ / 2)
						t.check(w.wand_side() != side and w.f.has_meta(&"cold_twist") and m.casters[0]._twist_direction().is_zero_approx(),
							"the new wand hand is free even while the old one is locked")
		await Kit.close(self, m)
