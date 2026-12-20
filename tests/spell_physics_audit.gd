extends Node3D
## EVERY SPELL IS PHYSICAL audit (CLAUDE.md, Guy 20 Dec): how the spell effects that exist today behave physically when
## something stands in their way, when the target is not there, and when two spells meet. Not in the gate: it measures, it
## does not pass or fail. Read-only on game code: it plays the spells the way the lab does (VfxDirector.play with an
## on_impact that lands the blow through HitQueue, tests/vfx_lab.gd _hit_body), because no duel executor exists yet (P3-2).
##   $G --headless --path . -- --probe spell_physics_audit          (CASES=cover,empty,cross,burst,mass runs only those)
## Cases (one courtyard, open ground on the x = 6 lane, one dummy wizard at a time):
##   cover  a Bolt of each VFX school at a dummy with a wooden practice screen (Breakable) half way: where did it strike,
##          did the screen take anything, did the dummy move?
##   empty  a Bolt of each VFX school at a point where nothing stands (surface "body"): does it still "strike" in mid-air?
##   cross  two Bolts fired head-on along one line: do they meet, or pass through each other?
##   burst  a Burst of each VFX school at a dummy with the screen in the cone before him: is he struck through it?
##   mass   for all schools in data/schools.json: the grammar's momentum of a medium Bolt vs the SpellFx's J (pure numbers).
## Prints AUDIT lines and one AUDIT_JSON summary. Deterministic: seeded, fixed order.

const LANE_X := 6.0
const FROM := Vector3(LANE_X, 1.25, -6.0)
const DUMMY_AT := Vector3(LANE_X, 0.0, 1.0)
const SCREEN_Z := -2.5
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]

var court: Courtyard
var d: VfxDirector
var only := OS.get_environment("CASES")
var out := {}


