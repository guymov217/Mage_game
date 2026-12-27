extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Psychic. A splash is not a gaze. Wait for still water
## and a line from the victim's eyes to a real, reachable reflection.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Art := preload("res://scripts/duel/pairs/looking_glass_art.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var pool: Zone
var leaves: Array = []
var wakes: Array = []
var faces: Array = []
var strokes: Array = []
var ray := {}
var _reply := {}
var _used := {}
var _in_air := {}
var _broken := {}
var _until := -1.0
var _next := 0.0
var _sample := 0.0
var _sites := 0


func start() -> void:
	pool = Zone.new(self, float(cfg.flow_mps))
	pool.cap = int(cfg.max_cells)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.DEEP, "sparks":[Art.SKY,Art.ROSE], "light":Art.SKY, "n":12}


func _wet(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var k := float(cfg.jet_wet) * minf(1.0, sqrt(spec.power))
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, k)
	if not f is Creature:
		ClothLayer.soak(f, p, at, k)
	Contacts.wet(self, f, at)


func _wash(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, share_k := 1.0) -> bool:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return true
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "water"):
		return false
	var h := blow(f, p, at, d, budget * float(cfg.hit_k) * share_k, "water")
	if h == null:
		return false
	h.set_meta(&"mind_cast", cast_id)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * (1.0 if first else 0.47))
	_wet(f, p, h.point)
	if first:
		var push := d.slide(UP).normalized()
		var speed := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.81, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, flat_aim() if push.is_zero_approx() else push, speed, Art.dust(), "water")
		note("washed", p)
		splash(h.point, UP - d * 0.62, 13, 2.4, 0.068, Art.DEEP, 0.37, 1.0)
		cue("rain_fall", h.point)
	return true


func _pour(at: Vector3, radius: float) -> void:
	if not at.is_finite() or _sites >= int(cfg.lane_sites) or pool.cells.size() >= pool.cap:
		return
	var base := ground(at + UP * 0.084)
	if not base.is_finite() or pool.has(base) or _broken.has(Zone.key_of(base)):
		return
	pool.pour(base, radius)
	_sites += 1
	_until = age + float(cfg.pool_s)
	if not told.has("mirror"):
		cue("snow_glint", base)
		note("mirror", base)


