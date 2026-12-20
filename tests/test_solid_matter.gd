extends Node
## SPELL MATTER IS SOLID (Guy's order, CLAUDE.md; docs/DESIGN.md "חומר של קסם הוא מוצק"; scripts/spells/solid_pieces.gd).
## Stone and ice pieces, chunks and water fired at a real wizard (the wizard body, 59.3 kg, in the courtyard, on open
## ground) from in front, the sides, above and below, slow to bolt-fast: no piece is ever found inside his body without
## having met it, none goes on past him; every piece that meets him makes exactly ONE blow, through the real hit path
## (HitQueue -> SpellHits -> Knockback + Fighter.apply_hit: he is pushed and loses voxels where it struck); sharp pieces
## lodge and ride their part as he moves, and go with it when it is severed, and leave on a hard knock; big chunks stop
## dead, drop and rest at his feet; fluids splash and soak and never pass. Then the forms: a Stone Burst, a Frost Burst, a
## Water Burst, a stone Bolt and an ice Bolt played through the VFX director on a wizard in the same scene.

var t

const OPEN := Vector3(6.0, 0.0, -5.5)
const AHEAD := Vector3(0, 0, 1)
const CAST0 := 100000            # (the tests' own cast ids: never a director's)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _done(c: Node) -> void:
	c.queue_free()
	Physique.forced = ""
	Engine.time_scale = 1.0


## A wizard at `at` facing the way the pieces come from (they fly along +z), settled a second.
func _wiz(c: Courtyard, at: Vector3, nm := "Victim", facing := -AHEAD) -> Fighter:
	var w := Wizard.spawn(c, at, at + facing * 10.0, Color(0.4, 0.2, 0.2), 1, "ice", nm, "adept")
	await _steps(120)
	return w.f


## Sizes, masses and thicknesses by material (a pebble, a flake, a medium chunk, a Burst's ice shard, a water blob).
const KIT := {
	"stone_pebble": [0.03, 0.07, 0.03], "stone_shard": [0.08, 0.09, 0.025], "stone_chunk": [0.3, 0.45, 0.24], "ice_shard": [0.3, 0.3, 0.07], "water": [0.1, 0.3, 0.1],
}


## One piece of `mat` at `part`'s middle from `dist` m away along `dir` (unit), `speed` m/s; its cast its own.
func _fire(sp: SolidPieces, part: VoxelPart, mat: String, speed: float, dir: Vector3, cast: int, dist := 1.4, school := "") -> SolidPieces.Piece:
	var k: Array = KIT[mat]
	var sc: String = school if school != "" else {"stone_pebble": "earth", "stone_shard": "earth", "stone_chunk": "earth", "ice_shard": "ice", "water": "water"}[mat]
	var target := part.global_position
	return sp.spawn({"mat": mat, "school": sc, "form": "bolt", "cast": cast, "pos": target - dir * dist, "vel": dir * speed,
		"size_m": float(k[0]), "mass_kg": float(k[1]), "thick_m": float(k[2]), "g": 0.0, "leading": "point" if mat in ["stone_shard", "ice_shard"] else "flat"})


## The way into `part`'s face that looks most toward the shooter (who stands at -z).
static func _square_on(part: VoxelPart) -> Vector3:
	var best := AHEAD
	var bd := -2.0
	for ax: Vector3 in [part.global_basis.x, -part.global_basis.x, part.global_basis.z, -part.global_basis.z]:
		var n := ax.normalized()
		if n.dot(-AHEAD) > bd:
			bd = n.dot(-AHEAD)
			best = -n
	return best


static func _dir(yaw_deg: float, pitch_deg: float) -> Vector3:
	return (Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(pitch_deg)) * AHEAD).normalized()


## Every flying piece of `sp` inside a body part's collider after this step (it got in without meeting it): marked `through`.
func _watch(sp: SolidPieces) -> int:
	var space := sp.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	q.collide_with_areas = false
	var n := 0
	for p: SolidPieces.Piece in sp.pieces:
		if p.state != SolidPieces.FLY:
			continue
		q.position = p.pos
		for h: Dictionary in space.intersect_point(q, 4):
			if h.collider is VoxelPart:
				p.through = true
				n += 1
				break
	return n


