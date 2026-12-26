extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Lightning. A real water jet first. One flat discharge on
## exposed wet bodies together, not a search for the next conductor.
## Afterwards a fresh footfall draws current. Standing still cannot tick.
const Art := preload("res://scripts/duel/pairs/charged_art.gd")
const Path := preload("res://scripts/duel/pairs/arc_path.gd")
const Earth := preload("res://scripts/duel/pairs/ground_arc.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var pool: Zone
var posts := []
var marks := []
var fountains := []
var rushes := []
var live_wire := true
var snap_at := INF
var snapped := -INF
var _expires := -INF
var _beam_next := 0.0
var _reply := {}
var _direct := {}
var _feet := {}
var _spent := {}
var _insulated := {}


func start() -> void:
	pool = Zone.new(self, float(cfg.growth_mps))
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.SEA, "sparks": [Art.FOAM, Art.YELLOW], "light": Art.FOAM, "n": 13}


func busy() -> bool:
	return not pool.cells.is_empty() or not marks.is_empty() or not rushes.is_empty() or not _reply.is_empty() or is_finite(snap_at)


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, by_size("size_m"), 1.0)
	cue("rain_blown", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		var dir := ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.fan_deg)))
		_send(ev.tip, (dir - UP * absf(i) * 0.26).normalized(), float(cfg.fan_m), 1.0 / 3.0)
	cue("bubble_out", ev.tip)