func bolt() -> void:
	var p := throw_body("water", budget * float(cfg.hit_k), _arrive, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
		cue("rain_blown", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if _wash(f, hit.part, hit.at, hit.dir):
			_pour(skin_at(f, hit.at), float(cfg.pool_m))
	else:
		var spot: Vector3 = hit.at - hit.dir * 0.124
		_pour(spot, float(cfg.pool_m))
		splash(spot, UP, 15, 2.62, 0.063, Art.DEEP)


func _stroke(a: Vector3, b: Vector3) -> void:
	strokes.append({"a":a,"b":b,"born":age})


func burst() -> void:
	for who: Array in near(ev.tip, float(cfg.fan_m)):
		var p: VoxelPart = who[2]
		var d := ev.tip.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP)) <= deg_to_rad(float(cfg.fan_deg)):
			if _wash(who[0], p, p.global_position, d):
				_pour(p.global_position, float(cfg.pool_m))
	for j in range(-3,4):
		var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * j / 3.0)
		var base := ground(feet_point() + d * (float(cfg.fan_m) - 0.55))
		if base.is_finite() and sees(ev.tip, base + UP * 0.09):
			_stroke(ev.tip, base + UP * 0.1)
			_pour(base, float(cfg.lane_m))


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func _lane(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or age < _next:
		return
	_next = age + float(cfg.beat_s)
	var h: Dictionary = ray.hit
	if h.get("fighter") != null:
		if not _wash(h.fighter, h.part, ray.to, ray.dir, float(cfg.beam_k) / float(cfg.hit_k)):
			return
	var a: Vector3 = ray.from
	var b: Vector3 = ray.to
	var n := clampi(ceili(a.distance_to(b) / float(cfg.lane_m)), 1, int(cfg.lane_sites))
	for i in n:
		var p := b.lerp(a, float(i)/n)
		if sees(a, p.lerp(a, 0.03)):
			_pour(p, float(cfg.lane_m))


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for base: Vector3 in row(5, float(cfg.mirror_m)):
		if sees(mid + UP * 0.23, base + UP * 0.23) and sees(base + UP * 0.09, base + UP * 2.06):
			leaves.append({"at":base,"dir":flat_aim(),"tall":false,"end":float(cfg.wall_s),"born":age})
	if not leaves.is_empty():
		cue("ice_grow", mid)


func raise() -> void:
	var base := spot_ahead()
	if not base.is_finite():
		return
	leaves.append({"at":base,"dir":flat_aim(),"tall":true,"end":float(cfg.tower_s),"born":age})
	_pour(base, float(cfg.pool_m))
	cue("chunk_rise", base)


func _standing(e: Dictionary) -> void:
	var at: Vector3 = e.at + UP * 1.12
	var far := float(cfg.spring_m if e.tall else cfg.wall_touch_m)
	for who: Array in near(at, far):
		var f: Fighter = who[0]
		var p: VoxelPart = who[2]
		var delta := p.global_position - at
		var to := delta.normalized()
		if not e.tall and absf(delta.dot(flat_aim().cross(UP))) > 0.77:
			continue
		if e.tall and not delta.slide(UP).is_zero_approx():
			e.dir = delta.slide(UP).normalized()
		if not struck.has(f.get_instance_id()):
			_stroke(at, p.global_position)
			if not _wash(f, p, p.global_position, to):
				continue
		_reflect(f, at, false)


func nova() -> void:
	var base := feet_point() + UP * 0.45
	for who: Array in near(base, float(cfg.nova_m)):
		var p: VoxelPart = who[2]
		if _wash(who[0], p, p.global_position, base.direction_to(p.global_position)):
			_pour(p.global_position, float(cfg.pool_m))
	for foot: Vector3 in ring(11, float(cfg.nova_m) * 0.7):
		_stroke(base, foot + UP * 0.085)
		_pour(foot, float(cfg.pool_m) * 0.78)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func _underfoot() -> void:
	var f := sprung(true)
	if f == null:
		return
	var at: Vector3 = trap.at
	var p := leg(f)
	if p != null and sees(at + UP * 0.09, p.global_position):
		_wash(f, p, p.global_position, (flat_aim() + UP * 0.18).normalized())
		_pour(at, float(cfg.pool_m))
		_stroke(at + UP * 0.064, p.global_position)
	trap.clear()


func imbue() -> void:
	set_coat(_shed)
	cue("snow_glint", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	if h.school != "ice":
		_reply = coat_hit(h, p.global_position)


func _clutched() -> void:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and (source.grabbed_by == w or source.grabbed_by == w.f):
			_reply = {"at":source.torso.global_position,"slot":w.f.slot}
			break
	for g: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if g is Grip and not g.done and g.f == source and is_instance_valid(g.pair) and is_instance_valid(g.pair.source):
			_reply = {"at":source.torso.global_position,"slot":g.pair.source.slot}
			break
	if not _reply.is_empty():
		coat = 0.0
		note("shed", source.torso)


func _coat_flash() -> void:
	var from: Vector3 = _reply.at
	for who: Array in near(from, float(cfg.coat_m)):
		var f: Fighter = who[0]
		if not coat_from(f, _reply):
			continue
		var p: VoxelPart = who[2]
		_stroke(from, p.global_position)
		if _wash(f, p, p.global_position, from.direction_to(p.global_position)):
			_reflect(f, from, false)
		break
	_reply.clear()


func _reflect(f: Fighter, at: Vector3, down: bool) -> void:
	var id := f.get_instance_id()
	if _used.has(id) or blocked.has(id) or DuelDodge.passing(f) or not Sight.sees(self, f, at, down):
		return
	_used[id] = true
	if Mind.invert(self, f, Mind.span(self)):
		note("wink", f)
		cue("snow_glint", at)
		wakes.append({"at":at,"born":age,"wink":true})
	else:
		note("resisted", f)


func _clear(f: Fighter, why: String) -> void:
	if Mind.owns(self,f):
		Mind.clear_cast(self,f)
		note(why, f)


func _crack_pool(at: Vector3, r: float, why: String) -> void:
	var touched := false
	for k: Vector2i in pool.around(at,r):
		if _broken.has(k) and why != "frozen" and why != "dried":
			continue
		if not sees(at + UP * 0.073, pool.place(k) + UP * 0.073):
			continue
		_broken[k] = why
		touched = true
	for e: Dictionary in leaves.duplicate():
		if why != "stamped" and at.distance_to(e.at + UP * clampf(at.y-e.at.y,0.0,1.96)) <= r:
			leaves.erase(e)
			touched = true
	if not trap.is_empty() and why != "stamped" and at.distance_to(trap.at) <= r:
		trap.clear()
		touched = true
	if touched:
		note(why, at)
		wakes.append({"at":at,"born":age,"wink":false})


func _footsteps() -> void:
	faces.clear()
	for f: Fighter in others():
		var id := f.get_instance_id()
		if f.in_air():
			_in_air[id] = true
			continue
		var landed := _in_air.has(id)
		_in_air.erase(id)
		var soles := pool.under(f)
		if soles.is_empty():
			continue
		var key: Vector2i = soles[0]
		var at := pool.place(key) + UP * 0.091
		if landed or DuelDodge.passing(f):
			_crack_pool(at, float(cfg.pool_m) + 0.25, "stamped")
			_clear(f,"steady")
			continue
		if _broken.has(key):
			continue
		var e: Dictionary = pool.cells[key]
		if float(e.t) < float(cfg.settle_s):
			continue
		var p := leg(f)
		if p == null or not sees(at, p.global_position):
			continue
		if not struck.has(id) and not blocked.has(id):
			_wash(f, p, p.global_position, flat_aim())
		if not blocked.has(id):
			var view := _mirror_of(f, at)
			faces.append({"at":view,"f":f})
			_reflect(f, view, true)


## Test the patch in front of the toes. The sole of a boot is
## usually off to the side of the player's actual line of sight.
func _mirror_of(f: Fighter, fallback: Vector3) -> Vector3:
	var brow := Sight.point(f)
	if not brow.is_finite():
		return fallback
	var way := Vector3.ZERO
	if f is Creature and f.brain != null:
		way = f.brain.gaze_axis().slide(UP).normalized()
	else:
		for w: Wizard in court.wizards:
			if is_instance_valid(w) and w.f == f:
				way = Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
				break
	for i in [0.65,0.38,0.22]:
		var point := Vector3(brow.x, fallback.y, brow.z) + way * float(i)
		var key := Zone.key_of(point)
		if pool.has(point) and not _broken.has(key) and float(pool.cells[key].t) >= float(cfg.settle_s):
			return point
	return fallback


func cold(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"glass_bent") or p.pos.distance_to(at) > r + p.radius or not sees(at,p.pos):
			continue
		p.set_meta(&"glass_bent", true)
		var angle := float(cfg.deflect_rad)
		p.vel = p.vel.rotated(UP,angle if p.vel.cross(at - p.pos).y >= 0.0 else -angle)
		note("deflected", p.pos)
	_crack_pool(at, r, "frozen")


func flame(at: Vector3, r: float) -> void:
	_crack_pool(at,r,"dried")


func _light(a: Vector3, b: Vector3, r: float, skin: Fighter) -> void:
	for f: Fighter in others():
		if not Mind.owns(self,f):
			continue
		var p := Sight.brow(f)
		if p == null:
			continue
		var pos := p.global_position
		var lit := Geometry3D.get_closest_point_to_segment(pos, a, b) if a.distance_to(b) > 0.001 else b
		if f == skin or (pos.distance_to(lit) <= r + p.half_ext.length() and sees(lit,pos)):
			_clear(f,"clarity")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light":
		_light(at, at, r, null)


func lit_segment(a: Vector3, b: Vector3, r: float, skin: Fighter = null) -> void:
	_light(a,b,r,skin)


func wet_at(at: Vector3) -> bool:
	return pool != null and pool.has(at) and _broken.get(Zone.key_of(at),"") not in ["frozen","dried"]


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,float(trap.r)):
		return trap.at
	for e: Dictionary in leaves:
		if near_flat(e.at,at,float(cfg.spring_m if e.tall else cfg.wall_touch_m)):
			return e.at
	var spot := pool.near(at,0.76)
	return spot if spot.is_finite() and not _broken.has(Zone.key_of(spot)) else Vector3.INF


func work(dt: float) -> void:
	wakes = wakes.filter(func(w): return age - float(w.born) < float(cfg.wink_s if w.wink else cfg.stamp_s))
	strokes = strokes.filter(func(s): return age - float(s.born) < float(cfg.shimmer_s))
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if not trap.is_empty():
		_underfoot()
	if coat > 0.0 and is_instance_valid(source):
		_clutched()
	if not _reply.is_empty():
		_coat_flash()
	_lane(dt)
	if age < _until:
		pool.grow(dt)
	elif not pool.cells.is_empty():
		pool.cells.clear()
		pool.pours.clear()
		faces.clear()
	if age < _sample:
		return
	_sample = age + float(cfg.search_s)
	if not pool.cells.is_empty():
		_footsteps()
	for e: Dictionary in leaves.duplicate():
		if age >= e.end:
			leaves.erase(e)
		elif age >= float(cfg.arm_s):
			_standing(e)


func busy() -> bool:
	return not leaves.is_empty() or not pool.cells.is_empty() or not wakes.is_empty() or not strokes.is_empty() or not _reply.is_empty() or Mind.busy(self)


func retire() -> void:
	super()
	for f: Fighter in others():
		Mind.clear_cast(self,f)
	pool.cells.clear()
	pool.pours.clear()
	leaves.clear()
	faces.clear()
	ray.clear()
	_reply.clear()
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	Art.paint(self, out)
