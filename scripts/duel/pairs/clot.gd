extends "res://scripts/duel/pairs/pair_forms.gd"
## Blood then Earth. A wet edge sets into a joint brace. Allies receive
## a plug on an existing wound instead. Caster owns the price and the
## casting wound, including when the spell takes the form of a coat.
const Cuff := preload("res://scripts/duel/pairs/clot_cuff.gd")
const Art := preload("res://scripts/duel/pairs/clot_art.gd")
const Wounds := preload("res://scripts/duel/pairs/leech_vine.gd")
var cuffs: Array[Cuff] = []
var plugs: Array = []
var ribs: Array = []
var jet := {}
var spray := []
var pool: Zone
var wave := {}
var helped := {}
var _built := false


func release_look() -> Dictionary:
	return {"chunks": Art.LIQUID, "sparks": [Art.VEIN, Art.STONE[2]], "shape": "scale", "light": Art.VEIN, "n": 12}


func busy() -> bool:
	return not cuffs.is_empty() or not plugs.is_empty() or not ribs.is_empty() or not spray.is_empty() or not wave.is_empty()


func bolt() -> void:
	var speed := by_size("speed_mps")
	var p := throw_body("blood", budget, _land, Art.dart, ev.tip, ev.aim_dir, speed)
	if p != null:
		# Use the swept contact, Ward and collisions. _cut spends the
		# body's one blow, leaving a friendly contact entirely harmless.
		p.hits = p.bounces + 1
		p.kind = "cut"
		p.can_sever = false
	cue("mud_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif hit.get("fighter") != null:
		_cut(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		_stain(hit.at)
		splash(hit.at, hit.normal, 17, 2.4, 0.068, Art.STONE)
		cue("rock_knock", hit.at)


func beam() -> void:
	super()
	cue("mud_out", ev.tip)


func burst() -> void:
	_spread(float(cfg.burst_m), deg_to_rad(float(cfg.fan_deg)), 11)


func nova() -> void:
	_spread(spec.radius_m, PI, 32)


## A moving edge, clipped against cover. Each of its drops congeals as
## it travels. A second drop cannot renew a brace on the same body.
func _spread(r: float, half: float, count: int) -> void:
	var a := source.torso.global_position - UP * 0.1
	wave = {"a": a, "r": r, "half": half, "head": 0.0}
	for i in count:
		var angle := lerpf(-half, half, float(i) / (count if half == PI else count - 1))
		var d := flat_aim().rotated(UP, angle)
		var ray := PhysicsRayQueryParameters3D.create(a, a + d * r, MASK)
		var b: Vector3 = get_world_3d().direct_space_state.intersect_ray(ray).get("position", a + d * r)
		spray.append({"a": a, "b": b, "birth": age, "dir": d, "span": a.distance_to(b)})
	cue("mud_splat", a)


func _advance(dt: float) -> void:
	var a: Vector3 = wave.a
	var head := float(wave.head) + dt * float(cfg.wave_mps)
	for q: Array in near(a, float(wave.r)):
		var f: Fighter = q[0]
		if _spent(f):
			continue
		var at := skin_at(f, a)
		var gap := at.distance_to(a)
		if gap > head + 0.24 or gap < float(wave.head) - 0.24 or not sees(a, at):
			continue
		var d := a.direction_to(at)
		if spec.form == "burst" and d.slide(UP).angle_to(flat_aim()) > float(wave.half):
			continue
		_cut(f, q[2], at, d)
	wave.head = head
	if head >= float(wave.r):
		wave.clear()


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	var count := int(cfg.wall_n)
	var side := flat_aim().cross(UP)
	var width := spec.radius_m * float(cfg.wall_half_k) * 2.0 / count
	for i in count:
		var x := i - (count >> 1)
		var foot := ground(mid + side * width * x, 0.55)
		if foot.is_finite() and sees(mid + UP * 0.2, foot + UP * 0.2):
			ribs.append({"at": foot, "width": width, "height": Art.HEIGHT[absi(x)], "x": x, "body": null})
	lasting = true
	court.solid.contacted.connect(_stone)
	cue("chunk_rise", mid)


func _build(s: Dictionary) -> void:
	# Skip occupied ribs. A person in the rising wall takes its touch,
	# without being trapped inside a new solid.
	var box := BoxShape3D.new()
	box.size = Vector3(float(s.width), float(s.height), float(cfg.wall_m))
	var tr := Transform3D(Basis(flat_aim().cross(UP), UP, -flat_aim()), s.at + UP * float(s.height) * 0.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = VoxelPart.LAYER_BODY
	q.transform = tr
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		ribs.erase(s)
		return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_transform = tr
	s.body = body


func _contact_wall() -> void:
	for f: Fighter in others():
		if _spent(f):
			continue
		for s: Dictionary in ribs:
			var top := float(s.height)
			var origin: Vector3 = s.at + UP * minf(1.0, top * 0.8)
			var at := skin_at(f, origin)
			if at.y > s.at.y + top + 0.23 or at.y < s.at.y - 0.1 or (at - origin).slide(UP).length() > float(cfg.touch_m):
				continue
			var dir := -flat_aim() if (at - origin).dot(flat_aim()) < 0.0 else flat_aim()
			var face := origin + dir * (float(cfg.wall_m) * 0.5 + 0.02)
			if not sees(face, at):
				continue
			var p := brushes(f, face, 1.0) if f is Creature else f.torso
			_cut(f, p, at, dir)
			break


func _stone(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.kind != "blunt" or p.school not in ["earth", "metal", "necromancy"] or p.mass_kg * float(hit.speed) < float(cfg.wall_J):
		return
	for s: Dictionary in ribs:
		if is_instance_valid(s.body) and s.body == hit.get("collider"):
			_lose(s, "breach")
			break


func _lose(s: Dictionary, why: String) -> void:
	ribs.erase(s)
	if is_instance_valid(s.body):
		s.body.collision_layer = 0
		s.body.queue_free()
	if why != "gone":
		shed_cuff(why, s.at + UP * float(s.height) * 0.64)


func rune() -> void:
	_pour(spec.radius_m)
	if not trap.is_empty():
		cue("rune_carve", trap.at)


func raise() -> void:
	_pour(float(cfg.reach_m))
	if not trap.is_empty():
		cue("chunk_rise", trap.at)


func _pour(r: float) -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, r)
		pool = Zone.new(self, float(cfg.pour_mps))
		pool.pour(at, r)


## Rune waits for the first foot. Raise is a stone font feeding several
## ankles. Only an actual pool cell can reach them around an obstacle.
func _floor(dt: float) -> void:
	pool.grow(dt)
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if _spent(f) or (not f is Creature and (f.in_air() or DuelDodge.passing(f))):
			continue
		if flat_gap(f, trap.at) > float(trap.r) + 0.22:
			continue
		var cells := pool.under(f)
		var p := leg(f)
		if f is Creature and cells.is_empty():
			var low := skin_at(f, trap.at)
			var under := ground(low)
			if under.is_finite() and pool.has(under) and low.distance_to(under) <= maxf(1.0, float(home.room.drop_m())):
				cells.append(Zone.key_of(under))
		if cells.is_empty() or not is_instance_valid(p):
			continue
		var foot := pool.place(cells[0])
		var at := skin_at(f, foot) if f is Creature else p.global_position
		if not sees(foot + UP * 0.06, at):
			continue
		note("sprung", f)
		splash(foot, UP, 18, 2.6, 0.078, Art.LIQUID, 0.14, 0.9)
		_cut(f, p, at, (flat_aim() + UP * 0.28).normalized())
		if spec.form == "rune":
			trap.clear()
			break


func imbue() -> void:
	set_coat(_shed)
	for p: VoxelPart in source.parts:
		if Wounds.wet(p):
			_plug(p)
	cue("rock_knock", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if not is_instance_valid(p) or coat <= 0.0:
		return
	coat = 0.0
	note("shed", p)
	if Wounds.wet(p):
		_plug(p)
	splash(p.global_position, -h.velocity.normalized(), 16, 2.1, 0.066, Art.STONE)
	cue("stone_burst", p.global_position)


func _plug(p: VoxelPart) -> void:
	# This spell cannot reimburse its own forearm debt. No blood,
	# tissue or bone is restored on either side of the cast.
	var keep := 0.0
	if p.fighter == source and p == source.arm[CastBody.side_of(ev.hand)].fore:
		ev.sync_cut(p)
		keep = minf(ev.open_cut, p.bleed)
	if p.bleed <= keep and p.artery <= 0.0:
		return
	p.bleed = keep
	p.artery = 0.0
	plugs.append({"p": p, "birth": age})
	note("sealed", p)
	cue("mud_suck", p.global_position)


func _spent(f: Fighter) -> bool:
	var id := f.get_instance_id()
	return struck.has(id) or blocked.has(id) or helped.has(id)


func _cut(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if not is_instance_valid(f) or f == source or not home.can_hit(f) or not Cuff.live(p) or _spent(f) or DuelDodge.passing(f):
		return
	if friend(f):
		helped[f.get_instance_id()] = true
		if preload("res://scripts/duel/pairs/false_target.gd").spend(f,at):
			note("decoy",f)
			return
		var wound := Wounds.nearest(f, at)
		if wound != null:
			_plug(wound)
		return
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, dir, at, "blood"):
		return
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "blood", "cut")
	if h == null:
		return
	h.wet = float(Grammar.element("blood").wet)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", float(cfg.depth_k))
	eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.6, 1.0))
	_lock(f, p, h.point, dir)
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if flat.is_zero_approx() else flat, speed, {"kind": "plaster", "colors": Art.LIQUID,
		"size": 0.054, "fill": 0.12, "climb_s": 0.12, "burn_s": 0.15, "linger_s": 0.54, "top": 0.82}, "blood")
	splash(at, -dir + UP * 0.3, 15, 2.3, 0.058, Art.LIQUID, 0.18, 1.0)
	cue("mud_splat", at)
	_stain(at)


