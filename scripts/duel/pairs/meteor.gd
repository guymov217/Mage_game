extends "res://scripts/duel/pairs/gravity_cast.gd"
## The name means a single marked impact. It never re-traces to a
## moving victim and never turns each chip into a new damage budget.
const Stone := preload("res://scripts/duel/pairs/crater_stone.gd")
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
var rocks := []
var substrates := {}
var scattered := {}


func opened(q: Dictionary) -> void:
	Stone.impact(self, q)
	var n := 3 if spec.form in ["bolt", "rune", "imbue"] else 1
	if spec.form in ["wall", "raise"]:
		Stone.rock_from_form(self, q)
		n = 0 if spec.form == "wall" else 2
	for i in n:
		if rocks.size() >= int(cfg.stone_n):
			break
		var axis := flat_aim().rotated(UP, float(i) * 2.094 + 0.37 * fields.size())
		var foot := ground(q.at + axis * 0.46)
		if not foot.is_finite() or absf(foot.y - q.at.y) > 0.23 or not sees(q.at + UP * 0.32, foot + UP * 0.32):
			continue
		var size := Vector3(0.27, 0.22, 0.21) * (1.0 - i * 0.14)
		var v := (axis * 0.58 + UP * 0.72) * float(cfg.toss_mps) * sqrt(float(q.k))
		Stone.deposit(self, foot, size, float(cfg.chunk_kg) * (1.0 - i * 0.19), v)
	note("meteor", q.at)
	cue("brand_clang", q.at)


func suspended(q: Dictionary) -> void:
	# Levitation arrests the mass. Its spent stone can be picked up,
	# but it cannot deliver a second, unannounced fall.
	var at := ground(q.at)
	if not at.is_finite() or not sees(q.at + UP * 2.07, at + UP * 0.13):
		return
	Stone.deposit(self, at, Vector3(0.26, 0.21, 0.23), float(cfg.chunk_kg), Vector3.ZERO)
	splash(q.at + UP * 1.85, UP, 12, 0.86, 0.066, Chart.ORE, 0.55)
	note("spent_rock", at)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for item: Variant in rocks:
		if not is_instance_valid(item) or not Cargo.available(self, item):
			continue
		var b := item as Breakable.Piece
		if b.mass > float(cfg.chunk_kg) or scattered.has(b.get_instance_id()):
			continue
		var d := b.global_position - at
		if d.length() > r + 0.52 or not Cargo.clear(self, at, b.global_position, b):
			continue
		scattered[b.get_instance_id()] = true
		b.freeze = false
		b.sleeping = false
		b.set_physics_process(true)
		b.age = 0.0
		b.still = 0.0
		var way := d.slide(UP).normalized()
		if way.is_zero_approx():
			way = flat_aim()
		b.linear_velocity = (way + UP * 0.4) * float(cfg.toss_mps)
		b.angular_velocity = way.cross(UP) * 4.32
		note("scattered", b)


func details(out: Array) -> void:
	for q: Dictionary in fields:
		Stone.fault(self, q, out, false)