func _ready() -> void:
	seed(7)
	court = Courtyard.new()
	add_child(court)
	court.build(true)
	d = VfxDirector.attach(court, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	if _on("mass"):
		_mass()
	if _on("cover"):
		await _cover()
	if _on("empty"):
		await _empty()
	if _on("cross"):
		await _cross()
	if _on("burst"):
		await _burst()
	print("AUDIT_JSON ", JSON.stringify(out))
	get_tree().quit(0)


func _on(c: String) -> bool:
	return only == "" or Array(only.split(",")).has(c)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _dummy() -> Fighter:
	var w := Wizard.spawn(court, DUMMY_AT, DUMMY_AT + Vector3(0, 0, -10), Color(0.4, 0.2, 0.2), 1, "ice", "Dummy", "adept")
	await _steps(120)
	return w.f


func _drop_dummy(f: Fighter) -> void:
	if f == null or not is_instance_valid(f):
		return
	if Combat.current != null:
		Combat.current.fighters.erase(f)
	f.get_parent().queue_free()
	await _steps(4)


func _screen(z: float) -> Breakable:
	return court.add_wood_screen(Vector3(LANE_X, 0.0, z), 0.0)


## The lab's blow on the dummy (tests/vfx_lab.gd _hit_body): the part nearest the point, through HitQueue.
func _blow(f: Fighter, fx: SpellFx, at: Vector3, J: float) -> void:
	if f == null or not is_instance_valid(f) or HitQueue.current == null:
		return
	var best: VoxelPart = null
	var bd := INF
	for p in f.parts:
		var vp := p as VoxelPart
		if vp == null or not is_instance_valid(vp) or vp.severed:
			continue
		var dd := vp.global_position.distance_to(at)
		if dd < bd:
			bd = dd
			best = vp
	if best == null:
		return
	var ev := HitEvent.new()
	ev.kind = {"fire": "burn", "ice": "stab", "air": "cut", "telekinesis": "push"}.get(fx.school, "blunt")
	ev.school = fx.school
	ev.point = at
	ev.normal = -fx.aim
	ev.velocity = fx.aim * fx.speed
	ev.mass_kg = J / maxf(fx.speed, 0.001)
	HitQueue.current.push(ev, f, best, J, at)


# ------------------------------------------------------------------------------------------------ cases

func _cover() -> void:
	var rows := []
	for sc: String in SCHOOLS:
		var scr := _screen(SCREEN_Z)
		await _steps(10)
		var f := await _dummy()
		var hp0 := scr.hp
		var t0 := f.torso.global_position
		var rec := {"school": sc, "impacts": []}
		var target := f.torso.global_position
		var fx := d.play({"school": sc, "form": "bolt", "size": 1, "charge": 1.0, "from": FROM, "to": target, "surface": "body", "hold_frames": 2,
			"on_impact": func(e: SpellFx, at: Vector3, _n: Vector3, J: float) -> void:
				(rec.impacts as Array).append({"z": snappedf(at.z, 0.01), "J": snappedf(J, 0.1)})
				_blow(f, e, at, J)})
		var solid := {}
		for s in 240:
			await _steps(1)
			if is_instance_valid(fx) and not fx.solid_hit.is_empty() and solid.is_empty():
				solid = fx.solid_hit
		var moved := 0.0
		if is_instance_valid(f.torso):
			var t1 := f.torso.global_position
			moved = Vector2(t1.x - t0.x, t1.z - t0.z).length()
		rec["solid_contact"] = {} if solid.is_empty() else {"z": snappedf((solid.at as Vector3).z, 0.01) if solid.has("at") else null,
			"body": bool(solid.get("body", false)), "kind": String(solid.get("kind", "spent")),
			"collider": String((solid.collider as Node).name) if solid.get("collider") is Node else ""}
		rec["screen_hp_lost"] = snappedf(hp0 - scr.hp, 0.1) if is_instance_valid(scr) else -1.0
		rec["screen_broken"] = (not is_instance_valid(scr)) or scr.broken
		rec["dummy_moved_m"] = snappedf(moved, 0.01)
		var first_z: Variant = (rec.impacts as Array)[0].z if not (rec.impacts as Array).is_empty() else (rec.solid_contact as Dictionary).get("z")
		rec["passed_screen"] = first_z != null and float(first_z) > SCREEN_Z + 0.1
		rows.append(rec)
		print("AUDIT cover %-12s impact_z=%s screen_face_z=%.2f passed_screen=%s screen_hp_lost=%s dummy_moved=%.2f solid=%s" % [sc, str(first_z), SCREEN_Z - 0.08,
			str(rec.passed_screen), str(rec.screen_hp_lost), moved, str(rec.solid_contact)])
		d.clear()
		await _drop_dummy(f)
		if is_instance_valid(scr):
			court.screens.erase(scr)
			scr.queue_free()
		SolidPieces.current.clear()
		await _steps(4)
	out["cover"] = rows


func _empty() -> void:
	var rows := []
	for sc: String in SCHOOLS:
		var to := Vector3(LANE_X, 1.2, 1.0)
		var rec := {"school": sc, "impacts": []}
		var fx := d.play({"school": sc, "form": "bolt", "size": 1, "charge": 1.0, "from": FROM, "to": to, "surface": "body", "hold_frames": 2,
			"on_impact": func(_e: SpellFx, at: Vector3, _n: Vector3, J: float) -> void:
				(rec.impacts as Array).append({"at": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "J": snappedf(J, 0.1)})})
		var beat := false
		var solid := {}
		var flew := 0.0
		for s in 300:
			await _steps(1)
			if is_instance_valid(fx):
				beat = beat or fx.beats.has("impact")
				if fx.piece != null:
					flew = maxf(flew, fx.piece.pos.z - FROM.z)
				if not fx.solid_hit.is_empty() and solid.is_empty():
					solid = fx.solid_hit
		rec["impact_beat"] = beat
		rec["solid"] = {} if solid.is_empty() else {"kind": String(solid.get("kind", "spent")), "floor": bool(solid.get("floor", false)),
			"z": snappedf((solid.at as Vector3).z, 0.01) if solid.has("at") else null}
		rec["piece_flew_m"] = snappedf(flew, 0.01)
		rec["struck_mid_air"] = beat and not (rec.impacts as Array).is_empty() and solid.is_empty()
		rows.append(rec)
		print("AUDIT empty %-12s impact_beat=%s on_impact=%s struck_mid_air=%s solid=%s piece_flew=%.2f" % [sc, str(beat), str(rec.impacts), str(rec.struck_mid_air), str(rec.solid), flew])
		d.clear()
		SolidPieces.current.clear()
		await _steps(4)
	out["empty"] = rows


func _cross() -> void:
	var rows := []
	for pair: Array in [["fire", "water"], ["earth", "ice"], ["air", "telekinesis"], ["fire", "earth"]]:
		var a := Vector3(LANE_X, 1.2, -6.0)
		var b := Vector3(LANE_X, 1.2, 6.0)
		var ia := []
		var ib := []
		var fa := d.play({"school": pair[0], "form": "bolt", "size": 1, "charge": 1.0, "from": a, "to": b, "surface": "stone", "hold_frames": 2,
			"on_impact": func(_e: SpellFx, at: Vector3, _n: Vector3, _J: float) -> void: ia.append(snappedf(at.z, 0.01))})
		var fb := d.play({"school": pair[1], "form": "bolt", "size": 1, "charge": 1.0, "from": b, "to": a, "surface": "stone", "hold_frames": 2,
			"on_impact": func(_e: SpellFx, at: Vector3, _n: Vector3, _J: float) -> void: ib.append(snappedf(at.z, 0.01))})
		var closest := INF
		var za := []
		var zb := []
		for s in 300:
			await _steps(1)
			var pa: Variant = _missile_pos(fa)
			var pb: Variant = _missile_pos(fb)
			if pa != null and pb != null:
				closest = minf(closest, (pa as Vector3).distance_to(pb))
			if pa != null:
				za.append((pa as Vector3).z)
			if pb != null:
				zb.append((pb as Vector3).z)
		var crossed := not za.is_empty() and not zb.is_empty() and float(za.max()) > float(zb.min())
		var sa := (fa.solid_hit.duplicate() if is_instance_valid(fa) else {})
		var sb := (fb.solid_hit.duplicate() if is_instance_valid(fb) else {})
		var rec := {"a": pair[0], "b": pair[1], "closest_m": snappedf(closest, 0.01), "a_impact_z": ia, "b_impact_z": ib,
			"a_reached_far_end": not ia.is_empty() and float(ia[0]) > 5.0, "b_reached_far_end": not ib.is_empty() and float(ib[0]) < -5.0,
			"paths_crossed": crossed, "a_solid": String(sa.get("kind", "")) if not sa.is_empty() else "", "b_solid": String(sb.get("kind", "")) if not sb.is_empty() else ""}
		rows.append(rec)
		print("AUDIT cross %s vs %s: closest=%.2f m crossed=%s a_impacts=%s b_impacts=%s a_solid=%s b_solid=%s" % [pair[0], pair[1], closest, str(crossed), str(ia), str(ib), rec.a_solid, rec.b_solid])
		d.clear()
		SolidPieces.current.clear()
		await _steps(4)
	out["cross"] = rows


## Where a bolt's missile is now (its drawn body, or its solid piece in flight), or null.
func _missile_pos(fx: SpellFx) -> Variant:
	if not is_instance_valid(fx):
		return null
	if fx.piece != null and fx.piece.state == SolidPieces.FLY:
		return fx.piece.pos
	if fx._body != null and is_instance_valid(fx._body) and fx.phase == "travel":
		return fx._body.position
	return null


func _burst() -> void:
	var rows := []
	var P := BurstFx.params(1, false)
	var L := float(P.L)
	var from := Vector3(LANE_X, 1.25, 0.0)
	for sc: String in SCHOOLS:
		var dz := L * 0.75
		var sz := L * 0.35
		var scr := court.add_wood_screen(Vector3(LANE_X, 0.0, from.z + sz), 0.0)
		await _steps(10)
		var w := Wizard.spawn(court, Vector3(LANE_X, 0.0, from.z + dz), Vector3(LANE_X, 0.0, from.z - 10.0), Color(0.4, 0.2, 0.2), 1, "ice", "Dummy", "adept")
		await _steps(120)
		var f := w.f
		var hp0 := scr.hp
		var t0 := f.torso.global_position
		var rec := {"school": sc, "L": snappedf(L, 0.01), "screen_z": snappedf(from.z + sz, 0.01), "dummy_z": snappedf(from.z + dz, 0.01), "struck": []}
		var fx := d.play({"school": sc, "form": "burst", "size": 1, "charge": 1.0, "from": from, "to": f.torso.global_position, "surface": "body",
			"on_impact": func(e: SpellFx, at: Vector3, _n: Vector3, J: float) -> void:
				(rec.struck as Array).append({"z": snappedf(at.z, 0.01), "J": snappedf(J, 0.1)})
				_blow(f, e, at, J)})
		var pieces_body := 0
		var pieces_screen := 0
		var fid := fx.id
		for s in 300:
			await _steps(1)
		for p: SolidPieces.Piece in SolidPieces.current.of_cast(fid):
			if p.hits == 1:
				pieces_body += 1
		var moved := 0.0
		if is_instance_valid(f.torso):
			var t1 := f.torso.global_position
			moved = Vector2(t1.x - t0.x, t1.z - t0.z).length()
		rec["screen_hp_lost"] = snappedf(hp0 - scr.hp, 0.1) if is_instance_valid(scr) else -1.0
		rec["dummy_moved_m"] = snappedf(moved, 0.01)
		rec["pieces_that_hit_a_body"] = pieces_body
		rec["struck_through_screen"] = not (rec.struck as Array).is_empty()
		rows.append(rec)
		print("AUDIT burst %-12s L=%.2f screen@%.2f dummy@%.2f struck_through_screen=%s blows=%s screen_hp_lost=%s pieces_hit_body=%d dummy_moved=%.2f" % [sc, L, sz, dz,
			str(rec.struck_through_screen), str(rec.struck), str(rec.screen_hp_lost), pieces_body, moved])
		d.clear()
		await _drop_dummy(f)
		if is_instance_valid(scr):
			court.screens.erase(scr)
			scr.queue_free()
		SolidPieces.current.clear()
		await _steps(4)
	out["burst"] = rows


## The grammar's momentum of a medium, uncharged, standing-free Bolt per school (Grammar's "body physics": matter x v0,
## matter = missile_mass_kg x (mass_floor + element.mass) x size_mass) against the J SpellFx gives every school
## (missile_mass_kg x size_mass x its own speed), and the knockback that J would give (gain_hit x J x school_k).
func _mass() -> void:
	var rows := []
	var v0 := float(Tuning.arr("spell.bolt_speed_mps")[1])
	var sm := float(Tuning.arr("spell.size_mass")[1])
	var fx_speed := v0 * float(Tuning.arr("spell.size_speed")[1])
	var fx_J := Tuning.f("spell.missile_mass_kg") * sm * fx_speed
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var list: Array = raw.get("schools", raw) if raw is Dictionary else raw
	for s: Dictionary in list:
		var id := String(s.id)
		var e := Grammar.element(id)
		var matter := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(e.get("mass", 0.0))) * sm
		var mom := matter * v0
		var k := KnockbackModel.school_k(id)
		rows.append({"school": id, "elem_mass": float(e.get("mass", 0.0)), "elem_push": float(e.get("push", 0.0)), "grammar_momentum": snappedf(mom, 0.1),
			"spellfx_J": snappedf(fx_J, 0.1), "school_k": snappedf(k, 0.01), "push_P_grammar": snappedf(KnockbackModel.hit_P(mom, k), 0.1),
			"push_P_spellfx": snappedf(KnockbackModel.hit_P(fx_J, k), 0.1), "has_vfx": id in SCHOOLS})
		print("AUDIT mass %-12s elem.mass=%.2f push=%.2f grammar_p=%.1f spellfx_J=%.1f school_k=%.2f P(grammar)=%.1f P(spellfx)=%.1f vfx=%s" % [id, float(e.get("mass", 0.0)),
			float(e.get("push", 0.0)), mom, fx_J, k, KnockbackModel.hit_P(mom, k), KnockbackModel.hit_P(fx_J, k), str(id in SCHOOLS)])
	out["mass"] = rows