func test_pieces_never_pass_through_a_wizard_and_each_strikes_once() -> void:
	# Per material a fresh wizard: 15 pieces at him from in front, both sides, above and below, 5 to 34 m/s, at his trunk,
	# head, thigh, shin and forearm (from below only at the trunk and head: the floor is under the rest).
	var shots := [[0.0, 0.0, "torso"], [-40.0, 0.0, "head"], [40.0, 0.0, "thighL"], [0.0, 30.0, "shinR"], [0.0, -35.0, "torso"],
		[25.0, 15.0, "forearmL"], [-25.0, -20.0, "head"]]
	var total := 0
	var met := 0
	var through := 0
	var miss := []
	var beyond := []
	var multi := []
	var outcomes := {}
	var cast := CAST0
	for mat: String in KIT:
		var c := _court()
		var f := await _wiz(c, OPEN)
		var sp := c.solid
		var body_hits := {}
		var first := {}     # piece id -> [body?, part, the part's place then, the contact point, the tick]
		sp.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
			if bool(info.body):
				body_hits[p.id] = int(body_hits.get(p.id, 0)) + 1
			if p.contacts == 1:
				var pt: VoxelPart = info.part
				first[p.id] = [bool(info.body), pt, pt.global_position if pt != null else Vector3.ZERO, info.at, Engine.get_physics_frames(), info.dir])
		var fired := []
		var landed0 := c.hits.landed_n
		for speed: float in [5.0, 16.0, 34.0]:
			for sh: Array in shots:
				var part: VoxelPart = f.torso if String(sh[2]) == "torso" else (f.head if String(sh[2]) == "head" else f.by_name.get(String(sh[2])))
				if part == null or not is_instance_valid(part) or part.severed:
					part = f.torso
				var d := _dir(float(sh[0]), float(sh[1]))
				fired.append(_fire(sp, part, mat, speed, d, cast, 0.9))
				cast += 1
				for s in 24:
					await _steps(1)
					through += _watch(sp)
					# (12 steps after its contact: where it is against the part it struck)
					for p: SolidPieces.Piece in fired:
						var fb: Array = first.get(p.id, [])
						if fb.is_empty() or not bool(fb[0]) or Engine.get_physics_frames() != int(fb[4]) + 12 or p.outcome == "glance":
							continue
						var moved: Vector3 = (fb[1] as VoxelPart).global_position - (fb[2] as Vector3) if is_instance_valid(fb[1]) else Vector3.ZERO
						var past := (p.pos - (fb[3] as Vector3) - moved).dot(fb[5] as Vector3)
						if past > float(KIT[mat][0]) * 0.5 + 0.1:
							beyond.append("%s %s %.0f m/s %.2f m" % [mat, p.outcome, speed, past])
		for s in 120:
			await _steps(1)
			through += _watch(sp)
		for p: SolidPieces.Piece in fired:
			total += 1
			outcomes[p.outcome] = int(outcomes.get(p.outcome, 0)) + 1
			if p.hits > 1 or (int(body_hits.get(p.id, 0)) > 0) != (p.hits == 1):
				multi.append("%s %d hits %d body %d" % [mat, p.id, p.hits, int(body_hits.get(p.id, 0))])
			if p.contacts == 0:
				miss.append("%s %d" % [mat, p.id])
			elif bool((first.get(p.id, [false]) as Array)[0]):
				met += 1
		var with_hit := fired.filter(func(p: SolidPieces.Piece) -> bool: return p.hits == 1).size()
		var merged := 0
		for b: Dictionary in sp.blows:
			merged += int(b.pieces)
		t.eq(merged, with_hit, "%s: the blows sent carry each struck piece once" % mat)
		t.check(c.hits.landed_n - landed0 >= sp.blows.filter(func(b: Dictionary) -> bool: return float(b.J) > 0.0).size(), "%s: and every blow landed through HitQueue (%d)" % [mat, c.hits.landed_n - landed0])
		_done(c)
		await _steps(2)
	t.eq(through, 0, "no flying piece was ever inside his body without meeting it (%d pieces)" % total)
	t.check(miss.is_empty(), "every piece aimed at him met something (%s)" % [miss])
	t.check(met >= int(float(total) * 0.95), "they met HIM first (%d of %d)" % [met, total])
	t.check(beyond.is_empty(), "no piece went on past the point it struck him (%s)" % [beyond])
	t.check(multi.is_empty(), "every piece that met him made exactly one blow, and only those (%s)" % [multi])
	t.check(outcomes.has("lodge") and outcomes.has("snap") and outcomes.has("deflect") and outcomes.has("splash"), "lodge, snap, deflect and splash all happened (%s)" % [outcomes])
	print("solid matter: %d pieces, %d met him first, %d inside unmet; outcomes %s" % [total, met, through, outcomes])