func _lock(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> void:
	var joint := p if f is Creature else Cuff.nearest(f, at, spec.form in ["raise", "rune"])
	if joint == null or joint.has_meta(Cuff.MARK) or Knockback.guarded(f):
		return
	var power := float(share.get("earth", 0.0)) / maxf(0.01, 1.0 - float(home.room.limits().share))
	var seconds := Tuning.f("combo.clot.lock_s") * minf(power, 1.0)
	if f is Creature:
		if float(home.room.yields(f)) <= 0.0 or (f as Creature).reactor().guarded():
			return
		seconds *= float(cfg.beast_k) * float(home.room.dazes(f))
	elif f.state != "stand":
		return
	if not RuneTrap.claim_control(f, seconds):
		note("immune")
		return
	var cuff := Cuff.new()
	add_child(cuff)
	cuff.set_on(self, f, joint, at, dir, seconds)
	cuffs.append(cuff)
	note("locked", joint)


func _stain(at: Vector3) -> void:
	var foot := ground(at)
	if foot.is_finite():
		home.scar.mark(foot, 0.42, "soil")


func shed_cuff(why: String, at: Vector3) -> void:
	note(why, at)
	var washed := why == "softened"
	splash(at, UP, 21, 2.6, 0.09, Art.WASH if washed else Art.STONE, 0.1, 0.9 if washed else 0.0)
	cue("mud_suck" if washed else "stone_burst", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		close_price(at, r, "price_sealed")


func work(dt: float) -> void:
	if ev.open_cut > 0.0:
		ev.sync_cut(casting_arm())
	for p: SolidPieces.Piece in thrown:
		var hit := meet_friend(p)
		if not hit.is_empty() and sees(p.pos, hit.at):
			_land(p, hit)
		if p.ward_hit and not told.has("ward"):
			note("ward")
	jet = stream(dt)
	if not jet.is_empty() and jet.hit.get("fighter") != null:
		_cut(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if not wave.is_empty():
		_advance(dt)
	spray = spray.filter(func(s): return (age - float(s.birth)) * float(cfg.wave_mps) <= float(s.span) + 0.36)
	if not trap.is_empty():
		_floor(dt)
	if age > spec.duration_s or retired:
		for s: Dictionary in ribs.duplicate():
			_lose(s, "gone")
	if not ribs.is_empty() and age >= float(cfg.rise_s):
		_contact_wall()
		if not _built:
			_built = true
			for s: Dictionary in ribs.duplicate():
				_build(s)
			cue("rock_knock", ev.lock_point)
	for cuff: Cuff in cuffs.duplicate():
		if not cuff.done and cuff.age < 0.12 and cuff.age + dt >= 0.12 and Cuff.live(cuff.limb):
			cue("rock_knock", cuff.point())
		cuff.step(dt)
		if cuff.done:
			cuffs.erase(cuff)
			cuff.queue_free()
	plugs = plugs.filter(func(s): return Cuff.live(s.p) and age - float(s.birth) < float(cfg.seal_s))


## Water already on one body cannot dissolve a wall, a rune or a neighbour's cuff.
## Ordinary Water can still splash everything in reach.
func rain_on(f: Fighter, at: Vector3, r: float) -> void:
	for cuff: Cuff in cuffs:
		if f != null and cuff.f != f:
			continue
		if not cuff.done and Cuff.live(cuff.limb) and cuff.point().distance_to(at) <= r and sees(at, cuff.point()):
			cuff.release("softened")
	if coat > 0.0 and (f == null or f == source) and is_instance_valid(source) and is_instance_valid(source.torso):
		var centre := source.torso.global_position
		if centre.distance_to(at) <= r and sees(at, centre):
			coat = 0.0
			shed_cuff("softened", at)


func water(at: Vector3, r: float) -> void:
	rain_on(null, at, r)
	for s: Dictionary in ribs.duplicate():
		var q := Geometry3D.get_closest_point_to_segment(at, s.at, s.at + UP * float(s.height))
		if at.distance_to(q) <= r:
			_lose(s, "softened")
	if not trap.is_empty():
		for k: Vector2i in pool.around(at, r):
			if sees(at, pool.place(k) + UP * 0.05):
				pool.cells.erase(k)
		if pool.cells.is_empty() or at.distance_to(trap.at) <= r:
			trap.clear()
			shed_cuff("softened", at)


func cold(_at: Vector3, _r: float) -> void:
	pass


func gust(at: Vector3, r: float) -> void:
	for cuff: Cuff in cuffs:
		if not cuff.done and Cuff.live(cuff.limb) and cuff.point().distance_to(at) <= r and sees(at, cuff.point()):
			cuff.dry()


func retire() -> void:
	super()
	trap.clear()
	coat = 0.0
	for s: Dictionary in ribs.duplicate():
		_lose(s, "gone")
	for cuff: Cuff in cuffs:
		cuff.release("gone")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty():
		return pool.near(at, 0.45)
	for s: Dictionary in ribs:
		if near_flat(s.at, at, float(cfg.touch_m)):
			return s.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
