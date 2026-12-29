extends "res://scripts/duel/pairs/pair_forms.gd"
## Light then Fire. Each pinpoint stays on the struck surface. No fire
## during the warning window, then real cloth, skin or wood catches.
const Beam := preload("res://scripts/duel/pairs/burning_ray.gd")
const Fibre := preload("res://scripts/duel/pairs/burning_fibre.gd")
const Art := preload("res://scripts/duel/pairs/burning_glass_art.gd")
const Silk := preload("res://scripts/duel/pairs/scythe_silk.gd")
var silk := Silk.new()
var seeds := []
var rays := []
var dark := []
var posts := []
var lens := Vector3.INF
var ring_at := Vector3.INF
var _next_sample := 0.0
var _next_lens := 0.0
var _next_sweep := 0.0
var _entered := {}
var _caught := {}
var _marked := {}


func start() -> void:
	silk.setup(home, court)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.AMBER, Art.GOLD], "sparks": [Art.HOT], "light": Art.GOLD, "n": 12}


func busy() -> bool:
	return not seeds.is_empty() or not rays.is_empty() or not posts.is_empty() or lens.is_finite() or not silk.hems.is_empty()


func trace(a: Vector3, b: Vector3, k: float) -> void:
	if rays.size() >= 36:
		rays.pop_front()
	rays.append({"a": a, "b": b, "born": age, "k": k})


func bolt() -> void:
	Beam.fire(self, ev.tip, ev.aim_dir, by_size("reach_m"), 1.0)
	cue("prism_ray", ev.tip)


func burst() -> void:
	var axis := ev.aim_dir.cross(UP).normalized()
	for i in [-1, 0, 1]:
		# Parallel pinpoints. The three widening holes meet along the sleeve.
		Beam.fire(self, ev.tip + axis * float(cfg.burst_m) * i, ev.aim_dir, by_size("reach_m") * 0.69, 1.0 / 3.0)
	cue("prism_split", ev.tip)


func beam() -> void:
	super()
	cue("prism_ray", ev.tip)


func wall() -> void:
	lasting = true
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for p: Vector3 in row(9, spec.radius_m):
		if sees(mid + UP * 0.56, p + UP * 0.56):
			posts.append(p)
	# Crossing cloth includes real banner meshes and closed wooden doors.
	var side := flat_aim().cross(UP)
	for h in [0.48, 1.23, 1.81]:
		for d: Vector3 in [side, -side]:
			Beam.fire(self, mid + UP * h, d, spec.radius_m, 0.33)
	cue("charge_hum_rise", mid)


func nova() -> void:
	ring_at = feet_point()
	var r := minf(spec.radius_m, 2.5)
	posts = ring(23, r)
	cue("fuse_light", ring_at)


func rune() -> void:
	var point := spot_ahead()
	if point.is_finite():
		lasting = true
		set_trap(point, spec.radius_m)
		cue("rune_carve", point)


func raise() -> void:
	var point := spot_ahead()
	if point.is_finite():
		lasting = true
		lens = point + UP * 2.27
		_next_lens = 0.31
		cue("prism_ray", lens)


func imbue() -> void:
	set_coat(_shed)
	cue("fuse_light", ev.tip)


func _shed(h: HitEvent, sleeve: VoxelPart) -> void:
	if not is_instance_valid(sleeve):
		return
	# A distant strike only knocks sparks off. The hot tip must actually
	# reach an enemy, even when the source was hit first.
	splash(sleeve.global_position, -h.velocity.normalized(), 8, 1.65, 0.045, [Art.AMBER, Art.GOLD])
	note("shed")


