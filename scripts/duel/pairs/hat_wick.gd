extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Psychic → Fire. Its visible fuse really is the wearer's hat.
## A dash throws off a burning hat. Water saves what is left.
const Path := preload("res://scripts/duel/pairs/wick_path.gd")
const Wick := preload("res://scripts/duel/pairs/wick_art.gd")
const Wet := preload("res://scripts/duel/pairs/arc_path.gd")
var wicks := []
var scalps := []


func core() -> Color:
	return Wick.GOLD


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	Wick.flame(out, UP * 0.051, t, 0.84)
	return out


func busy() -> bool:
	return super() or not wicks.is_empty() or not scalps.is_empty()


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	if not first:
		for w: Dictionary in wicks:
			if w.f == f:
				w.beam = true
		return
	if Wet.wet(self, f):
		note("wet", at)
		return
	var w := Path.seat(f)
	if w.is_empty():
		_scorch(f, brow, at)
		return
	if w.get("busy", false):
		note("already_lit", f)
		return
	w.id = cast_id
	w.hat.set_meta(Path.MARK, cast_id)
	w.f = f
	w.start = age
	w.beam = spec.form == "beam"
	w.cue_at = age + float(cfg.sizzle_s)
	wicks.append(w)
	cue("fuse_light", w.at)
	note("wick", w.at)


func _scorch(f: Fighter, brow: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(brow) or brow.severed or brow.missing or not home.can_hit(f) or Wet.wet(self, f):
		return
	var heat := maxf(0.0, float(share.fire))
	var h := blow(f, brow, at, flat_aim(), budget * float(cfg.scalp_k), "fire", "burn", heat)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mind_cast", cast_id)
	var seconds := float(cfg.scalp_s) * clampf(heat, 0.35, 1.0)
	var spot := Fire.add_spot(brow, "fire", seconds, at)
	if not spot.is_empty():
		scalps.append({"f": f, "part": brow, "spot": spot, "until": age + seconds, "at": at})
	splash(at, UP, int(cfg.ash_n), 2.04, 0.049, [Wick.GOLD, Wick.HONEY, Wick.COAL], 1.03)
	cue("fire_in", at)
	note("scalp", brow)


func _drop(w: Dictionary) -> void:
	Path.clear(w)
	wicks.erase(w)


func _advance(w: Dictionary, dt: float) -> void:
	if not is_instance_valid(w.f) or not home.can_hit(w.f) or not is_instance_valid(w.f.head) or not is_instance_valid(w.hat) or not w.cloth.live():
		_drop(w)
		return
	var f: Fighter = w.f
	if w.hat.flown or f.head.severed or f.head.missing:
		_drop(w)
		note("lost_hat", w.at)
		return
	var dodge := DuelDodge.of_fighter(f)
	if dodge != null and dodge.dashing():
		Path.toss(self, w)
		_drop(w)
		return
	var damp := false
	for i: int in w.burning:
		if w.cloth.wet_of(i) > Tuning.f("cloth.wet_stop") or w.cloth.frost_of(i) >= Tuning.f("cloth.freeze_at"):
			damp = true
			break
	if damp or Wet.wet(self, f) or age - float(w.start) > float(cfg.wick_max_s):
		_drop(w)
		note("doused", w.at)
		return
	var speed := Tuning.f("combo.hat_wick.mps") * (2.0 if w.beam else 1.0)
	w.beam = false
	if not Path.advance(w, dt, speed):
		_drop(w)
		_scorch(f, f.head, f.head.global_position + UP * f.head.half_ext.y)
	elif age >= float(w.cue_at):
		w.cue_at = age + float(cfg.sizzle_s)
		cue("brand_sizzle", w.at)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for w: Dictionary in wicks.duplicate():
		_advance(w, dt)
	for s: Dictionary in scalps.duplicate():
		if not is_instance_valid(s.part) or s.part.severed or s.part.missing or age > float(s.until) or s.spot not in s.part.spots:
			scalps.erase(s)
			continue
		s.at = Fire.spot_world(s.part, s.spot)


func rain_on(f: Fighter, at: Vector3, r: float) -> void:
	for w: Dictionary in wicks.duplicate():
		if w.f == f and is_instance_valid(f) and (at.distance_to(w.at) <= r or at.distance_to(f.head.global_position) <= r):
			_drop(w)
			note("doused", w.at)
			cue("steam_hiss", w.at)
	for s: Dictionary in scalps.duplicate():
		if s.f == f and is_instance_valid(s.part) and at.distance_to(s.at) <= r:
			Matter.douse_part(s.part)
			scalps.erase(s)
			note("doused", s.at)


func water(at: Vector3, r: float) -> void:
	var bodies := []
	for w: Dictionary in wicks + scalps:
		if w.f not in bodies and is_instance_valid(w.f) and sees(at, w.at):
			bodies.append(w.f)
	for f: Fighter in bodies:
		rain_on(f, at, r)


func _exit_tree() -> void:
	for w: Dictionary in wicks:
		Path.clear(w)
	super()


func retire() -> void:
	super()
	for w: Dictionary in wicks.duplicate():
		_drop(w)
	scalps.clear()


func paint(out: Array) -> void:
	super(out)
	Wick.paint(self, out)


func glows() -> Array:
	var lamps := []
	for w: Dictionary in wicks + scalps:
		lamps.append({"at": w.at + UP * 0.127, "e": 1.56, "r": 1.73, "c": Wick.GOLD})
		if lamps.size() >= 3:
			break
	return lamps
