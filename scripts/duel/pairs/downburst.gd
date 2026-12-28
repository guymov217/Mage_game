extends "res://scripts/duel/pairs/wind_weight.gd"
## The mark is fixed at release. Roof and occupancy are rechecked at
## the clap. A wall samples the actual incoming segment before impact.
const Draft := preload("res://scripts/duel/air_draft.gd")
const Smoke := preload("res://scripts/duel/pairs/rolling_smoke.gd")
const Cloud := preload("res://scripts/duel/pairs/steam_cloud.gd")
const Vents := preload("res://scripts/duel/pairs/steam_vents.gd")
var _tracked := false
var _spent := {}
var _chunks := {}
var _beam_sites := 0


func duration() -> float:
	return float(cfg.down_s)


func _sky(at: Vector3) -> bool:
	return sees(at + UP * 0.07, at + UP * float(cfg.height_m))


func site(at: Vector3, radius: float, kind: String) -> void:
	if not at.is_finite() or gates.size() >= int(cfg.marker_n) or not _sky(at):
		note("shelter")
		return
	var due := age + Tuning.f("combo.gravity_drop_delay_s")
	gates.append({"at":at, "kind":kind, "r":radius, "born":age, "due":due, "open":false,
		"until":due + (minf(spec.duration_s, float(cfg.wall_s)) if kind == "wall" else float(cfg.fade_s))})
	note("marker", at)
	if gates.size() == 1:
		cue("charge_hum_rise", at)


func bolt() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.45):
		site(a, float(cfg.bolt_m), "bolt")


func burst() -> void:
	var centre := feet_point() + flat_aim() * float(cfg.ring_m)
	for i in [0, -1, 1]:
		var a := ground(centre + flat_aim().cross(UP) * float(cfg.fan_m) * i)
		if a.is_finite() and sees(ev.tip, a + UP * 0.46):
			site(a, float(cfg.burst_m), "burst")


func nova() -> void:
	for a: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		site(a, float(cfg.nova_m), "nova")


func channel(ray: Dictionary) -> void:
	if _beam_sites >= 2:
		return
	var a := ground(ray.to - ray.dir * 0.09)
	if not a.is_finite() or gates.any(func(q): return a.distance_to(q.at) < float(cfg.bolt_m) * 1.39):
		return
	site(a, float(cfg.bolt_m), "beam")
	_beam_sites += 1


func wall() -> void:
	super()
	if gates.is_empty():
		return
	var mine := []
	for c: Variant in home.casts:
		if is_instance_valid(c) and not c.retired and c.source == source and c.spec.form == "wall" and c.spec.subject == "gravity" and c.spec.payload == "air":
			mine.append(c)
	while mine.size() > Tuning.i("duel.max_walls"):
		mine.pop_front().retire()


func begin(f: Fighter, _axis: Vector3, span: float) -> void:
	# One vertical change in velocity spread over the free body. The
	# arm that first met the front never becomes a tether.
	var dv := minf(float(home.room.limits().dv_mps), float(cfg.swat_mps) * Tuning.f("combo.payload_share")) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and not part.freeze:
			part.apply_central_impulse(-UP * part.mass * dv)
	if f is Creature:
		var a := f as Creature
		a.stagger = maxf(a.stagger, span)
	else:
		f.fall(span)
	note("pressed", f)


func _inside(q: Dictionary, p: Vector3, chunk: Breakable.Piece = null) -> bool:
	var v: Vector3 = p - q.at
	var top := float(cfg.height_m)
	if v.y <= 0.0 or v.y > top or v.slide(UP).length() > float(q.r):
		return false
	return open_line(q.at + UP * 0.14, p, chunk) and open_line(p, p + UP * (top - v.y), chunk)


func _clear_air(q: Dictionary) -> void:
	var a: Vector3 = q.at
	var r := float(q.r)
	var b := a + UP * float(cfg.height_m)
	if is_instance_valid(court.matter) and court.has_node("DuelSpells"):
		Draft.clear(court, a, b, r, true)
	elif is_instance_valid(court.matter):
		for cloud: Dictionary in court.matter.clouds:
			if cloud.kind == "steam" and _inside(q, cloud.centre):
				cloud.t = cloud.life
				cloud.density = 0.0
	for c: Variant in home.casts.duplicate():
		if not is_instance_valid(c) or c.retired or c == self:
			continue
		if c is Smoke:
			for bank: Dictionary in c.banks:
				if not bank.gone and _inside(q, bank.at + UP * 0.78):
					c._break(bank, "expelled")
		elif c is Cloud or c is Vents:
			c.gust(a + UP * 0.91, r)
		# Existing floating matter owns its own return to gravity.
		c.felt("gravity", a + UP * 0.87, r, 0.0, b)
	note("cleared", a)