func test_a_blow_pushes_him_and_takes_voxels_where_it_struck() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var tor := f.torso
	var x0 := tor.global_position
	var got := []
	c.hits.landed.connect(func(_ev: HitEvent, _f: Fighter, part: VoxelPart, res: Dictionary) -> void: got.append([part, res]))
	var p := _fire(sp, tor, "stone_chunk", 14.0, AHEAD, CAST0)
	p.mass_kg = 3.0
	await _steps(60)
	t.eq(p.hits, 1, "the chunk struck once")
	t.eq(got.size(), 1, "one blow landed through HitQueue")
	if got.size() == 1:
		var res: Dictionary = got[0][1]
		var at: Vector3 = (res.get("chip", {}) as Dictionary).get("at", Vector3.INF)
		t.check(int((res.get("chip", {}) as Dictionary).get("took", 0)) > 0, "it took voxels (%s)" % [res.get("chip", {})])
		t.check(at.distance_to(sp.blows[0].at) < 0.15, "where it struck (%.3f m from the contact)" % at.distance_to(sp.blows[0].at))
	t.check((tor.global_position - x0).dot(AHEAD) > 0.02, "and it pushed him back along its travel (%.3f m)" % (tor.global_position - x0).dot(AHEAD))
	t.eq(sp.blows.size(), 1, "one blow")
	t.check(not (sp.blows[0].fighter as Fighter).parts.any(func(q: VoxelPart) -> bool: return q.severed), "matter never severs by itself")
	_done(c)


func test_lodged_pieces_ride_their_part_and_go_with_it_when_severed() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var arm: VoxelPart = f.by_name.forearmL
	var thigh: VoxelPart = f.by_name.thighR
	# (square on: the forearm hangs at a slant, and a flake that meets it past 40 degrees glances off, as it should)
	var a := _fire(sp, arm, "stone_shard", 20.0, _square_on(arm), CAST0, 0.5)
	var b := _fire(sp, thigh, "ice_shard", 18.0, _square_on(thigh), CAST0 + 1, 0.8)
	var g := _fire(sp, f.torso, "stone_pebble", 22.0, _square_on(f.torso), CAST0 + 2, 0.8)
	await _steps(30)
	for p: SolidPieces.Piece in [a, b, g]:
		t.check(p.state == SolidPieces.LODGED, "%s lodged (%s %s)" % [p.mat, p.state_name(), p.outcome])
	t.eq(a.part, arm, "the flake is in his forearm")
	t.eq(b.part, thigh, "the ice is in his thigh")
	t.check(b.outcome == "snap", "the 30 cm shard snapped and its tip stayed (%s)" % b.outcome)
	t.check(sp.pieces.any(func(q: SolidPieces.Piece) -> bool: return q.outcome == "snapped_off"), "and the rest of it fell")
	# He is pushed about (a stagger): the pieces ride their parts.
	var rel := {}
	for p: SolidPieces.Piece in [a, b, g]:
		rel[p.id] = p.part.global_transform.affine_inverse() * sp.world_xform(p).origin
	var arm0 := arm.global_position
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "air"
	ev.point = f.torso.global_position
	ev.velocity = AHEAD * 20.0
	ev.mass_kg = 3.0
	ev.can_sever = false
	c.hits.push(ev, f, f.torso, 60.0)   # (a stagger: Knockback's push through the real path)
	await _steps(60)
	var worst := 0.0
	for p: SolidPieces.Piece in [a, b, g]:
		if p.state == SolidPieces.LODGED:
			worst = maxf(worst, (p.part.global_transform.affine_inverse() * sp.world_xform(p).origin - (rel[p.id] as Vector3)).length())
	t.check(arm.global_position.distance_to(arm0) > 0.1, "his arm moved (%.2f m)" % arm.global_position.distance_to(arm0))
	t.check(a.state == SolidPieces.LODGED and g.state == SolidPieces.LODGED, "the stones stayed in him through the stagger (%s, %s)" % [a.state_name(), g.state_name()])
	t.check(worst < 0.001, "each stayed where it struck, in its part's frame (%.4f m)" % worst)
	# The forearm comes off: the flake goes with it, riding it down as it falls (and when the arm lands on the floor, that
	# knock may shake it out: lodge.knock_dv_default, "or he lands on that part").
	f.detach_limb(arm, {"removed": [], "severed": []})
	var y0 := arm.global_position.y
	var y_rode := y0
	var off := 0.0
	var rode := 0
	for i in 90:
		await _steps(1)
		if a.state == SolidPieces.LODGED:
			rode += 1
			y_rode = arm.global_position.y
			off = maxf(off, (arm.global_transform.affine_inverse() * sp.world_xform(a).origin - (rel[a.id] as Vector3)).length())
	t.check(arm.severed, "the forearm is off")
	t.check(a.part == arm or a.state != SolidPieces.LODGED, "the flake is in the severed forearm, not in him")
	t.check(rode >= 30 and y0 - y_rode > 0.3, "it went down with the severed forearm (%d steps, %.2f m)" % [rode, y0 - y_rode])
	t.check(off < 0.001, "riding it where it struck (%.4f m)" % off)
	# A hard knock shakes it out (unless the landing already did): it falls and lies on the floor.
	if a.state == SolidPieces.LODGED:
		arm.apply_central_impulse(Vector3(0, 0, 6.0) * arm.mass)
		await _steps(4)
	t.check(a.state != SolidPieces.LODGED and int(sp.stats.out_knock) >= 1, "a hard knock shook it out (%s)" % a.state_name())
	await _steps(240)
	t.check(a.state == SolidPieces.REST and a.pos.y < 0.3, "and it lies on the floor (%s, y %.2f)" % [a.state_name(), a.pos.y])
	_done(c)


