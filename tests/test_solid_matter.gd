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


## The watcher: every physics step, right after SolidPieces' own step (before the physics moves the bodies: what the
## pieces were swept against), every piece that is not lodged in a part (flying, loose, skidding, at rest) is checked
## along the whole path it moved this step (every cm from where it was to where it is) against every wizard's parts:
## inside a part's collider, or within a fine voxel's reach of one of its living voxels, is matter inside him. A step in
## which the piece met something (it was put out of what it touched) is checked at where it ended. Counts the steps
## and the deepest, by what the piece was doing.
class Watch:
	extends Node
	var sp: SolidPieces
	var inside := 0
	var worst := 0.0
	var notes := []
	var checked := 0
	var _contacts := {}

	func _ready() -> void:
		process_physics_priority = 6   # (after SolidPieces' 5, before HitQueue's 10 and the physics step)

	func _physics_process(_dt: float) -> void:
		if sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
			return
		var space := sp.get_world_3d().direct_space_state
		var q := PhysicsPointQueryParameters3D.new()
		q.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
		q.collide_with_areas = false
		var parts := []
		for f: Fighter in SolidPieces.fighters():
			for vp: VoxelPart in f.parts:
				if is_instance_valid(vp) and vp.is_inside_tree() and not vp.missing:
					parts.append(vp)
		for p: SolidPieces.Piece in sp.pieces:
			if p.state == SolidPieces.LODGED or p.state == SolidPieces.GONE:
				_contacts[p.id] = p.contacts
				continue
			var met := int(_contacts.get(p.id, -1)) != p.contacts
			_contacts[p.id] = p.contacts
			var from := p.pos if met else p.prev
			var n := clampi(int(ceil(from.distance_to(p.pos) / 0.01)), 1, 64)
			checked += 1
			var deep := 0.0
			var what := ""
			for i in n + 1:
				var x := from.lerp(p.pos, float(i) / float(n))
				q.position = x
				for h: Dictionary in space.intersect_point(q, 4):
					var vp := h.collider as VoxelPart
					if vp != null:
						var lp := vp.global_transform.affine_inverse() * x
						var d := minf(minf(vp.half_ext.x - absf(lp.x), vp.half_ext.y - absf(lp.y)), vp.half_ext.z - absf(lp.z))
						if d > deep:
							deep = d
							what = "collider %s" % vp.part_name
				for vp: VoxelPart in parts:
					if vp.global_position.distance_to(x) > 0.6:
						continue
					if vp.voxels_within(vp.global_transform.affine_inverse() * x, 0.01, 1).size() > 0 and deep < 0.01:
						deep = maxf(deep, 0.01)
						what = "voxels %s" % vp.part_name
			if deep > 0.0:
				inside += 1
				worst = maxf(worst, deep)
				if notes.size() < 12:
					notes.append("%s %d %s %s (%s) %.3f m" % [p.mat, p.id, p.state_name(), p.outcome, what, deep])


func _watcher(sp: SolidPieces) -> Watch:
	var w := Watch.new()
	w.sp = sp
	sp.add_child(w)
	return w


