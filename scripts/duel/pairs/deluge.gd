extends "res://scripts/duel/pairs/gravity_cast.gd"
## One vertical blow or one shin-height push per opponent. Each
## crest samples the annulus it just crossed, including large steps.
const Catch := preload("res://scripts/duel/pairs/hanging_water.gd")
const Tide := preload("res://scripts/duel/pairs/tide_weight.gd")
var beads := []
var washed := {}
var snuffed := {}
var _net: Node


func landed(f: Fighter, p: VoxelPart, frozen: bool) -> void:
	if frozen:
		return
	_soak(f, p)
	var span := control(f, float(cfg.prone_s))
	if span <= 0.0:
		return
	if f is Creature:
		f.stagger = maxf(f.stagger, span)
	elif f.state == "stand":
		f.fall(span)
	note("slam", f)


func _soak(f: Fighter, p: VoxelPart) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, 1.0)
	Matter.douse_part(p)
	ClothLayer.soak(f, p, p.global_position, 0.94)
	note("wet", p)


func opened(q: Dictionary) -> void:
	var reach := maxf(float(q.r), 1.37) * Tuning.f("combo.cloudburst.ring_mult")
	q.radius = minf(reach, 3.45)
	q["rim"] = 0.0
	q["pools"] = []
	_pool(q, q.at)
	if spec.form in ["bolt", "rune", "raise"]:
		for at: Vector3 in ring(4, 1.1, q.at, PI * 0.25):
			_pool(q, at)
	note("wave", q.at)
	home.touch("water", "", q.at, 0.0, q.at + UP * 0.61, self, source.slot)
	cue("rain_blown", q.at)


func _pool(q: Dictionary, a: Vector3) -> void:
	var s: Dictionary = home.water_floor.lay(a, 1.23, float(cfg.span_s))
	if not s.is_empty():
		q.pools.append(s)


func _snuff(q: Dictionary, before: float) -> void:
	if not is_instance_valid(Matter.current):
		return
	var matter := Matter.current
	var fires: Dictionary = matter.surface.fires
	var centre: Vector3 = q.at + UP * 0.31
	for pid: Variant in fires.keys():
		if snuffed.has(pid) or not fires.has(pid):
			continue
		var fire: Dictionary = fires[pid]
		var at: Vector3 = fire.at
		var gap := (at - centre).slide(UP).length()
		if gap < before or gap > float(q.rim) or absf(at.y - centre.y) > float(cfg.crest_m):
			continue
		if is_instance_valid(fire.body) and sees(centre, at.move_toward(centre, 0.19)):
			snuffed[pid] = true
			matter.surface.contact(matter, fire.body, at, 0.0, 1.0)
			note("quenched", pid)


func _crest(q: Dictionary, f: Fighter, before: float) -> void:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or (int(q.single) != 0 and f.get_instance_id() != q.single):
		return
	var id := f.get_instance_id()
	if washed.has(id) or struck.has(id) or not eligible(f, q.single):
		return
	var gap := flat_gap(f, q.at)
	if gap < before or gap > float(q.rim):
		return
	# A jump clears the moving edge. Landing in the remaining puddle
	# is not a second chance for this cast to sweep a body.
	var p := leg(f)
	if f.in_air() or not is_instance_valid(p) or p.global_position.y - p.half_ext.length() > q.at.y + float(cfg.crest_m):
		return
	if absf(p.global_position.y - q.at.y) > 0.93 or not sees(q.at + UP * 0.26, p.global_position):
		return
	washed[id] = true
	_soak(f, p)
	if not mobile(f):
		return
	var way := (p.global_position - (q.at as Vector3)).slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var dv := float(cfg.wave_mps) * clampf(sqrt(spec.power * float(q.k)), 0.62, 1.0)
	var mass := minf(Knockback.body_mass(f), Knockback.body_mass(source))
	var power := dv * mass / maxf(Tuning.f("knockback.gain_hit") * Knockback.school_k("water"), 0.1)
	Knockback.push_only(f, power * clampf(float(home.room.yields(f)), 0.0, 1.0), way, p.global_position, "water")
	note("breaker", f)
	splash(p.global_position, way, 10, 2.25, 0.056, Chart.foam(true), 0.61)


func refresh(q: Dictionary, _dt: float, _read: bool) -> void:
	var before := float(q.rim)
	if before >= float(q.radius):
		return
	q.rim = float(q.radius) * clampf((age - float(q.t)) / float(cfg.front_s), 0.0, 1.0)
	_snuff(q, before)
	for f: Fighter in Growth.bodies():
		_crest(q, f, before)


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in marks:
		if not q.lifted and (at - (q.at as Vector3)).slide(UP).length() <= r + 0.28 and absf(q.at.y - at.y) <= float(cfg.drop_m):
			q.frozen = true
			note("block", q.at)
			cue("ice_crack", q.at)


func suspended(q: Dictionary) -> void:
	if not is_instance_valid(_net):
		_net = Catch.new()
		_net.bind(self)
	var centre: Vector3 = q.at + UP * 1.37
	for i: int in [-1, 0, 1]:
		var at := centre + flat_aim().cross(UP) * 0.61 * i + UP * 0.31 * i
		if sees(centre, at):
			beads.append({"at":at, "base":at, "r":0.226, "born":age})
	note("beads", beads.size())
	cue("bubble_out", centre)


func accepts(b: Dictionary, p: SolidPieces.Piece) -> bool:
	return p.form in ["bolt", "burst"] and b in beads


func catch_piece(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> bool:
	p.pos = at
	p.state = SolidPieces.GONE
	p.outcome = "screen"
	_pop(b)
	note("caught_shot", p.id)
	return true


func _pop(b: Dictionary) -> void:
	beads.erase(b)
	splash(b.at, UP, 7, 1.76, 0.06, Chart.foam(true), 0.53)
	var floor_at := ground(b.at)
	if floor_at.is_finite():
		home.water_floor.lay(floor_at, 0.49, 1.07)


func after(_dt: float) -> void:
	for b: Dictionary in beads.duplicate():
		b.at = b.base + UP * (0.054 * sin((age - float(b.born)) * 5.43))
		if age > float(b.born) + float(cfg.orb_s):
			_pop(b)


func closed(q: Dictionary) -> void:
	if retired and is_instance_valid(home) and is_instance_valid(home.water_floor):
		for pool: Dictionary in q.get("pools", []):
			home.water_floor.pools.erase(pool)


func busy() -> bool:
	return super() or not beads.is_empty()


func retire() -> void:
	super()
	beads.clear()


func details(out: Array) -> void:
	for q: Dictionary in fields:
		if float(q.rim) < float(q.radius):
			Tide.crest(self, q, out)
	for b: Dictionary in beads:
		Chart.body(out, b.at, b.r, age, true, false)