func test_big_chunks_stop_drop_and_rest_at_his_feet() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var shin: VoxelPart = f.by_name.shinL
	var feet := Vector3(f.torso.global_position.x, 0.0, f.torso.global_position.z)
	var ch := [_fire(sp, shin, "stone_chunk", 9.0, AHEAD, CAST0, 1.2), _fire(sp, f.torso, "stone_chunk", 12.0, _dir(20.0, -10.0), CAST0 + 1, 1.2)]
	await _steps(480)
	for p: SolidPieces.Piece in ch:
		t.eq(p.outcome, "deflect", "the chunk stopped on him (no lodge)")
		t.eq(p.hits, 1, "and struck once")
		t.check(p.state == SolidPieces.REST or p.state == SolidPieces.LOOSE, "it lies there (%s)" % p.state_name())
		var flat := Vector3(p.pos.x, 0.0, p.pos.z)
		t.check(p.pos.y < 0.4, "on the floor (y %.2f)" % p.pos.y)
		t.check(flat.distance_to(feet) < 1.1, "at his feet (%.2f m from where he stood)" % flat.distance_to(feet))
		t.check((flat - feet).dot(AHEAD) < 0.45, "not past him (%.2f m on)" % (flat - feet).dot(AHEAD))
	_done(c)


func test_fluids_splash_and_never_pass() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var ws := []
	var i := 0
	for speed: float in [4.0, 15.0, 32.0]:
		for part: VoxelPart in [f.torso, f.head, f.by_name.thighL]:
			ws.append([_fire(sp, part, "water", speed, _dir(-20.0 + 20.0 * float(i % 3), 0.0), CAST0 + i), part])
			i += 1
			await _steps(3)
	await _steps(60)
	for e: Array in ws:
		var p: SolidPieces.Piece = e[0]
		t.eq(p.outcome, "splash", "water splashes (%d)" % p.id)
		t.eq(p.state, SolidPieces.GONE, "and is gone, not past him")
		t.eq(p.contacts, 1, "after one contact")
	var wet := 0
	for part: VoxelPart in [f.torso, f.head, f.by_name.thighL]:
		if Matter.current.read(part).wet > 0.0:
			wet += 1
	t.eq(wet, 3, "the parts it struck are wet")
	_done(c)