func test_pieces_never_pass_through_a_wizard_and_each_strikes_once() -> void:
	# Per material a fresh wizard: 15 pieces at him from in front, both sides, above and below, 5 to 34 m/s, at his trunk,
	# head, thigh, shin and forearm (from below only at the trunk and head: the floor is under the rest).
	var shots := [[0.0, 0.0, "torso"], [-40.0, 0.0, "head"], [40.0, 0.0, "thighL"], [0.0, 30.0, "shinR"], [0.0, -35.0, "torso"],
		[25.0, 15.0, "forearmL"], [-25.0, -20.0, "head"], [0.0, 0.0, "shinR"], [10.0, 5.0, "upperArmL"]]
	var total := 0
	var met := 0
	var through := 0
	var miss := []
	var others := []
	var excused := 0
	var beyond := []
	var multi := []
	var outcomes := {}
	var cast := CAST0
	for mat: String in KIT:
		var c := _court()
		var f := await _wiz(c, OPEN)
		var sp := c.solid
		var wt := _watcher(sp)
		var body_hits := {}
		var first := {}     # piece id -> [body?, part, the part's place then, the contact point, the tick, dir, note, excused?]
		var aimed := {}     # piece id -> [the part it was aimed at, its place when it was fired]
		var last := {}      # piece id -> what it met last: [contacts, collider, how fast that thing was moving, the piece's speed after]
		sp.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
			var lc: Object = info.get("collider")
			last[p.id] = [p.contacts, (lc as Node).name if lc is Node else "?", (lc as RigidBody3D).linear_velocity.length() if lc is RigidBody3D else 0.0, p.vel.length(), SolidPieces.STATE_NAMES[p.state]]
			if bool(info.body):
				body_hits[p.id] = int(body_hits.get(p.id, 0)) + 1
			if p.contacts == 1:
				var pt: VoxelPart = info.part
				var cn: Object = info.get("collider")
				# (excused when what it met first was a loose piece of him (a chip, his hat: a body, not the floor or a wall),
				# or when the part it was aimed at had moved off its line since it was fired (knocked back, falling))
				var am: Array = aimed.get(p.id, [])
				var moved_off := not am.is_empty() and is_instance_valid(am[0]) and (am[0] as VoxelPart).global_position.distance_to(am[1]) > 0.15
				var exc := (cn is RigidBody3D and not (cn is VoxelPart)) or moved_off
				first[p.id] = [bool(info.body), pt, pt.global_position if pt != null else Vector3.ZERO, info.at, Engine.get_physics_frames(), info.dir,
					"%s %d %s %.0f m/s first met %s%s" % [p.mat, p.id, p.outcome, p.vel.length(), (cn as Node).name if cn is Node else "?", " (excused)" if exc else ""], exc])
		var fired := []
		var landed0 := c.hits.landed_n
		for speed: float in [5.0, 16.0, 34.0]:
			for sh: Array in shots:
				var part: VoxelPart = f.torso if String(sh[2]) == "torso" else (f.head if String(sh[2]) == "head" else f.by_name.get(String(sh[2])))
				if part == null or not is_instance_valid(part) or part.severed:
					part = f.torso
				var d := _dir(float(sh[0]), float(sh[1]))
				fired.append(_fire(sp, part, mat, speed, d, cast, 0.9))
				aimed[(fired.back() as SolidPieces.Piece).id] = [part, part.global_position]
				cast += 1
				for s in 24:
					await _steps(1)
					# (12 steps after its contact: where it is against the part it struck)
					for p: SolidPieces.Piece in fired:
						var fb: Array = first.get(p.id, [])
						if fb.is_empty() or not bool(fb[0]) or Engine.get_physics_frames() != int(fb[4]) + 12 or p.outcome == "glance":
							continue
						var moved: Vector3 = (fb[1] as VoxelPart).global_position - (fb[2] as Vector3) if is_instance_valid(fb[1]) else Vector3.ZERO
						var past := (p.pos - (fb[3] as Vector3) - moved).dot(fb[5] as Vector3)
						if past > float(KIT[mat][0]) * 0.5 + 0.1:
							beyond.append("%s %s %.0f m/s %.2f m" % [mat, p.outcome, speed, past])
		await _steps(120)
		through += wt.inside
		if wt.inside > 0:
			print("inside (%s): %s" % [mat, wt.notes])
		for p: SolidPieces.Piece in fired:
			total += 1
			outcomes[p.outcome] = int(outcomes.get(p.outcome, 0)) + 1
			if p.hits > 1 or (int(body_hits.get(p.id, 0)) > 0) != (p.hits == 1):
				multi.append("%s %d hits %d body %d" % [mat, p.id, p.hits, int(body_hits.get(p.id, 0))])
			var fe: Array = first.get(p.id, [])
			if not fe.is_empty() and bool(fe[0]) and p.outcome == "deflect" and p.state != SolidPieces.GONE:
				# (where a stone that stopped on him came to lie, against the point it struck: it dropped at his feet or
				# came back, it did not go on behind him)
				var hd := Vector3((fe[5] as Vector3).x, 0.0, (fe[5] as Vector3).z)
				if hd.length() > 0.3:
					var past_e := (p.pos - (fe[3] as Vector3)).dot(hd.normalized())
					if past_e > 0.35:
						beyond.append("%s %d deflect came to lie %.2f m on past the point it struck (state %d, last met %s)" % [mat, p.id, past_e, p.state, last.get(p.id, [])])
			if p.contacts == 0:
				miss.append("%s %d" % [mat, p.id])
			elif bool((first.get(p.id, [false]) as Array)[0]):
				met += 1
			elif (first.get(p.id, []) as Array).size() > 7:
				others.append(first[p.id][6])
				if bool(first[p.id][7]):
					excused += 1
		var with_hit := fired.filter(func(p: SolidPieces.Piece) -> bool: return p.hits == 1).size()
		var merged := 0
		for b: Dictionary in sp.blows:
			merged += int(b.pieces)
		t.eq(merged, with_hit, "%s: the blows sent carry each struck piece once" % mat)
		t.check(c.hits.landed_n - landed0 >= sp.blows.filter(func(b: Dictionary) -> bool: return float(b.J) > 0.0).size(), "%s: and every blow landed through HitQueue (%d)" % [mat, c.hits.landed_n - landed0])
		_done(c)
		await _steps(2)
	t.eq(through, 0, "no piece that was not lodged was ever inside his body, along its whole path, flying, loose or at rest (%d pieces)" % total)
	t.check(miss.is_empty(), "every piece aimed at him met something (%s)" % [miss])
	t.check(met + excused >= int(float(total) * 0.95), "they met HIM first (%d of %d, %d more met a loose piece of him or the floor where he no longer stood; the others: %s)" % [met, total, excused, others])
	print("solid matter: first contacts not on him: %s" % [others])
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
		# (up off the floor and away from him: a forearm lying against him would have a level knock taken by the contact,
		# and one knocked straight up drops the flake onto him)
		var away := arm.global_position - f.torso.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else AHEAD
		arm.apply_central_impulse((away * 4.0 + Vector3.UP * 4.5) * arm.mass)
		await _steps(4)
	var ground0 := int(sp.stats.ground)
	t.check(a.state != SolidPieces.LODGED and int(sp.stats.out_knock) >= 1, "a hard knock shook it out (%s)" % a.state_name())
	await _steps(240)
	# (or the tumbling forearm came down on it there: a flake wedged against a part is ground to dust, loose.wedged_contacts)
	var ground_down: bool = a.state == SolidPieces.GONE and int(sp.stats.ground) - ground0 == 1
	t.check((a.state == SolidPieces.REST or ground_down) and a.pos.y < 0.3, "and it lies on the floor (%s, y %.2f)" % [a.state_name(), a.pos.y])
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
	var wt := _watcher(sp)
	var out := {}
	for sc: String in ["earth", "ice", "water"]:
		var tp := f.torso.global_position
		var fx := d.play({"school": sc, "form": "burst", "size": 1, "charge": 1.0, "from": w.tip(), "to": tp, "surface": "body",
			"tip": w.tip, "caster_fighter": caster})
		var in0 := wt.inside
		var fid := fx.id
		var bj := fx.J * float(BurstFx.dict("burst.hit").J_k)
		var solid_on := false
		var fixed := false
		for s in 360:
			await _steps(1)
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
		t.eq(wt.inside - in0, 0, "%s Burst: no piece inside him along its path (%s)" % [sc, wt.notes])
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



