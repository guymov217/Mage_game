extends Node3D
## One ordered reaction per deliberate cast (not a recognizer's runner-up).
## A cast shares a control ledger across copies, shrapnel and beam windows. Damage
## stays in HitQueue. The director can drop the picture without deleting a field.
const Surface := preload("res://scripts/spells/spell_surface.gd")
const Look = preload("res://scripts/ordan/vfx/mixed_fx.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const UP := Vector3.UP

var spec: SpellSpec
var source: Fighter
var start := Vector3.ZERO
var aim := Vector3.FORWARD
var cfg: Dictionary
var rule: Dictionary
var key := ""
var kind := ""
var shape := ""
var age := 0.0
var deadline := 0.0
var share := 0.0
var power := 0.0
var radius := 0.0
var touched := {}
var controlled := {}
var surfaces := {}
var active: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var record: Array[Dictionary] = []
var grips: Array[Dictionary] = []
var wall_ref: SpellFx
var _solid_face: BoxShape3D
var cast_id := 0
var spent := false
var inverse := false
var heat := 0.0
var wet := 0.0
var blocked := {}
var _zone := false

static func profile(s: SpellSpec) -> Dictionary:
	if s == null or s.backfire or s.quality != RecognitionResult.Quality.CLEAN or s.payload.is_empty():
		return {}
	return (Tuning.value("combo.duel_profiles") as Dictionary).get(s.subject + "+" + s.payload, {})


func begin(ev: CastEvent, row: Dictionary) -> void:
	spec = ev.spec
	start = ev.tip
	aim = ev.aim_dir.normalized()
	source = ev.caster.f if ev.caster != null else null
	cfg = Tuning.value("combo.duel")
	rule = row
	key = spec.subject + "+" + spec.payload
	name = "Mix_" + String(row.id)
	kind = row.id
	shape = row.shape
	share = Tuning.f("combo.payload_share")
	var extra := Grammar.extras(spec)
	power = float(extra.get("momentum", 0.0))
	var a: Dictionary = extra.get("body", {})
	var b: Dictionary = extra.get("contact", {})
	var same := spec.subject == spec.payload
	var k := 0.0 if same else share
	var flip_a := spec.polarity != RecognitionResult.Polarity.NORMAL
	var flip_b := float(b.get("push", 0)) < 0.0 or float(b.get("heat", 0)) * float(Grammar.element(spec.payload).get("heat", 0.0)) < 0.0
	inverse = flip_a or flip_b
	heat = clampf(float(a.get("heat", 0)) + k * float(b.get("heat", 0)), -1.0, 1.0)
	wet = clampf(float(a.get("wet", 0)) + k * float(b.get("wet", 0)), 0.0, 1.0)
	if inverse:
		# Inverted gestures keep signed material values, not the normal reaction.
		kind = "inverse"
		shape = "line"
	elif kind in ["steam_cloud", "steam_lane", "thaw_splash", "thaw_runoff"]:
		heat = 0.0
		wet = 0.0 if kind == "steam_lane" else share
	radius = float(row.radius)
	deadline = spec.duration_s + float(cfg.cast_grace_s) + float(row.life_s)


func bind_piece(p: Variant) -> void:
	p.set_meta("mix", self)
	cast_id = p.cast
	flights.append({"p": p, "last": p.pos, "from": p.pos, "done": false})


func _living(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and f.is_inside_tree()


func _visible(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 0.00001:
		return true
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK)).is_empty()


func _ground(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + UP * float(cfg.collider_bias_m), at - UP * float(cfg.ground_reach_m), MASK)
	var q := get_world_3d().direct_space_state.intersect_ray(ray)
	return q.position if not q.is_empty() else Vector3.INF


## SpellHits applies a whole-body slow for every negative-heat hit. These
## reactions manage their own frost/slow through the shared control immunity.
func _hit_heat() -> float:
	if kind in ["ice_star","freeze_lane","glacier","arm_lock","frostbite","permafrost","rivet","hailstone","snow_gust","blizzard"]:
		return 0.0
	return heat


## Called before the original blow enters the queue. No synthetic second hit.
func prepare(h: HitEvent, f: Fighter, part: VoxelPart, at: Vector3, direction: Vector3, J: float) -> Vector3:
	h.heat = _hit_heat()
	h.wet = wet
	h.set_meta("mix", kind)
	h.set_meta("no_auto_ignite", true)
	if spec.payload == "blades" and spec.subject != "blades":
		h.kind = "cut"
		h.can_sever = not inverse and kind == "glass_cut" and spec.size_class == 2 and part.frozen_until > VoxelPart.clock()
	if kind == "thresher":
		h.can_sever = false
	if kind in ["steam_lane", "steam_cloud", "thaw_splash"] and h.kind == "burn":
		h.kind = "blunt"
	if is_instance_valid(source) and f != source and (source.team == f.team or SpellHits.teammate(source.slot, f)):
		h.can_sever = false
	if h.spell_name != "rune":
		KnockbackModel.set_push(h, KnockbackModel.school_k(spec.subject) * float(rule.push_k))
		note(f, part, at, direction, J)
	if inverse:
		return -direction if spec.push < 0.0 else direction
	match kind:
		"cyclone":
			return (UP + direction.cross(UP)).normalized()
		"torrent", "landslide":
			return (direction - UP * share).normalized()
		"blastfire", "spindrift_ring":
			var away := f.torso.global_position - at
			if kind == "spindrift_ring":
				away.y = 0.0
			return away.normalized() if away.length_squared() > 0.0001 else direction
		"hook", "undertow", "burning_hem":
			if controlled.has(f.get_instance_id()):
				return (start - at).normalized()
		"blizzard", "whiplash":
			return (direction.cross(UP) + direction * share).normalized()
	return direction


## Solid bursts queue a separate hit per fragment. Defer a missed cone to
## the first real surface so a body hit in this physics step can take priority.
func burst_contact(p: Variant, info: Dictionary) -> void:
	if bool(info.get("ward", false)):
		impact(p, info)
	elif not spent and not bool(info.get("body", false)):
		call_deferred("_burst_surface", info)


func _burst_surface(info: Dictionary) -> void:
	if not spent and is_inside_tree():
		surface(info.at, info.get("normal", -aim), info.get("collider"), float(info.get("J", power)))


func impact(p: Variant, info: Dictionary) -> void:
	for v in flights:
		if v.p == p:
			v.done = true
			if not bool(info.get("ward", false)):
				_path(v, info.at)
			break
	if bool(info.get("ward", false)) and is_instance_valid(info.get("fighter")):
		blocked[info.fighter.get_instance_id()] = true
	if bool(info.get("ward", false)) or bool(info.get("body", false)):
		return
	surface(info.at, info.get("normal", -aim), info.get("collider"), float(info.get("J", power)))


func surface(at: Vector3, n: Vector3, col: Object, J: float) -> void:
	var id := col.get_instance_id() if is_instance_valid(col) else -1
	if surfaces.has(id):
		return
	surfaces[id] = true
	_contact(null, null, at + n * float(cfg.collider_bias_m), aim, J)


func note(f: Fighter, part: VoxelPart, at: Vector3, direction: Vector3, J: float, control_ok := true) -> void:
	if not _living(f) or touched.has(f.get_instance_id()):
		return
	touched[f.get_instance_id()] = true
	if control_ok:
		_control(f, part, at, direction)
	_material(f, part, at)
	_contact(f, part, at, direction, J)


func _contact(f: Fighter, part: VoxelPart, at: Vector3, direction: Vector3, J: float) -> void:
	if J <= 0.0:
		J = power
	record.append({"kind": kind, "at": at, "body": f != null, "dir": direction, "momentum": J})
	if spent:
		return
	spent = true
	# Radius is an angle coefficient for a cone, not a circle around its point.
	var axis := aim if aim.length() > 0.0 else direction
	var point := at
	if shape in ["pool","wave","roll"] or kind == "flint":
		var foot := _ground(at)
		if foot.is_finite():
			point = foot + UP * float(cfg.collider_bias_m)
		elif shape in ["pool","roll"]:
			return
	var r := radius
	if kind == "move_pool":
		if _relocate(point):
			return
		# A handful of water if no intact surface was within grasp.
		r *= share
	var how := shape
	if how == "cone":
		r = radius * maxf(at.distance_to(start), 1.0)
	if how == "corridor" and spec.form != "bolt":
		_add(start, point, "corridor", r, float(rule.life_s), J, f)
		return
	if how == "corridor":
		how = "star"
	var made := _add(point, point + axis, how, r, float(rule.life_s), J, f)
	if how == "grip" and is_instance_valid(part):
		made.anchor = part
	if how in ["burst", "ring", "fan", "wave", "plane"]:
		_splash(point, axis, r, J, f)
	if kind == "thaw_splash":
		_thaw(point, r)
	if kind in ["rain_fan", "spindrift_ring", "blastfire", "firestorm", "snow_gust"]:
		_disperse(point, r)
	if kind in ["shrapnel","ricochet","cinder","flint","cleaver","hailstone"]:
		_fragments(at, direction, J, f, part)


## Relocation preserves the first owner's cast, remaining life, immunity and area limit.
func _relocate(dest: Vector3) -> bool:
	var best := float(cfg.grip_max_m)
	var patch := {}
	for peer in get_parent().get_children():
		if peer == self or peer.get_script() != get_script() or peer.kind not in ["torrent", "mud_pool", "move_pool"]:
			continue
		for v in peer.active:
			if v.shape != "pool" or float(v["until"]) <= peer.age:
				continue
			var delta: Vector3 = v.at - start
			var d := Vector2(delta.x, delta.z).length()
			if d <= best and _visible(start, v.at):
				best = d
				patch = v
	if patch.is_empty():
		return false
	patch.to = dest + (patch.to - patch.at)
	patch.at = dest
	return true


func _wet_floor(pos: Vector3) -> bool:
	if preload("res://scripts/duel/pairs/salt_ground.gd").here(self, pos):
		return false
	for peer in get_parent().get_children():
		if peer.get_script() != get_script() or peer.kind not in ["torrent", "move_pool", "mud_pool", "wet_line", "freeze_lane"]:
			continue
		for v in peer.active:
			if float(v["until"]) <= peer.age or v.shape not in ["pool", "corridor"]:
				continue
			var near: Vector3 = v.at
			if v.shape == "corridor":
				near = Geometry3D.get_closest_point_to_segment(pos, v.at, v.to)
			var d := near - pos
			if Vector2(d.x, d.z).length() <= float(v.radius) and _visible(near, pos):
				return true
	return false


func _control(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> void:
	var id := f.get_instance_id()
	var secs := float(rule.control_s)
	if inverse or secs <= 0.0 or controlled.has(id) or Knockback.guarded(f):
		return
	if kind == "permafrost" and f.in_air():
		return
	if kind == "undertow" and (f.in_air() or not _wet_floor(f.torso.global_position)):
		return
	if not RuneTrap.claim_control(f, secs):
		return
	controlled[id] = kind
	var lock_part := part
	if kind in ["undertow", "permafrost","mud_pool","landslide"]:
		var legs := RuneTrap.shins_of(f)
		if not legs.is_empty():
			lock_part = legs[0]
	if kind in ["glacier","freeze_lane","ice_star","frostbite","arm_lock","permafrost"]:
		_frost(f, lock_part, secs)
		if kind in ["ice_star","glacier"]:
			var other: VoxelPart = null
			var dist := INF
			for q: VoxelPart in f.parts:
				if not is_instance_valid(q) or q == lock_part or q.severed or q == f.head or q.missing:
					continue
				var d := q.global_position.distance_to(lock_part.global_position)
				if d < dist:
					dist = d
					other = q
			if other != null:
				_frost(f, other, secs)
	match kind:
		"permafrost", "mud_pool", "talons", "vise":
			f.slow(secs, 0.0)
		"mud_cast", "move_pool":
			f.slow(secs, float(cfg.zone_friction_k))
		"snow_gust", "blizzard", "freeze_lane", "ice_star", "glacier", "frostbite":
			f.slow(secs, Tuning.f("matter.chill_slow"))
	if kind in ["whiplash","hook","arm_lock","burning_hem","undertow","vise","cyclone","talons"]:
		grips.append({"f": f, "part": lock_part, "origin": at, "dir": dir, "duration": secs, "end": age + secs})


func _frost(f: Fighter, part: VoxelPart, seconds: float) -> void:
	part.frozen_until = maxf(part.frozen_until, VoxelPart.clock() + seconds)
	ClothLayer.frost(f, part, part.global_position, share)
	Fire.add_spot(part, "frost", seconds, part.global_position)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(part, "cold", share)


func _melt(f: Fighter, q: VoxelPart) -> void:
	q.frozen_until = 0
	q.spots = q.spots.filter(func(s): return s.kind != "frost")
	if is_instance_valid(Matter.current):
		Matter.current.add_part(q, "cold", -1.5)
		Matter.current.wet_part(q, share)
	ClothLayer.soak(f, q, q.global_position, share)


func _thaw(at: Vector3, r: float) -> void:
	for f: Fighter in SolidPieces.fighters():
		if not _living(f):
			continue
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed and q.frozen_until > VoxelPart.clock() and q.global_position.distance_to(at) <= r and _visible(at, q.global_position):
				_melt(f, q)


func _material(f: Fighter, part: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(part) or part.severed:
		return
	var matter := Matter.current
	match kind:
		"inferno":
			if is_instance_valid(matter):
				matter.add_part(part, "wet", -1.0)
			ClothLayer.soak(f, part, at, -1.0)
		"grit":
			_melt(f, part)
			if is_instance_valid(matter):
				matter.add_part(part, "wet", -1.0)
			ClothLayer.soak(f, part, at, -1.0)
		"thaw_runoff":
			for q: VoxelPart in f.parts:
				if is_instance_valid(q) and not q.severed and q.global_position.y <= at.y:
					_melt(f, q)
		"sear","rivet","frostbite":
			call_deferred("_seal", part)
		"hailstone":
			ClothLayer.frost(f, part, at, share)
		"jetcut","wet_line":
			if is_instance_valid(matter):
				matter.wet_part(part, share)


func _seal(part: VoxelPart) -> void:
	if is_instance_valid(part) and not part.severed:
		part.bleed = 0.0


func _tug(dt: float) -> void:
	for g in grips:
		if float(g.end) < age or not _living(g.f) or not is_instance_valid(g.part) or g.part.severed:
			continue
		var p: VoxelPart = g.part
		var f: Fighter = g.f
		var v := (start - p.global_position).normalized()
		match kind:
			"whiplash", "vise", "talons":
				v = -p.linear_velocity.normalized()
			"arm_lock":
				v = (aim - UP * share).normalized()
			"undertow":
				v.y = 0.0
				if p.global_position.distance_to(g.origin) > float(cfg.grip_max_m) or f.in_air() or not _wet_floor(p.global_position):
					g.end = age
					continue
			"cyclone":
				v = (UP + aim.cross(UP).rotated(UP, TAU * (float(g.end) - age) / float(g.duration))).normalized()
		p.apply_central_impulse(v * p.mass * float(cfg.grip_dv_mps) * dt / float(g.duration))


func _eligible(f: Fighter, origin: Vector3, _dir: Vector3) -> bool:
	if not _living(f) or touched.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return false
	if spec.form == "bolt" and Knockback.dodge_check.is_valid() and bool(Knockback.dodge_check.call(f)):
		return false
	if not _visible(origin, f.torso.global_position):
		return false
	return true


func _secondary(f: Fighter, at: Vector3, way: Vector3, J: float, ward_origin := Vector3.INF, contact: Dictionary = {}) -> void:
	if J <= 0.0 or not _eligible(f, at, way):
		return
	var id := f.get_instance_id()
	# For a moving front, face the actual emitter. Its last physics sample can
	# be almost beside the defender, even for a cone cast directly ahead.
	if DuelWard.area_take(f, ward_origin if ward_origin.is_finite() else at, share, spec.charge, spec.subject):
		touched[id] = true
		blocked[id] = true
		Knockback.push_only(f, J * Tuning.f("defense.ward_push"), way, at, spec.subject, true)
		return
	var p: VoxelPart = contact.get("part", f.torso)
	if contact.is_empty() and kind in ["flint","landslide","grit","freeze_lane"]:
		var sh := RuneTrap.shins_of(f)
		if not sh.is_empty():
			p = sh[0]
	var h := HitEvent.new()
	h.school = spec.subject
	h.spell_name = spec.name
	h.caster_id = source.slot if is_instance_valid(source) else -1
	h.kind = "cut" if spec.payload == "blades" or spec.subject == "blades" else "blunt"
	h.heat = _hit_heat()
	h.wet = wet
	h.can_sever = false
	h.set_meta("no_auto_ignite", true)
	h.point = contact.get("at", p.global_position)
	h.part = String(p.part_name)
	h.normal = -way
	h.velocity = way.normalized() * float(cfg.shard_speed_mps)
	h.mass_kg = J / float(cfg.shard_speed_mps)
	if not f.has_meta(&"duel_side") and is_instance_valid(source) and source.team == f.team and f != source:
		J *= float(cfg.ally_k)
	touched[id] = true
	_control(f, p, h.point, way)
	_material(f, p, h.point)
	if is_instance_valid(HitQueue.current):
		HitQueue.current.push(h, f, p, J, h.point, cast_id, way)


func _splash(at: Vector3, dir: Vector3, r: float, J: float, primary: Fighter) -> void:
	for f: Fighter in SolidPieces.fighters():
		if not _living(f) or f == primary or touched.has(f.get_instance_id()):
			continue
		var offset := f.torso.global_position - at
		if shape == "ring" and kind != "flint" and absf(offset.y) > float(cfg.splash_height_m):
			continue
		if shape in ["wave","ring"]:
			offset.y = 0.0
		var d := offset.length()
		if d > r or d < 0.001:
			continue
		var way := offset.normalized()
		if shape in ["fan","wave"] and way.dot(dir) < share:
			continue
		if shape == "plane" and absf(offset.y) > float(cfg.plate_height_m):
			continue
		if kind == "blastfire" and f.state == "down":
			continue
		_secondary(f, at, way, J * share * (1.0 - d / r))


func _path(v: Dictionary, to: Vector3) -> void:
	var a: Vector3 = v.last
	var from: Vector3 = v.from
	var axis := to - a
	if axis.length_squared() < 0.000001:
		return
	v.last = to
	var len_m := axis.length()
	var ray := axis / len_m
	var reach := from.distance_to(to)
	var r := radius * reach if shape == "cone" else radius
	if shape == "corridor":
		if kind in ["wet_line", "freeze_lane"]:
			var floor_from := _ground(from)
			var floor_to := _ground(to)
			if not floor_from.is_finite() or not floor_to.is_finite():
				return
			from = floor_from + UP * float(cfg.collider_bias_m)
			to = floor_to + UP * float(cfg.collider_bias_m)
			if not _visible(from, to):
				return
		var line: Dictionary = v.get("line", {})
		if line.is_empty():
			line = _add(from, to, shape, r, float(rule.life_s), power, null)
			v.line = line
		line.to = to
		line["until"] = age + float(rule.life_s)
	elif shape == "cone" or shape == "plane":
		if not v.has("front"):
			v.front = _add(from, to, "front", r, float(rule.life_s), power, null)
		v.front.at = to
		v.front.to = to + ray
		v.front.radius = r
		v.front["until"] = age + float(rule.life_s)
		for f: Fighter in SolidPieces.fighters():
			if not _living(f) or f == source or touched.has(f.get_instance_id()):
				continue
			var delta := f.torso.global_position - a
			var u := delta.dot(ray)
			if u < 0.0 or u > len_m:
				continue
			var side := delta - ray * u
			if side.length() > r or side.length() <= float(cfg.body_width_m):
				continue
			if shape == "plane" and absf(side.y) > float(cfg.plate_height_m):
				continue
			if _visible(from, f.torso.global_position):
				_secondary(f, a, ray, power * share * (1.0 - side.length() / r), from)


func _add(at: Vector3, to: Vector3, form: String, radius_m: float, secs: float, J: float, victim: Fighter) -> Dictionary:
	var persistent := form in ["cloud","pool","roll","vortex","corridor"]
	if persistent and not _zone:
		_zone = true
		var fields := []
		for peer in get_parent().get_children():
			if peer != self and peer.get_script() == get_script() and peer.source == source and peer._zone and not peer.is_queued_for_deletion():
				fields.append(peer)
		if fields.size() >= Tuning.i("combo.max_zones_per_player"):
			fields.front().retire()
	var v := {"at": at, "to": to, "shape": form, "radius": radius_m, "born": age, "until": age + secs, "life": secs, "next": age, "J": J, "victim": victim, "field": persistent}
	if DisplayServer.get_name() != "headless":
		var node := VoxelShape.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		v["look"] = node
		node.global_position = at
	if kind in ["torrent", "move_pool"] and form == "pool":
		preload("res://scripts/duel/pairs/salt_ground.gd").fresh(self, at, radius_m)
	active.append(v)
	deadline = maxf(deadline, age + secs)
	return v


func retire() -> void:
	_zone = false
	for field in active:
		if field.field:
			field["until"] = age


func _disperse(at: Vector3, r: float) -> void:
	for peer in get_parent().get_children():
		if peer != self and peer.get_script() == get_script():
			peer.disperse_cloud(at, r)


func disperse_cloud(at: Vector3, r: float) -> void:
	if kind not in ["steam_cloud","steam_lane","blizzard","grit"]:
		return
	for v in active:
		if Geometry3D.get_closest_point_to_segment(at, v.at, v.to).distance_to(at) <= r + float(v.radius):
			v["until"] = age


func _field(v: Dictionary) -> void:
	var form: String = v.shape
	var at: Vector3 = v.at
	var width := float(v.radius)
	var floor_only := form in ["pool","roll"] or kind in ["wet_line","freeze_lane"]
	if form == "roll":
		var next := at + (aim * Vector3(1,0,1)).normalized() * float(cfg.roll_mps) * float(cfg.zone_period_s)
		var ground := _ground(next)
		if ground.is_finite() and _visible(at, next) and age - float(v.born) < float(v.life) * share:
			v.at = ground + UP * float(cfg.collider_bias_m)
			return
		v.shape = "pool"
	for f: Fighter in SolidPieces.fighters():
		if not _living(f) or (f == source and form == "corridor"):
			continue
		var pos := f.torso.global_position
		var near := Geometry3D.get_closest_point_to_segment(pos, at, v.to) if form == "corridor" else at
		var d := pos - near
		if floor_only:
			if kind in ["wet_line", "freeze_lane", "torrent", "move_pool"] and preload("res://scripts/duel/pairs/salt_ground.gd").boots(self, f):
				continue
			if f.in_air() or absf(d.y) > f.torso_y * f.S + float(cfg.splash_height_m):
				continue
			d.y = 0
		if d.length() > width + float(cfg.body_width_m) or not _visible(near, pos):
			continue
		# Keep the near end of a growing lane from striking the direct target ahead of the carrier.
		if form == "corridor" and (v.to as Vector3).distance_to(pos) < width + float(cfg.body_width_m) and not spent:
			continue
		if not touched.has(f.get_instance_id()):
			if f == source and (form == "corridor" or age < float(cfg.contact_grace_s)):
				continue
			var way := d.normalized() if d.length_squared() > 0.0001 else UP
			_secondary(f, near, way, float(v.J) * float(cfg.zone_hit_share))
		if blocked.has(f.get_instance_id()) or not touched.has(f.get_instance_id()):
			continue
		if kind in ["magma_pool","magma_roll","inferno"]:
			var heat_k := SpellHits.damage_scale(source.slot, f) if is_instance_valid(source) else 1.0
			for sh: VoxelPart in RuneTrap.shins_of(f):
				ClothLayer.ignite(f, sh, sh.global_position, share * heat_k)
		elif kind in ["torrent","move_pool","wet_line","mud_pool"]:
			if is_instance_valid(Matter.current):
				for sh: VoxelPart in RuneTrap.shins_of(f):
					Matter.current.wet_part(sh, share)
			if kind == "mud_pool":
				f.slow(float(cfg.zone_period_s), float(cfg.zone_friction_k))


## Only a real, expanded cloud hides a sight line. The floor clears first.
func obscures(a: Vector3, b: Vector3) -> bool:
	for v in active:
		if float(v["until"]) > age and field_obscures(kind, v, age - float(v.born), cfg, a, b):
			return true
	return false


## Visible fields on a guest use the same rising volume as the host's reaction.
static func field_obscures(effect: String, v: Dictionary, elapsed: float, rules: Dictionary, a: Vector3, b: Vector3) -> bool:
	if v.shape not in ["cloud","corridor","vortex"] or effect not in ["steam_cloud","steam_lane","blizzard"]:
		return false
	var h := Look.steam_lift(elapsed, rules) if effect != "blizzard" else 0.0
	var centre: Vector3 = v.at + UP * h
	var pt := Geometry3D.get_closest_point_to_segment(centre, a, b)
	if v.shape == "corridor" and (v.at as Vector3).distance_squared_to(v.to) > 0.00001:
		var pair := Geometry3D.get_closest_points_between_segments(a, b, centre, (v.to as Vector3) + UP * h)
		pt = pair[0]
		centre = pair[1]
	return pt.distance_to(centre) < float(v.radius) and pt.y + float(rules.splash_height_m) >= centre.y


func _fragments(at: Vector3, dir: Vector3, J: float, _f: Fighter, _part: VoxelPart) -> void:
	if not is_instance_valid(SolidPieces.current) or kind == "ricochet":
		return
	var n := 1 if kind in ["cleaver","hailstone"] else int(cfg.max_fragments)
	var sp := SolidPieces.current
	var v := float(cfg.shard_speed_mps)
	var edge := kind in ["cinder","flint"]
	var side := dir.cross(UP).normalized()
	var forward := dir.normalized()
	var gap := float(cfg.collider_bias_m)
	var sz := float(cfg.shard_size_m)
	var rng := VfxSeed.rng(cast_id,"mixed_shards",0)
	for i in n:
		var ang := TAU * float(i) / float(n)
		var axis := (forward + side * cos(ang) * share + UP * sin(ang) * share).normalized()
		if kind == "flint":
			axis = Vector3(sin(ang), 0, cos(ang))
		elif kind == "shrapnel":
			axis = Vector3(sin(ang), rng.randf_range(-share, share), cos(ang)).normalized()
		elif n == 1:
			axis = -UP
		SpellPhysics.cap_bodies(sp)
		sp.spawn({"school": "blades" if edge else "earth", "form": "burst", "mat": "blade" if edge else "stone_pebble",
			"cast": cast_id, "pos": at - forward * gap, "vel": axis * v, "caster": source, "can_sever": false,
			"mass_kg": J * float(cfg.aftershock_k) / (v * n), "size_m": sz, "thick_m": sz, "basis": SolidPieces.basis_fwd(axis),
			"heat": share if kind == "cinder" else 0.0, "cubes": BurstFx.grit_cubes(sz, true, rng.randi(), VfxPalette.get_default())})


func _wall() -> void:
	if not is_instance_valid(wall_ref) or wall_ref.done or wall_ref.wall == null:
		return
	var w := wall_ref.wall
	if w.break_f >= 0 or w.rows <= 0 or wall_ref.f < w.rise0:
		return
	if spec.subject in ["earth", "ice"]:
		if _solid_face == null:
			_solid_face = BoxShape3D.new()
		var contacts := Surface.wall(get_world_3d().direct_space_state, w, _solid_face)
		for hit: Dictionary in contacts.values():
			var body: Fighter = hit.f
			var id := body.get_instance_id()
			if not _living(body) or touched.has(id):
				continue
			var face := w.fwd if (body.torso.global_position - w.origin).dot(w.fwd) >= 0.0 else -w.fwd
			var origin: Vector3 = hit.at - face * float(cfg.collider_bias_m)
			_secondary(body, hit.at, face, power * share, origin, hit)
			if not spent and touched.has(id) and not blocked.has(id):
				_contact(body, hit.part, hit.at, face, power)
		return
	# Non-solid wall effects keep their area, including the splash margin.
	var sz := VfxData.arr("vfx.form.wall.size_m")
	var half := float(sz[0]) * 0.5 * float(Tuning.arr("spell.size_radius")[spec.size_class]) / float(Tuning.arr("spell.size_radius")[1])
	for f: Fighter in SolidPieces.fighters():
		if not _living(f) or touched.has(f.get_instance_id()):
			continue
		var pos := f.torso.global_position - wall_ref.to
		var along := pos.dot(w.fwd)
		if absf(along) > float(sz[2]) * 0.5 + float(cfg.body_width_m) or absf(pos.dot(w.fwd.cross(UP))) > half or pos.y > float(w.rows) * float(w.P.v) or pos.y < 0:
			continue
		var way := w.fwd if along >= 0 else -w.fwd
		_secondary(f, f.torso.global_position - way * float(cfg.collider_bias_m), way, power * share)
		if not spent and touched.has(f.get_instance_id()) and not blocked.has(f.get_instance_id()):
			_contact(f, f.torso, f.torso.global_position, way, power)


## The three rotating arcs remain in the field's world frame. A rival
## can leave them or stand in a gap. Never cut the first part in a list.
func _orbit_hit(v: Dictionary, f: Fighter) -> Dictionary:
	var r := maxf(0.08, float(v.radius))
	var width := clampf(r * 0.067, 0.032, 0.11)
	var cells := []
	Look.orbit_cells(cells, r, age - float(v.born), width, Color.WHITE)
	var orient := Look.field_basis(v.at, v.to)
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * width
	var id := f.get_instance_id()
	for cell: Array in cells:
		var center: Vector3 = v.at + orient * (cell[0] as Vector3)
		var hits := Surface.overlaps(space, box, Transform3D(orient, center))
		if hits.has(id) and _visible(v.at, hits[id].at):
			return hits[id]
	return {}


func _physics_process(dt: float) -> void:
	age += dt
	for v in flights:
		if not v.done and v.p.in_flight():
			_path(v, v.p.pos)
	if spec.form == "wall" and spec.subject != "blades":
		_wall()
	_tug(dt)
	for i in range(active.size()-1, -1, -1):
		var v := active[i]
		if age > float(v["until"]):
			if is_instance_valid(v.get("look")):
				v.look.queue_free()
			active.remove_at(i)
			continue
		if bool(v.field) and age >= float(v.next):
			v.next = age + float(cfg.zone_period_s)
			_field(v)
		if v.shape == "grip" and is_instance_valid(v.get("anchor")):
			var p: VoxelPart = v.anchor
			v.at = p.global_position
			v.to = p.global_position + aim
		if v.shape == "orbit" and age >= float(v.next):
			v.next = age + float(rule.life_s) / float(cfg.pass_count)
			var f: Fighter = v.victim
			if _living(f) and is_instance_valid(HitQueue.current):
				var face := _orbit_hit(v, f)
				if not face.is_empty():
					var cut := HitEvent.new()
					cut.caster_id = source.slot if is_instance_valid(source) else -1
					cut.school = "blades"
					cut.kind = "cut"
					cut.point = face.at
					cut.part = String(face.part.part_name)
					cut.velocity = aim * float(cfg.shard_speed_mps)
					cut.normal = -aim
					cut.can_sever = false
					HitQueue.current.push(cut, f, face.part, float(v.J) * float(cfg.zone_hit_share), face.at, cast_id, aim)
	if _zone and active.is_empty():
		_zone = false
	if age > deadline and active.is_empty():
		queue_free()


func _process(dt: float) -> void:
	for v in active:
		if not is_instance_valid(v.get("look")):
			continue
		# Animation starts at contact, including late runes, and fades when the field actually ends.
		var local_age := age - float(v.born)
		var remain := maxf(0.0, float(v["until"]) - age)
		var elapsed := minf(local_age, maxf(0.0, float(v.life) - remain))
		if v.shape == "corridor" and kind == "steam_lane":
			# Growth extends this field's lifetime, but must never rewind the vapour.
			elapsed = local_age
		elif v.shape in ["front", "corridor"] and remain >= float(v.life) - dt:
			elapsed = minf(local_age, float(v.life) * share)
		Look.draw(v.look, v, elapsed, kind, spec.subject, spec.payload)
