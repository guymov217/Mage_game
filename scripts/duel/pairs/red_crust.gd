extends "res://scripts/duel/pairs/red_rime.gd"
## Blood then Ice. A needle leaves a real slick. It is sharp only when
## somebody falls on it, including the caster. Their boots alone cannot
## earn the landing cut. The original casting price stays on its arm.
const Crust := preload("res://scripts/duel/pairs/crust_floor.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
var _reply := {}
var _pours := {}
var _spilled := false
var _beam_count := 0
var _scored := {}


func _pour(foot: Vector3, r: float) -> void:
	if not foot.is_finite() or retired:
		return
	var cell := Zone.key_of(foot)
	if _pours.has(cell) or _pours.size() >= 45:
		return
	if ice == null:
		ice = Crust.new(self, float(cfg.ice_mps))
	if (ice as Crust).melted.has(cell):
		return
	_pours[cell] = true
	# Grammar's Blood premium belongs to the cut, never to the ice.
	var weight := clampf(spec.power * Tuning.f("combo.payload_share") / Tuning.f("blood.power"), 0.4, 1.0)
	ice.pour(foot, r * (0.68 + 0.32 * weight))
	if not told.has("crust"):
		note("crust", foot)
		cue("ice_grow", foot)


func after_hit(_f: Fighter, _p: VoxelPart, h: HitEvent) -> void:
	if spec.form != "imbue":
		_pour(ground(h.point, 4.2), float(cfg.patch_m))


func surface_at(foot: Vector3) -> void:
	_pour(foot, float(cfg.patch_m) * (0.61 if spec.form == "wall" else 1.0))


func held_over(_f: Fighter, a: Vector3, b: Vector3) -> void:
	if _beam_count >= int(cfg.beam_pours):
		return
	var n := clampi(ceili(a.distance_to(b) / 0.79), 1, int(cfg.beam_pours))
	for i in range(1, n + 1):
		var point := a.lerp(b, float(i) / n)
		if a.distance_to(point) < 0.8:
			continue
		var floor_ := ground(point, 3.9)
		if not floor_.is_finite() or not sees(point, floor_ + UP * 0.09):
			continue
		var before := _pours.size()
		_pour(floor_, 0.73)
		if _pours.size() > before:
			_beam_count += 1
			if _beam_count >= int(cfg.beam_pours):
				break


func _spill() -> void:
	_spilled = true
	if spec.form == "nova":
		for at: Vector3 in ring(16, float(cfg.nova_m) * 0.62):
			_pour(at, 0.94)
	elif spec.form == "burst":
		var start := feet_point()
		for i in range(-3, 4):
			var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i / 3.0)
			var end := ground(start + d * float(cfg.burst_m) * 0.63 + UP * 0.29)
			if end.is_finite() and sees(start + UP * 0.22, end + UP * 0.22):
				_pour(end, 1.05)
	elif spire.is_finite():
		_pour(spire, float(cfg.patch_m))
		for at: Vector3 in ring(7, 1.31, spire):
			_pour(at, 1.09)


func land_cut(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	if retired or not home.can_hit(f) or _scored.has(f.get_instance_id()) or DuelDodge.passing(f) \
			or not is_instance_valid(p) or p.severed or p.missing or p.fighter != f:
		return false
	var offer := budget * Tuning.f("combo.blood_ice.fall_cut") * Tuning.f("combo.payload_share") / Tuning.f("blood.power")
	var h := blow(f, p, at, UP, offer, "ice", "cut")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", float(cfg.fall_depth))
	h.set_meta(&"crust_fall", true)
	SpellHits.set_edge(h, flat_aim().cross(UP) * 0.137)
	_scored[f.get_instance_id()] = true
	note("landed_cut", p)
	cue("ice_crack", at)
	splash(at, UP, 8, 1.7, 0.04, Art.RUBY, 0.43)
	return true


func imbue() -> void:
	set_coat(_on_plate)
	cue("ice_grow", source.torso.global_position)


func _on_plate(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or coat <= 0.0:
		return
	coat = 0.0
	_reply = coat_hit(h, p.global_position)
	note("shed", p)
	splash(p.global_position, UP, 8, 1.85, 0.063, Art.RUBY)


func _edge() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		var holder := source.grabbed_by as Fighter
		if home.can_hit(holder) and not DuelDodge.passing(holder) and (holder is Creature or not friend(holder)):
			_reply = coat_grab(holder, source.torso.global_position)
			coat = 0.0
			note("shed", holder)
	if _reply.is_empty():
		return
	var stamp := _reply
	_reply = {}
	var at: Vector3 = stamp.at
	for f: Fighter in others():
		if not coat_from(f, stamp) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
			continue
		var p := brushes(f, at, float(cfg.coat_m)) if f is Creature else Lips.hand(f, at)
		if f == source.grabbed_by and f.holding is Dictionary and f.arm.has(f.holding.get("side", "")):
			p = f.arm[f.holding.side].fore
		if not is_instance_valid(p):
			return
		var aim := p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext))
		if at.distance_to(aim) <= float(cfg.coat_m) and sees(at, aim) and _touch(f, p, aim, at.direction_to(aim)):
			note("grab_cut", p)
		return


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if ev.open_cut > 0.0:
		ev.sync_cut(casting_arm())
	if spec.form == "imbue":
		_edge()
	if not _spilled and ((spec.form in ["nova", "burst"] and age >= 0.16) \
			or (spec.form == "raise" and age >= float(cfg.raise_s))):
		_spill()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		close_price(at, r, "price_sealed")


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	if ice != null and ice.melt(at, r):
		note("thawed", at)
		cue("steam_hiss", at)
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("melted", at)


func hazard(at: Vector3) -> Vector3:
	var hit := super(at)
	if hit.is_finite() or ice == null:
		return hit
	return ice.near(at, 0.43)


func ice_points() -> Array:
	if ice == null or ice.cells.is_empty():
		return []
	var points := []
	for k: Vector2i in ice.cells:
		if posmod(k.x, 5) == 0 and posmod(k.y, 5) == 0:
			points.append(ice.place(k))
	if points.is_empty():
		points.append(ice.place(ice.cells.keys()[0]))
	return points


func busy() -> bool:
	return super() or not _reply.is_empty() or (ice != null and ice.running())


func retire() -> void:
	super()
	_reply = {}
	if ice != null:
		ice.let_go()
		ice = null