## A shin has just moved over stationary rubble. Four consecutive piece IDs
## cover every phase of the old staggered check, regardless of the tick.
func test_resting_rubble_clears_a_shin_on_the_first_step() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var wt := _watcher(sp)
	var shin: VoxelPart = f.by_name.shinR
	var nudged := int(sp.stats.rest_nudged)
	for i in 4:
		var p := _fire(sp, shin, "stone_pebble", 0.0, AHEAD, CAST0 + i, 0.0)
		p.pos += shin.global_basis.y * (float(i) - 1.5) * 0.04
		p.prev = p.pos
		p.hits = 1
		p.state = SolidPieces.REST
	await _steps(1)
	t.eq(int(sp.stats.rest_nudged) - nudged, 4, "every pebble met the shin on the first step")
	t.eq(wt.inside, 0, "no resting pebble inside the shin (%s)" % [wt.notes])
	_done(c)


## A body that moves into matter meets it (verifier's repro): shards and pebbles hang behind him and rubble lies on the
## floor where he falls; he is knocked down backwards through the hanging pieces and onto the rubble. Not one piece is
## ever inside him: the hanging ones strike him as he comes (once each), the rubble is put out from under him.
func test_a_body_moving_into_matter_meets_it() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var wt := _watcher(sp)
	var tor := f.torso.global_position
	var hang := []
	var i := 0
	for y: float in [0.25, 0.0, -0.25, 0.45]:
		for x: float in [-0.12, 0.0, 0.12]:
			var mat := "ice_shard" if i % 2 == 0 else "stone_pebble"
			var k: Array = KIT[mat]
			hang.append(sp.spawn({"mat": mat, "school": "ice" if mat == "ice_shard" else "earth", "form": "bolt", "cast": CAST0 + i,
				"pos": tor + Vector3(x, y, 0.22 + 0.05 * float(i % 3)), "vel": Vector3.ZERO, "basis": SolidPieces.basis_fwd(-AHEAD),
				"size_m": float(k[0]) * (0.6 if mat == "ice_shard" else 1.0), "mass_kg": float(k[1]), "thick_m": float(k[2]), "g": 0.0, "leading": "point"}))
			i += 1
	var rub := []
	for j in 8:
		var mat := "stone_chunk" if j % 3 == 0 else "stone_pebble"
		var k: Array = KIT[mat]
		var at := Vector3(tor.x - 0.3 + 0.2 * float(j % 4), 0.3, tor.z + 0.5 + 0.35 * float(j / 4))
		var p := sp.spawn({"mat": mat, "school": "earth", "form": "burst", "cast": CAST0 + 50 + j, "pos": at, "vel": Vector3.ZERO,
			"size_m": float(k[0]) * (0.5 if mat == "stone_chunk" else 1.0), "mass_kg": float(k[1]), "thick_m": float(k[2]) * 0.5})
		p.hits = 1
		p.state = SolidPieces.LOOSE
		rub.append(p)
	await _steps(90)
	t.check(rub.all(func(p: SolidPieces.Piece) -> bool: return p.state == SolidPieces.REST), "the rubble came to rest on the floor behind him")
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "air"
	ev.point = f.torso.global_position
	ev.velocity = AHEAD * 20.0
	ev.mass_kg = 12.0
	ev.can_sever = false
	c.hits.push(ev, f, f.torso, 240.0)   # (a knockdown backwards, through the real path)
	var y0 := f.torso.global_position.y
	await _steps(300)
	t.check(y0 - f.torso.global_position.y > 0.4, "he went down (the trunk fell %.2f m)" % (y0 - f.torso.global_position.y))
	var met := hang.filter(func(p: SolidPieces.Piece) -> bool: return p.contacts > 0).size()
	t.check(met >= hang.size() / 2, "the hanging pieces met him as he came (%d of %d)" % [met, hang.size()])
	t.check(hang.all(func(p: SolidPieces.Piece) -> bool: return p.hits <= 1), "each struck at most once")
	t.eq(wt.inside, 0, "no piece was ever inside him, hanging, loose or under him (%d checks; %s)" % [wt.checked, wt.notes])
	print("body into matter: met %d of %d, stats %s" % [met, hang.size(), sp.stats])
	_done(c)


