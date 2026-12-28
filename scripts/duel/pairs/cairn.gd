extends "res://scripts/duel/pairs/well_cast.gd"
## Only existing rubble, plus the Wall or Raise's own body, gives
## cover. No damage loop at the centre and no crush on release.
const Stone := preload("res://scripts/duel/pairs/crater_stone.gd")
var rocks := []
var substrates := {}


func opened(q: Dictionary) -> void:
	Stone.impact(self, q)
	q.radius = Tuning.f("combo.cairn.radius_m") * clampf(sqrt(spec.power * float(q.k)), 0.62, 1.0)
	if spec.form in ["wall", "raise"]:
		Stone.rock_from_form(self, q)
		if q.has("block"):
			var b: Breakable.Piece = q.block
			collected[b.get_instance_id()] = true
			# Leave solid cover where it fell. Collect rubble along
			# its enemy-facing toe, never through the new wall.
			var toe := ground(q.at + flat_aim() * 0.53)
			if toe.is_finite() and absf(toe.y - q.at.y) < 0.19:
				q.at = toe
	cue("brand_clang", q.at)
	note("heap", q.at)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if spec.form != "rune" or q.get("raised", false) or q.stock.is_empty():
		return
	var stepper: Variant = told.get("sprung")
	if not is_instance_valid(stepper) or not _inside(stepper, q) or not pulls.has(stepper.get_instance_id()):
		return
	var f := stepper as Fighter
	q["raised"] = true
	var dv := float(cfg.lift_mps) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, 0.1)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(UP * p.mass * maxf(0.0, dv - maxf(0.0, p.linear_velocity.y)))
	note("raised", f)


func guide(s: Dictionary, dt: float) -> bool:
	var f: Fighter = s.f
	var chest := f.torso.global_position
	var toward: Vector3 = ((s.well.at as Vector3) - chest).slide(UP)
	if toward.length() <= 0.21:
		return false
	var d := toward.normalized()
	var foot := ground(chest)
	if not foot.is_finite() or not sees(foot + UP * 0.24, foot + UP * 0.24 + d * 0.36):
		note("braced", f)
		return false
	var power := clampf(spec.power * Tuning.f("combo.payload_share"), 0.18, 1.0)
	var speed := minf(float(cfg.draw_mps) * power, toward.length() * 1.92)
	var v := f.torso.linear_velocity.slide(UP)
	if v.dot(d) >= speed:
		return true
	# Preserve tangential motion so a player can skirt the mound.
	return carry(f, (v.slide(d) + d * speed).limit_length(Tuning.f("combo.max_push")), float(cfg.accel) * power, dt)


func gust(at: Vector3, r: float) -> void:
	if not retired:
		_deflect(at, r)


func details(out: Array) -> void:
	for q: Dictionary in fields:
		Stone.fault(self, q, out, true)