func _send(from: Vector3, dir: Vector3, r: float, k: float) -> void:
	var p := throw_body("water", budget * k, _impact.bind(r), Art.jet, from, dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false


func _impact(p: SolidPieces.Piece, hit: Dictionary, r: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var seed := at + (hit.normal as Vector3) * 0.09
	var f: Fighter = hit.get("fighter")
	if f != null:
		if not _jet(f, hit.part, at, hit.dir):
			return
		if not f is Creature:
			seed = f.torso.global_position
	else:
		var prop := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(prop) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(prop, at, "water")
	var foot := ground(seed)
	if foot.is_finite() and sees(seed, foot + UP * 0.048):
		_pour(foot, r)
	_arm(seed)
	splash(at, UP, 19, 3.9, 0.079, Art.SEA, 0.24, 1.0)


func _soak(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(Matter.current):
		return
	var k := float(cfg.wet) * minf(1.0, sqrt(spec.power))
	Matter.current.wet_part(p, k)
	if not f is Creature:
		ClothLayer.soak(f, p, at, k)
	Contacts.wet(self, f, at)


func _jet(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return false
	if spec.form in ["bolt", "burst", "beam"] and warded(f, d, at, "water"):
		return false
	var key := f.get_instance_id()
	if _direct.has(key):
		return true
	_soak(f, p, at)
	_direct[key] = {"p": p, "d": d}
	if live_wire and is_finite(snapped) and not _spent.has(key):
		# A later burst nozzle or a swept ray can wet a fresh target.
		# Local contact only, never another arena-wide snap.
		_shock(f, p, at, d, false)
	note("washed", f)
	_arm(at)
	return true


func _arm(at: Vector3) -> void:
	if live_wire and not is_finite(snap_at) and not is_finite(snapped):
		snap_at = age + float(cfg.snap_s)
		note("wet_front", at)
		cue("charge_hum_rise", at)


func _pour(at: Vector3, r: float) -> void:
	var key := Zone.key_of(at)
	if _insulated.has(key) or pool.cells.has(key) or pool.cells.size() >= pool.cap:
		return
	pool.pour(at, r)
	if not _insulated.is_empty():
		var row_: Dictionary = pool.pours.back()
		row_.todo = row_.todo.filter(func(v): return not _insulated.has(v[1]))
	_expires = age + float(cfg.wet_s)
	if not told.has("poured"):
		note("poured", at)
	_arm(at + UP * 0.14)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for base: Vector3 in row(int(cfg.row_n), spec.radius_m):
		if sees(mid + UP * 0.16, base + UP * 0.16):
			posts.append(base)
			_pour(base, float(cfg.wall_m))
	cue("rain_fall", mid)


func nova() -> void:
	var r := minf(float(cfg.rim_m), spec.radius_m)
	for at: Vector3 in ring(int(cfg.nova_n), r):
		_pour(at, float(cfg.nova_m))
		fountains.append(at)
	cue("bubble_pop", feet_point())


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	var mid := spot_ahead()
	if mid.is_finite():
		_pour(mid, float(cfg.raise_m))
		for at: Vector3 in ring(5, 1.22, mid):
			fountains.append(at)
		cue("bubble_out", mid)


func imbue() -> void:
	set_coat(_answer)
	cue("charge_hum_rise", source.torso.global_position)


func _answer(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		coat = 0.0
		_reply = {"from": sleeve.global_position, "dir": -h.velocity.normalized()}
		note("burst_coat")


func _return_jet() -> void:
	var q := _reply
	_reply = {}
	if not home.live() or not is_instance_valid(source) or not source.alive:
		return
	var d: Vector3 = q.dir if not q.dir.is_zero_approx() else flat_aim()
	_send(q.from, d, float(cfg.fan_m), 1.0)
	note("aim", d)
	note("charges", 1)
	cue("rain_blown", q.from)


func _beam(ray: Dictionary) -> void:
	var start_at: Vector3 = ray.from
	var end: Vector3 = ray.to
	var hit: Dictionary = ray.hit
	if not hit.is_empty() and hit.fighter != null:
		if not _jet(hit.fighter, hit.part, end, ray.dir):
			held = -1.0
			return
	rushes.append({"a": start_at, "b": end, "t": age})
	var n := ceili(start_at.distance_to(end) / float(cfg.lane_m))
	for i in range(1, n + 1):
		var q := start_at.lerp(end, float(i) / n)
		var at := ground(q)
		if at.is_finite() and flat_gap(source, at) > 1.18 and sees(q, at + UP * 0.06):
			_pour(at, float(cfg.lane_m))
	if not hit.is_empty() and not told.has("stream"):
		note("stream", end)
		cue("rain_blown", end)


## A real sole enters the sheet. Higher contacts need a physical curtain
## or fountain. A dry bystander above the floor is not an extra link.
func _contact(f: Fighter) -> Dictionary:
	var low := leg(f)
	if not f.in_air() and is_instance_valid(low):
		var feet := pool.under(f)
		if not feet.is_empty():
			var wet := pool.place(feet[0])
			var p := brushes(f, wet, 0.5)
			return {"p": p if p != null else low, "root": wet + UP * 0.09}
	for base: Vector3 in posts:
		var from := base + UP * clampf(f.torso.global_position.y - base.y, 0.12, float(cfg.wall_h))
		var p := brushes(f, from, float(cfg.wall_m))
		if p != null and sees(from, p.global_position):
			return {"p": p, "root": from}
	for base: Vector3 in fountains:
		var from := base + UP * (0.68 if spec.form == "nova" else 0.89)
		var p := brushes(f, from, 0.84)
		if p != null and sees(from, p.global_position):
			return {"p": p, "root": from}
	return {}


## Resolve every path from the water itself. Never route a later hit
## through the body of a previous victim. No preference for metal.
func _snap() -> void:
	snapped = age
	snap_at = INF
	var origin: Vector3 = told.wet_front
	var n := 0
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
			continue
		var id := f.get_instance_id()
		var contact := _contact(f)
		if contact.is_empty() and not Path.wet(self, f):
			continue
		var direct: Dictionary = _direct.get(id, {})
		var root: Vector3 = contact.get("root", origin)
		var p: VoxelPart = direct.get("p", contact.get("p", f.torso))
		if not is_instance_valid(p) or p.missing or p.severed or not sees(root, p.global_position):
			continue
		var way: Vector3 = direct.get("d", root.direction_to(p.global_position))
		if _shock(f, p, root, way, false):
			n += 1
			if not contact.is_empty():
				_feet[id] = f.torso.global_position
	note("snap", n)
	cue("fuse_spit", origin)


func _shock(f: Fighter, p: VoxelPart, root: Vector3, d: Vector3, step: bool) -> bool:
	var target := p.global_position
	var rod := Earth.stop(court, root, target)
	if rod.is_finite():
		rushes.append({"a": root, "b": rod, "t": age, "grounded": true})
		note("rod", rod)
		return false
	var id := f.get_instance_id()
	if step or (not _direct.has(id) and not _contact(f).is_empty()):
		_soak(f, p, target)
	if d.is_zero_approx():
		d = flat_aim()
	var k := float(cfg.step_k if step and _spent.has(id) else cfg.jet_k)
	if f == source:
		k *= 0.74
	var h := blow(f, p, target, d, budget * k, "lightning", "burn", float(cfg.heat) * k)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"charged_water", true)
	h.charge_e = float(cfg.charge) * k * Tuning.f("combo.payload_share")
	if _direct.has(id) or step:
		h.wet = float(cfg.wet) * 0.35
	if not _spent.has(id):
		eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.72, 1.0))
		var span := float(cfg.limp_s) * float(home.room.dazes(f))
		if not Knockback.guarded(f) and RuneTrap.claim_control(f, span):
			f.stagger = maxf(f.stagger, span)
			note("limp", f)
		var away := d.slide(UP).normalized()
		if away.is_zero_approx():
			away = flat_aim()
		pay_off(f, (away + UP * 0.18).normalized(), float(cfg.recoil_mps), Art.flash(), "lightning")
	_spent[id] = age
	marks.append({"p": p, "f": f, "start": age})
	note("backwash" if f == source else "spark", f)
	return true


func _step_current() -> void:
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
			continue
		var id := f.get_instance_id()
		var pos := f.torso.global_position
		var contact := _contact(f)
		if contact.is_empty():
			_feet.erase(id)
			continue
		if _feet.has(id) and (pos - _feet[id] as Vector3).slide(UP).length() < float(cfg.step_m):
			continue
		if age < float(_spent.get(id, -INF)) + float(cfg.cool_s) or left_for(f) <= 0.05:
			continue
		_feet[id] = pos
		if not sees(contact.root, contact.p.global_position):
			continue
		if _shock(f, contact.p, contact.root, (contact.root as Vector3).direction_to(pos), true):
			note("footfall", f)


func work(dt: float) -> void:
	marks = marks.filter(func(v): return age - v.start < float(cfg.sheen_s))
	rushes = rushes.filter(func(v): return age - v.t < float(cfg.beam_step_s) + 0.08)
	if retired:
		_empty()
		_reply.clear()
		snap_at = INF
		held = -1.0
		coat = 0.0
		for p: SolidPieces.Piece in thrown:
			if p.in_flight():
				p.state = SolidPieces.GONE
		return
	if not _reply.is_empty():
		_return_jet()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	var ray := stream(dt)
	if not ray.is_empty() and age >= _beam_next:
		_beam_next = age + float(cfg.beam_step_s)
		_beam(ray)
	var caught := sprung()
	if caught != null:
		_pour(trap.at, float(trap.r))
		trap.clear()
	if not pool.cells.is_empty():
		if age < _expires:
			pool.grow(dt)
		else:
			_empty()
	if live_wire and age >= snap_at:
		_snap()
	elif live_wire and is_finite(snapped) and not pool.cells.is_empty():
		_step_current()


func wet_at(at: Vector3) -> bool:
	return pool.has(at)


func _empty() -> void:
	pool.cells.clear()
	pool.pours.clear()
	fountains.clear()
	posts.clear()


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if retired or school not in ["earth", "ice"]:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or at.distance_to(p.pos) > r + p.radius or not sees(at, p.pos):
			continue
		if school == "ice" and not p.has_meta(&"bent_jet"):
			var sign_ := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			p.vel = p.vel.rotated(UP, sign_ * float(cfg.deflect_rad))
			p.set_meta(&"bent_jet", true)
			note("deflected", p.pos)
			cue("snow_glint", p.pos)
		elif school == "earth":
			p.state = SolidPieces.GONE
			note("grounded", p.pos)
	if school != "earth" or not live_wire:
		return
	var close := not pool.around(at, r).is_empty() or (not trap.is_empty() and at.distance_to(trap.at) <= r)
	if coat > 0.0 and is_instance_valid(source):
		close = close or at.distance_to(source.torso.global_position) <= r
	if close:
		live_wire = false
		snap_at = INF
		trap.clear()
		coat = 0.0
		held = -1.0
		note("grounded", at)
		cue("impact_earth", at)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	_cut(at, r, false)


func cold(at: Vector3, r: float) -> void:
	_cut(at, r, true)


func _cut(at: Vector3, r: float, frost: bool) -> void:
	var patch := pool.around(at, r)
	if patch.is_empty():
		return
	if frost and ice == null:
		make_ice(float(cfg.ice_s))
	for k: Vector2i in patch:
		_insulated[k] = true
		if frost:
			var cell: Dictionary = pool.cells[k]
			cell.t = 0.0
			ice.cells[k] = cell
		pool.cells.erase(k)
	for front: Dictionary in pool.pours:
		front.todo = front.todo.filter(func(v): return not _insulated.has(v[1]))
	posts = posts.filter(func(v): return pool.has(v))
	fountains = fountains.filter(func(v): return pool.has(v))
	if pool.cells.is_empty():
		_empty()
		snap_at = INF
	note("frozen" if frost else "dried", patch.size())
	cue("ice_grow" if frost else "steam_hiss", at)


func hazard(at: Vector3) -> Vector3:
	if live_wire:
		var wet := pool.near(at, 0.52)
		if wet.is_finite():
			return wet
	return ice.near(at, 0.43) if ice != null else Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if live_wire and is_finite(snapped) and age - snapped < float(cfg.sheen_s):
		return [{"at": told.wet_front, "c": Art.YELLOW, "e": 1.06, "r": 1.74}]
	return []
