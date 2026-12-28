extends "res://scripts/duel/pairs/fuelwood.gd"
## Range pays for coverage. No plank or body is enlarged. A distant splash
## can light several props, but the same body pays for only one hit.


func received(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if k < 1.53:
		if is_instance_valid(Matter.current):
			Matter.current.add_part(p, "heat", 0.12 * load_k(k))
		note("spark")
		return
	super(f, p, at, d, k)


func world_contact(at: Vector3, prop: Breakable, k: float) -> void:
	if k >= 1.53:
		_catch(prop, at, k)
		_around(at, float(cfg.span_m) * k, false)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["bolt", "burst"]:
		if q.measure < 1.53:
			q.end = age + 0.095
			note("spark")
		else:
			note("bonfire", q.r)
	elif spec.form in ["rune", "nova"]:
		q.end = age + 0.96
	elif spec.form == "imbue":
		q.end = age + 0.28
	# One pass when the flame reaches its broadest extent. The body
	# sweep and the persistent flame never compound the same target.
	update_site(q, 0.0)


func update_site(q: Dictionary, _dt: float) -> void:
	if not q.lit and q.measure >= 1.53:
		q.lit = true
		_around(q.at + UP * 0.42, q.r, false)
		note("field_flame", q.r)


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in fields:
		if q.at.distance_to(at) < r + float(q.r):
			q.end = minf(float(q.end), age + 0.12)
			q.peak = minf(float(q.peak), 0.45)
			note("shrinking")