## Lodged matter that is let go (evicted from a full part, knocked out) leaves from outside him and falls past him,
## never through his body.
func test_released_matter_leaves_from_outside() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var wt := _watcher(sp)
	var shots := []
	for i in 5:
		shots.append(_fire(sp, f.head, "stone_pebble", 20.0, _dir(-12.0 + 6.0 * float(i), 0.0), CAST0 + i, 0.8))
		await _steps(6)
	for i in 3:
		shots.append(_fire(sp, f.torso, "stone_shard", 22.0, _dir(-10.0 + 10.0 * float(i), -5.0), CAST0 + 10 + i, 0.8))
		await _steps(6)
	await _steps(30)
	var lodged := shots.filter(func(p: SolidPieces.Piece) -> bool: return p.state == SolidPieces.LODGED).size()
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "air"
	ev.point = f.torso.global_position
	ev.velocity = AHEAD * 20.0
	ev.mass_kg = 12.0
	ev.can_sever = false
	c.hits.push(ev, f, f.torso, 240.0)   # (a knockdown: the stones are shaken out)
	await _steps(300)
	t.check(int(sp.stats.evicted) >= 1, "a full head let its oldest pebble go (%d)" % int(sp.stats.evicted))
	t.check(int(sp.stats.out_knock) + int(sp.stats.evicted) >= 2, "and the knockdown shook stones out (%s)" % [sp.stats])
	t.eq(wt.inside, 0, "the released stones left from outside him and never went through him (%d lodged; %s)" % [lodged, wt.notes])
	_done(c)