func focus(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, hat_cell := -1) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+fire" and (not is_instance_valid(f) or _allied_summon(f) or (not f is Creature and friend(f))):
		return
	if fuel_soaked(f):
		return
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return
	if d.is_zero_approx():
		d = flat_aim()
	d = d.normalized()
	if spec.form in ["bolt", "burst", "beam", "raise"] and warded(f, d, at, "light"):
		return
	if hat_cell < 0 and not f is Creature:
		at = _comes_in(p, at, d)
	var e := Fibre.pin(f, p, at, d, k, age, hat_cell)
	var id := f.get_instance_id()
	if not _entered.has(id) and not e.hat:
		_entered[id] = true
		# The entry keeps no_auto_ignite through the story room, too.
		var h := blow(f, p, at, d, budget * float(cfg.entry_k) * k, "light", "burn")
		if h != null:
			if f is Creature:
				e.entry_pending = true
			h.set_meta(&"bone_safe", true)
			note("pit", at)
		var away := d.slide(UP)
		away = flat_aim() if away.length() < 0.05 else away.normalized()
		pay_off(f, away, float(cfg.recoil_mps), Art.flash(), "light")
	if not _place(e):
		return
	if e.hat:
		note("brim", e.at)


func board(b: Breakable, at: Vector3, d: Vector3, k: float) -> void:
	if not b.broken and _place(Fibre.make_seed(b, at, d, k, age)):
		note("wood", at)


func banner(h: Dictionary, at: Vector3, d: Vector3, k: float) -> void:
	var e := Fibre.make_seed(h.mi, at, d, k, age)
	e.banner = h
	if _place(e):
		note("silk", at)


func _place(e: Dictionary) -> bool:
	if seeds.size() >= int(cfg.seed_max) or retired:
		return false
	for hot: Dictionary in seeds:
		if hot.node == e.node and (hot.local as Vector3).distance_to(e.local) < float(cfg.seed_gap_m):
			return false
	if Fibre.wet(self, e):
		splash(e.at, UP, 9, 0.86, 0.052, [Art.SMOKE, Art.GOLD])
		cue("steam_hiss", e.at)
		note("damp", e.at)
		return false
	seeds.append(e)
	note("pinpoints", int(told.get("pinpoints", 0)) + 1)
	cue("fuse_light", e.at)
	return true


func _catch(e: Dictionary) -> void:
	e.lit = true
	note("caught", age)
	cue("wildfire_catch", e.at)
	splash(e.at, e.n, 11, 1.76, 0.048, [Art.AMBER, Art.GOLD], 0.81)
	if e.banner != null:
		if silk.hangings.has(e.banner):
			var y: float = e.local.y
			var bb: AABB = e.banner.bounds
			if y > bb.position.y + 0.02 and y < bb.end.y - 0.02:
				silk._fall(self, e.node, int(e.banner.surface), y, -e.n)
				silk.hangings.erase(e.banner)
				note("hem", e.at)
		return
	if e.node is Breakable:
		if is_instance_valid(Matter.current):
			Matter.current.contact_prop(e.node, e.at, "fire")
		note("kindled", e.at)
		return
	Fibre.catch_edge(self, e)
	if e.hat:
		return
	var f: Fighter = e.f
	var p: VoxelPart = e.p
	var id := f.get_instance_id()
	var k := float(e.k)
	# One short flame per body. Story makes its own fire spot from heat.
	var seconds := float(cfg.flame_s) * minf(1.0, k * 2.0)
	var kind := "burn"
	var heat := 0.0
	if f is Creature:
		if _caught.has(id):
			kind = "blunt"
		else:
			heat = seconds / maxf(0.001, Tuning.f("matter.burn_spot_s"))
	var h := blow(f, p, e.at, -e.n, budget * float(cfg.catch_k) * k, "fire", kind, heat)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	if not _caught.has(id):
		_caught[id] = true
		if not f is Creature:
			e.spot = Fire.add_spot(p, "fire", seconds, e.at)
	note("burned", p.part_name)


func _step(e: Dictionary, dt: float) -> bool:
	if not Fibre.follow(self, e):
		return false
	if Fibre.wet(self, e) or Fibre.slap(self, e, dt):
		_cool(e, "slapped" if float(e.pause) >= float(cfg.slap_s) else "quenched")
		return false
	var t := age - float(e.born)
	if not e.lit and age >= float(e.next):
		e.next = age + float(cfg.step_s)
		Fibre.open(self, e, t)
	if not e.lit and t >= float(cfg.smoulder_s):
		_catch(e)
	return t < float(cfg.smoulder_s) + float(cfg.flame_s)


func _cool(e: Dictionary, why: String) -> void:
	if e.lit:
		Fibre.douse(e)
	cue("steam_hiss", e.at)
	splash(e.at, UP, 12, 1.04, 0.058, [Art.SMOKE, Art.MIST])
	note(why, e.at)