## The forms through the VFX director in the scene: the Bursts' pieces and the Bolts' missiles are solid.
func test_bursts_and_bolts_of_matter_strike_with_their_pieces() -> void:
	var c := _court()
	var caster := await _wiz(c, OPEN - AHEAD * 1.7, "Caster", AHEAD)
	var w: Wizard = caster.get_parent()
	var f := await _wiz(c, OPEN, "Dummy")
	var d := VfxDirector.attach(c, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	var sp := c.solid
	var out := {}
	for sc: String in ["earth", "ice", "water"]:
		var tp := f.torso.global_position
		var fx := d.play({"school": sc, "form": "burst", "size": 1, "charge": 1.0, "from": w.tip(), "to": tp, "surface": "body",
			"tip": w.tip, "caster_fighter": caster})
		var through := 0
		var fid := fx.id
		var bj := fx.J * float(BurstFx.dict("burst.hit").J_k)
		var solid_on := false
		var fixed := false
		for s in 360:
			await _steps(1)
			through += _watch(sp)
			if is_instance_valid(fx) and fx.burst != null and fx.burst._released:
				solid_on = solid_on or fx.burst.solid
				fixed = fixed or not fx.burst.contacts.is_empty()
		var ps := sp.of_cast(fid)
		print("burst %s: %d pieces, released %s" % [sc, ps.size(), solid_on])
		var hit := ps.filter(func(p: SolidPieces.Piece) -> bool: return p.hits == 1)
		var lodged := ps.filter(func(p: SolidPieces.Piece) -> bool: return p.outcome in ["lodge", "snap"])
		out[sc] = [ps.size(), hit.size(), lodged.size()]
		t.check(solid_on, "%s Burst: its matter is solid" % sc)
		t.check(ps.size() > 0 and hit.size() > 0, "%s Burst: its pieces struck him (%d of %d)" % [sc, hit.size(), ps.size()])
		t.eq(through, 0, "%s Burst: no piece inside him unmet" % sc)
		t.check(not fixed, "%s Burst: no fixed-frame strike (the pieces are the blows)" % sc)
		var Jsum := 0.0
		for b: Dictionary in sp.blows:
			if int(b.cast) == fid:
				Jsum += float(b.J)
		t.check(Jsum <= bj + 0.001, "%s Burst: its blows within the cast's momentum (%.1f)" % [sc, Jsum])
		if sc == "earth":
			t.check(lodged.size() > 0, "Stone Burst: grit lodged in him (%d)" % lodged.size())
			t.check(ps.any(func(p: SolidPieces.Piece) -> bool: return p.mat == "stone_chunk" and p.hits == 1 and p.outcome == "deflect"), "Stone Burst: a chunk stopped on him")
		if sc == "ice":
			t.check(lodged.size() > 0, "Frost Burst: shards stuck in him (%d)" % lodged.size())
		if sc == "water":
			t.check(hit.all(func(p: SolidPieces.Piece) -> bool: return p.outcome == "splash"), "Water Burst: it splashes")
	for sc: String in ["earth", "ice"]:
		var tp := f.torso.global_position + Vector3(0, 0.05, 0)
		var start := tp + Vector3(-6.0, 0.0, 0.0)   # (from his side: the caster stands in front of him)
		var fx := d.play({"school": sc, "form": "bolt", "size": 1, "charge": 1.0, "from": start, "to": tp, "surface": "body", "hold_frames": 2})
		var fid := fx.id
		var hit := {}
		var mp: SolidPieces.Piece = null
		for s in 300:
			await _steps(1)
			if is_instance_valid(fx):
				if fx.piece != null:
					mp = fx.piece
				if not fx.solid_hit.is_empty() and hit.is_empty():
					hit = fx.solid_hit.duplicate()
					hit["impact"] = fx.beats.has("impact")
		t.check(mp != null and mp.hits == 1, "%s Bolt: its missile struck him once (%s)" % [sc, mp.outcome if mp != null else "none"])
		t.check(bool(hit.get("impact", false)) and bool(hit.get("body", false)), "%s Bolt: its impact played where it met him" % sc)
		var ps := sp.of_cast(fid)
		var lodged := ps.filter(func(p: SolidPieces.Piece) -> bool: return p.state == SolidPieces.LODGED)
		out[sc + "_bolt"] = [ps.size(), lodged.size(), mp.outcome if mp != null else ""]
		t.check(lodged.size() > 0, "%s Bolt: stone in him (%d lodged)" % [sc, lodged.size()])
	print("solid matter forms: %s; lodged on him %d; %s" % [out, sp.lodged_on(f).size(), sp.stats])
	d.clear()
	_done(c)