## Matter that starts a step overlapping something (a loose chunk sunk into the floor, a pebble inside his thigh) is put
## out of it at once: a cast from inside sees nothing, the overlap test does.
func test_matter_starting_inside_is_put_out() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var sp := c.solid
	var wt := _watcher(sp)
	var k: Array = KIT.stone_chunk
	var ch := sp.spawn({"mat": "stone_chunk", "school": "earth", "form": "burst", "cast": CAST0, "pos": OPEN + Vector3(1.5, 0.03, 0.0),
		"vel": Vector3(0.5, -1.0, 0.0), "size_m": float(k[0]), "mass_kg": float(k[1]), "thick_m": float(k[2])})
	ch.hits = 1
	ch.state = SolidPieces.LOOSE
	var thigh: VoxelPart = f.by_name.thighL
	var pk: Array = KIT.stone_pebble
	var pb := sp.spawn({"mat": "stone_pebble", "school": "earth", "form": "bolt", "cast": CAST0 + 1, "pos": thigh.global_position,
		"vel": AHEAD * 3.0, "size_m": float(pk[0]), "mass_kg": float(pk[1]), "thick_m": float(pk[2]), "g": 0.0})
	await _steps(3)
	var floor_y := 0.0
	t.check(ch.pos.y - SolidPieces.reach(ch, Vector3.UP) >= floor_y - 0.005, "the sunk chunk is on the floor, not in it (y %.3f, reach %.3f)" % [ch.pos.y, SolidPieces.reach(ch, Vector3.UP)])
	var lp := thigh.global_transform.affine_inverse() * pb.pos
	var out := absf(lp.x) > thigh.half_ext.x or absf(lp.y) > thigh.half_ext.y or absf(lp.z) > thigh.half_ext.z
	t.check(out or pb.state == SolidPieces.LODGED, "the pebble inside his thigh met it and is out of it (or lodged in it: %s)" % pb.state_name())
	t.eq(pb.hits, 1, "and struck him once")
	await _steps(240)
	t.check(ch.pos.y >= 0.0 and ch.state == SolidPieces.REST, "the chunk lies on the floor (%s y %.3f)" % [ch.state_name(), ch.pos.y])
	t.eq(wt.inside, 0, "nothing inside him (%s)" % [wt.notes])
	_done(c)