func water(at: Vector3, r: float) -> void:
	for e: Dictionary in seeds.duplicate():
		if Fibre.follow(self, e) and at.distance_to(e.at) <= r and sees(at, e.at):
			_cool(e, "quenched")
			seeds.erase(e)


func shade(at: Vector3, r: float) -> void:
	dark.append({"at": at, "r": r, "ends": age + float(cfg.shadow_s)})
	note("shade", at)


func work(dt: float) -> void:
	silk.step(dt)
	rays = rays.filter(func(row): return age - float(row.born) < float(cfg.delay_s))
	dark = dark.filter(func(row): return age < float(row.ends))
	for e: Dictionary in seeds.duplicate():
		if not _step(e, dt):
			seeds.erase(e)
	if retired or age > spec.duration_s:
		lens = Vector3.INF
		if spec.form == "wall":
			posts.clear()
	if retired:
		return
	var line := stream(dt)
	if not line.is_empty() and age >= _next_sample:
		_next_sample = age + float(cfg.sample_s)
		Beam.fire(self, line.from, line.dir, float(cfg.beam_m), 0.28)
	var f := sprung()
	if f != null:
		_touch(f, trap.at + UP * 0.086, true)
		trap.clear()
	if lens.is_finite() and age >= _next_lens:
		_next_lens = age + float(cfg.lens_s)
		_lens()
	if age >= _next_sweep:
		_next_sweep = age + float(cfg.sweep_s)
		if not posts.is_empty():
			_crossing()
		if coat > 0.0:
			_wand()


func _touch(f: Fighter, from: Vector3, boot: bool) -> void:
	var p := leg(f) if boot else brushes(f, from, 1.48)
	if p == null:
		return
	var at := p.global_position
	if not sees(from, at):
		return
	var d := from.direction_to(at)
	trace(from, at, 0.59)
	focus(f, p, at, d, 1.0)


func _crossing() -> void:
	var ground_ring := spec.form == "nova"
	for f: Fighter in others():
		if _marked.has(f) or (ground_ring and f.in_air()):
			continue
		for base: Vector3 in posts:
			if flat_gap(f, base) > float(cfg.nova_band_m if ground_ring else cfg.wall_half_m):
				continue
			var from := base + UP * (0.11 if ground_ring else float(cfg.wall_high_m) * 0.48)
			if not ground_ring and absf(skin_at(f, from).y - from.y) > float(cfg.wall_high_m) * 0.5:
				continue
			_touch(f, from, ground_ring)
			if struck.has(f.get_instance_id()):
				_marked[f] = true
			break
	if ground_ring and age > 0.39:
		posts.clear()


func _wand() -> void:
	var tip: Vector3 = ev.caster.tip()
	for f: Fighter in others():
		var p := brushes(f, tip, float(cfg.melee_m))
		if p == null or not sees(tip, p.global_position):
			continue
		var at := p.to_global(p.to_local(tip).clamp(-p.half_ext, p.half_ext))
		focus(f, p, at, tip.direction_to(p.global_position), 1.0)
		coat = 0.0
		note("burst_coat", at)
		break


func _lens() -> void:
	var bodies := near(lens, float(cfg.lens_m))
	bodies.sort_custom(func(a: Array, b: Array): return a[1] < b[1])
	for row_: Array in bodies:
		var f: Fighter = row_[0]
		var cloth := skin_at(f, lens)
		if not f is Creature:
			cloth -= UP * f.torso.half_ext.y * 0.39
		var d := lens.direction_to(cloth)
		Beam.fire(self, lens, d, float(cfg.lens_m), 0.72)
		note("focused", f)
		return


func hazard(at: Vector3) -> Vector3:
	for base: Vector3 in posts:
		if near_flat(base, at, float(cfg.wall_half_m)):
			return base
	if lens.is_finite() and at.distance_to(lens) <= float(cfg.lens_m):
		return lens
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	var out := []
	for e: Dictionary in seeds:
		out.append({"at": e.at, "c": Art.AMBER, "e": 0.93 if e.lit else 0.38, "r": 0.81})
	return out