func _clap(q: Dictionary) -> void:
	if not _sky(q.at):
		q.until = age
		note("shelter")
		return
	q.open = true
	_clear_air(q)
	for f: Fighter in others():
		if not ready_for(f) or struck.has(f.get_instance_id()):
			continue
		if q.kind == "imbue" and f.get_instance_id() != _coat_target:
			continue
		var point := skin_at(f, q.at + UP * 0.96)
		if not _inside(q, point):
			continue
		var top := Vector3(point.x, q.at.y + float(cfg.height_m), point.z)
		if pressure(f, top, -UP, 1.0 if q.kind in ["bolt", "raise"] else 0.83, point - q.at):
			note("clap", f)
	for node: Node in get_tree().get_nodes_in_group(&"ammo"):
		var b := node as Breakable.Piece
		if _chunks.size() >= int(cfg.rubble_n):
			break
		if not loose_chunk(b) or _chunks.has(b.get_instance_id()) or b.global_position.y <= (q.at as Vector3).y + 0.37:
			continue
		if _inside(q, b.global_position, b):
			_chunks[b.get_instance_id()] = true
			var dv := clampf(float(cfg.swat_mps) + b.linear_velocity.y, 0.0, Tuning.f("combo.max_push"))
			b.apply_central_impulse(-UP * dv * b.mass)
			note("dropped", b.get_instance_id())
	for p: SolidPieces.Piece in court.solid.pieces:
		if _eligible_shot(p) and _inside(q, p.pos):
			_turn(p, p.pos)
	if q.kind == "wall" and not _tracked:
		court.solid.blade_walls.append(self)
		_tracked = true
	cue("impact_floor", q.at)
	splash(q.at + UP * 0.09, UP, 13, 2.52, 0.076, [StormArt.MINT, StormArt.WHITE], 0.53)


func _eligible_shot(p: SolidPieces.Piece) -> bool:
	return p.state == SolidPieces.FLY and p.form != "beam" and not p.ward_hit and p.contacts == 0 and not p.vel.is_zero_approx() \
		and not p.has_meta(&"space_crossed") and not p.has_meta(&"catcher_hold") and not _spent.has(p.id) and (p.hits == 0 or p.has_meta(&"unique_pair"))


func _turn(p: SolidPieces.Piece, at: Vector3) -> void:
	_spent[p.id] = true
	p.pos = at
	p.vel = -UP * p.vel.length()
	p.basis = SolidPieces.basis_fwd(-UP)
	note("swatted", p.id)


func crossing(_a: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or not _tracked or not _eligible_shot(p):
		return {}
	var planar := motion.slide(UP)
	var len2 := planar.length_squared()
	var best := {}
	for q: Dictionary in gates:
		if not q.open or age >= float(q.until):
			continue
		var rel := (p.pos - (q.at as Vector3)).slide(UP)
		var r := float(q.r)
		var k := 0.0
		if rel.length_squared() > r * r:
			if len2 <= 0.0000001:
				continue
			var b := rel.dot(planar)
			var delta := b * b - len2 * (rel.length_squared() - r * r)
			if delta < 0.0:
				continue
			k = (-b - sqrt(delta)) / len2
			if k < 0.0 or k > 1.0:
				continue
		# The first possible point must be inside both the footprint
		# and the vertical interval. A steep shot can enter from above.
		var high: float = p.pos.y - (q.at as Vector3).y
		if high > float(cfg.height_m):
			if motion.y >= 0.0:
				continue
			k = maxf(k, (float(cfg.height_m) - high) / motion.y)
		elif high <= 0.0:
			if motion.y <= 0.0:
				continue
			k = maxf(k, -high / motion.y)
		if k > 1.0:
			continue
		k = minf(1.0, k + 0.0004)
		var at := p.pos + motion * k
		if k < float(best.get("fraction", INF)) and _inside(q, at):
			best = {"curtain":self, "fraction":k, "at":at, "gate":q}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or not _eligible_shot(p) or not gates.has(cut.gate) or not cut.gate.open or age >= float(cut.gate.until):
		return false
	_turn(p, cut.at)
	return true


func advance(_dt: float) -> void:
	for q: Dictionary in gates.duplicate():
		if age >= float(q.until):
			gates.erase(q)
		elif not q.open and age >= float(q.due):
			_clap(q)
		elif q.open and q.kind == "wall" and not _sky(q.at):
			gates.erase(q)
			note("shelter")
	if _tracked and gates.is_empty():
		_detach()


func _detach() -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	_tracked = false


func retire() -> void:
	_detach()
	super()


func _exit_tree() -> void:
	_detach()
	super()