## A stone Bolt that meets a wall in front of him strikes the wall, never him: the caller's on_impact (its blow on the
## target it aimed at) is not called, and he takes no blow.
func test_a_stone_bolt_that_meets_a_wall_never_strikes_him() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN, "Dummy")
	var d := VfxDirector.attach(c, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	var sp := c.solid
	var tp := f.torso.global_position
	var start := tp - AHEAD * 5.0
	Breakable.make(c, "sp_wall_stone", "stone", tp - AHEAD * 1.5 - Vector3(0, tp.y, 0), 0.0, Courtyard._box(Vector3(1.6, 2.6, 0.3)), Vector3(0, 1.3, 0), [], {}, false)
	await _steps(2)
	var called := []
	var landed0 := c.hits.landed_n
	for sc: String in ["earth", "ice"]:
		var fx := d.play({"school": sc, "form": "bolt", "size": 1, "charge": 1.0, "from": start, "to": tp, "surface": "body", "hold_frames": 2,
			"on_impact": func(_fx: SpellFx, at: Vector3, _n: Vector3, J: float) -> void: called.append([sc, at, J])})
		for s in 240:
			await _steps(1)
		t.check(fx.piece == null or fx.piece.contacts > 0, "%s Bolt: its missile met something" % sc)
		t.check(not is_instance_valid(fx) or fx.surface != "body", "%s Bolt: what it met is the wall (%s)" % [sc, fx.surface if is_instance_valid(fx) else "gone"])
	t.check(called.is_empty(), "the caller's on_impact was never called (%s)" % [called])
	t.eq(sp.blows.filter(func(b: Dictionary) -> bool: return b.fighter == f).size(), 0, "he took no blow from the stones")
	t.eq(c.hits.landed_n - landed0, 0, "nothing landed on him")
	d.clear()
	_done(c)


## Fit a small shoulder cap to a real wizard for this test. The torso
## owns the shape, but the cap protects the left upper arm. Use a direct
## engine ray as an independent witness for the part and the world point.
func _shoulder_cap(c: Courtyard, f: Fighter) -> Dictionary:
	var trunk := f.torso
	var arm: VoxelPart = f.by_name["upperArmL"]
	var x := signf(trunk.to_local(arm.global_position).x)
	var out := trunk.global_basis.x.normalized() * x
	var center := arm.global_position + out * (arm.half_ext.x + 0.067)
	var size := Vector3(0.036, 0.09, 0.09)
	var caps := []
	for cs: CollisionShape3D in trunk.skin_shapes:
		var span := (cs.shape as BoxShape3D).size
		caps.append([AABB(cs.position - span * 0.5, span), String(cs.get_meta("host", ""))])
	caps.append([AABB(trunk.to_local(center) - size * 0.5, size), String(arm.part_name)])
	trunk.skin_set(caps)
	await _steps(1)
	var begin := center + out * 0.65
	var end := arm.global_position
	var ray := PhysicsRayQueryParameters3D.create(begin, end, SolidPieces.mask())
	var h := c.get_world_3d().direct_space_state.intersect_ray(ray)
	if not t.check(not h.is_empty() and h.collider == trunk and trunk.host_part(int(h.shape)) == arm,
			"physical ray stops on the torso-owned cap above the left upper arm"):
		return {}
	return {"begin":begin, "end":end, "at":h.position, "arm":arm, "out":out}


func test_shard_and_resting_overlap_share_the_visible_arm_surface() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var face := await _shoulder_cap(c, f)
	if face.is_empty():
		_done(c)
		return
	var space := c.get_world_3d().direct_space_state
	var probe := SolidPieces.Piece.new()
	probe.pos = face.begin
	probe.radius = 0.009
	var h := c.solid.sweep(space, probe, face.end - probe.pos)
	t.check(not h.is_empty() and h.collider == face.arm and h.point.distance_to(face.at) < 0.015,
		"shard sweep hits the actual skin of the arm")
	probe.pos = face.at + face.out * 0.004
	var ov := c.solid.overlap(space, probe)
	t.check(not ov.is_empty() and ov.collider == face.arm and ov.point.distance_to(face.at) < 0.015,
		"overlap and flight agree on the arm and face")
	var got := []
	c.hits.landed.connect(func(ev: HitEvent, target: Fighter, part: VoxelPart, _r: Dictionary):
		if target == f:
			got.append([part, ev.point, ev.part]))
	var dir := (face.begin as Vector3).direction_to(face.end)
	var p := _fire(c.solid, face.arm, "stone_shard", 21.0, dir, CAST0)
	await _steps(15)
	t.check(p.hits == 1 and got.size() == 1 and got[0][0] == face.arm and got[0][2] == String(face.arm.part_name)
		and got[0][1].distance_to(face.at) < 0.09, "a flying shard reports one hit on the struck arm")
	_done(c)


func test_beam_and_secondary_arc_end_at_the_first_physical_face() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var face := await _shoulder_cap(c, f)
	if face.is_empty():
		_done(c)
		return
	var h := SpellPhysics.beam_contact(face.begin, face.end)
	if not t.check(not h.is_empty() and h.part == face.arm and h.at.distance_to(face.at) < 0.001,
			"the beam stops on the shoulder and names its arm"):
		_done(c)
		return
	var arc := SpellPhysics._arc_contact(c.solid, face.begin, face.arm, null)
	t.check(not arc.is_empty() and arc.part == face.arm and arc.at.distance_to(face.at) < 0.001,
		"lightning stops at the outer face, not inside the target")
	var got := []
	c.hits.landed.connect(func(ev: HitEvent, target: Fighter, part: VoxelPart, _r: Dictionary):
		if target == f:
			got.append([part, ev.point, ev.part]))
	var rec := SpellPhysics.beam_window(CAST0, "earth", 80.0, 0.1, 21.0, h, {})
	await _steps(3)
	t.check(rec.get("body", false) and got.size() == 1 and got[0][0] == face.arm and got[0][2] == String(face.arm.part_name)
		and got[0][1].distance_to(face.at) < 0.001, "the beam damages the part and point returned by the physics ray")
	var cover := StaticBody3D.new()
	cover.collision_layer = VoxelPart.LAYER_WORLD
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.32
	shell.shape = box
	cover.add_child(shell)
	c.add_child(cover)
	cover.global_position = (face.begin as Vector3).lerp(face.at, 0.5)
	await _steps(1)
	t.check(SpellPhysics._arc_contact(c.solid, face.begin, face.arm, null).is_empty(),
		"a second jump cannot injure the arm through cover")
	_done(c)
