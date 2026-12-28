extends "res://scripts/duel/pairs/stored_hour.gd"
## A pocket owns one wind-up. Never reset the life or density of the smoke it carries.

const Cloud := preload("res://scripts/duel/pairs/steam.gd")
const Feet := preload("res://scripts/duel/pairs/wind_step.gd")
var _mist_count := 0


func _gather(q: Dictionary, clouds: Array, key: String) -> void:
	for puff: Dictionary in clouds:
		if _mist_count >= int(cfg.carry_n):
			break
		if puff.has("_wind_owner") or not puff.has(key):
			continue
		var origin: Vector3 = puff[key]
		if inside(q, origin):
			puff["_wind_owner"] = get_instance_id()
			q.haze.append({"ref": puff, "key": key, "origin": origin, "born": age})
			_mist_count += 1
			note("wound_mist", origin)


func _spin(q: Dictionary, e: Dictionary) -> Vector3:
	var t := age - float(e.born)
	var arm := minf(0.38, float(q.r) * 0.33)
	var mid := closest(q, e.origin)
	var delta: Vector3 = e.origin - mid
	var swing := delta.slide(UP).limit_length(float(q.r) * 0.63)
	swing += Vector3.RIGHT * arm * 0.75
	var goal := mid + UP * clampf(delta.y + arm, -arm, 1.4 * arm) + swing.rotated(UP, t * TAU / float(cfg.spin_s))
	return (e.origin as Vector3).lerp(goal, smoothstep(0.0, 0.38, t))


func _shift(e: Dictionary, to: Vector3) -> void:
	var cloud: Dictionary = e.ref
	var old: Vector3 = cloud[e.key]
	if sees(old, to):
		if cloud.has("origin") and cloud.origin is Vector3:
			cloud.origin += to - old
		cloud[e.key] = to


func handle_load(q: Dictionary, _dt: float) -> void:
	q.wind = clampf((age - float(q.born)) / float(cfg.window_s), 0.0, 1.0)
	if age >= float(q.get("scan_haze", 0.0)) and _mist_count < int(cfg.carry_n):
		q.scan_haze = age + 0.123
		if is_instance_valid(court.matter):
			_gather(q, court.matter.clouds, "centre")
		if is_instance_valid(home.scar):
			_gather(q, home.scar.plumes, "at")
		for other: Node in home._alive():
			for child: Node in other.get_children():
				if child is Cloud:
					_gather(q, child.parcels, "at")
	for puff: Dictionary in q.haze:
		var to := _spin(q, puff)
		if inside(q, to):
			_shift(puff, to)
	for item: Dictionary in q.stock:
		var to := _spin(q, item)
		if inside(q, to):
			Cargo.move(self, item, to)


func _direction(q: Dictionary, at: Vector3) -> Vector3:
	if spec.form == "nova":
		var radial := (at - (q.a as Vector3)).slide(UP).normalized()
		if not radial.is_zero_approx():
			return radial
	return (q.dir as Vector3).normalized()


func _mist_out(q: Dictionary, k: float) -> void:
	for e: Dictionary in q.haze:
		var puff: Dictionary = e.ref
		puff.erase("_wind_owner")
		if k <= 0.0:
			continue
		var at: Vector3 = puff[e.key]
		var d := _direction(q, at)
		var to := at + d * 1.62 * k
		if sees(at, to):
			_shift(e, to)
			if puff.has("vel"):
				puff.vel = d * 3.2 * k
			note("carried", to)
	q.haze.clear()


func _scatter(q: Dictionary, f: Fighter, k: float) -> void:
	if not _allowed(f) or Feet.anchored(self, f) or Knockback.guarded(f):
		return
	var id := f.get_instance_id()
	if turned.has(id) or (int(q.single) != 0 and id != int(q.single)):
		return
	var at := f.torso.global_position
	var d := _direction(q, at)
	if not inside(q, at, 0.08) or not sees(at, at + d * 0.58):
		return
	if f is Creature and (f as Creature).reactor().lying():
		return
	var cap := minf(Tuning.f("combo.max_push"), float(home.room.limits().dv_mps))
	var strength := Tuning.f("combo.payload_share") * clampf(sqrt(spec.power), 0.4, 1.0)
	var dv := minf(maxf(0.0, cap - f.torso.linear_velocity.dot(d)), cap * k * strength)
	dv *= clampf(home.room.yields(f), 0.0, 1.0)
	if dv < 0.01:
		return
	for p: VoxelPart in f.parts:
		if _live(p) and not p.freeze:
			p.apply_central_impulse(d * dv * p.mass)
	turned[id] = dv
	note("released", id)


func discharge(q: Dictionary, k: float) -> void:
	_sync(0.0)
	if q.get("sealed", false):
		_mist_out(q, 0.0)
		for item: Dictionary in q.stock:
			Cargo.drop(self, item, Vector3.DOWN * 0.82)
		note("blocked_blast", q.a)
		return
	_mist_out(q, k)
	for f in q.users.values():
		if is_instance_valid(f):
			_scatter(q, f, k)
	for item: Dictionary in q.stock:
		var d := _direction(q, item.where)
		if sees(item.where, (item.where as Vector3) + d * 0.52):
			Cargo.send(self, item, d, k)
		else:
			Cargo.drop(self, item, Vector3.DOWN * 0.82)
	burst_at.append({"at": q.a, "dir": q.dir, "born": age, "k": k})
	cue("snow_wind", q.a)
	note("blast", k)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if school == "earth" and not retired:
		for q: Dictionary in pockets:
			if inside(q, at, r):
				q.sealed = true
				note("banked", at)
	super(school, at, r, energy, from)


func reset_payload() -> void:
	for q: Dictionary in pockets:
		_mist_out(q, 0.0)
