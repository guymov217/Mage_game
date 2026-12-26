extends "res://scripts/duel/pairs/pair_cast.gd"
## Metal then Fire: BRAND. A slug of iron, glowing from the forge, bends its flight to the wand arm, hits blunt and STAYS.
## It hangs there with its own weight and sinks: every beat it burns a little deeper at the same spot. It does not spread
## as flame. Knock it off (any solid blow on that part, or lightning), or quench it in water: the rest of the burn is lost.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")     # (its clear_eye)
const IRON := [Color("9fb3c8"), Color("6d7f94"), Color("4b596b"), Color("c3d0dd")]
const HOT := [Color("fff0c2"), Color("ffc24a"), Color("ff7a1c"), Color("e23a12"), Color("7a1f12")]
var slugs: Array = []                # {f, part, prop, local, at, n, t, left, cold, fell, vel}
var shots: Array = []                # pieces in the air, steered
var rack: Array = []                 # {at, taken}
var buried := {}
var hornet := {}
var ferrule := 0
var puffs: Array = []                # {at, t, steam}
var drops: Array = []                # {at, vel, t}
var hold_t := -1.0
var _tick := 0.0
var vox: VoxelShape
var lamps: Array = []


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	court.hits.landed.connect(_knocked)
	super()


func release_look() -> Dictionary:
	return {"chunks": [IRON[0], IRON[1], IRON[2]], "sparks": [HOT[1], HOT[2], HOT[3]], "shape": "scale", "light": HOT[2], "n": 26}


func _sling(from: Vector3, dir: Vector3, k: float) -> void:
	var p := throw_body("metal", budget * k * float(cfg.blow_k), _lodge.bind(k), _slug_cubes, from, dir)
	if p != null:
		shots.append({"p": p, "k": k})


func bolt() -> void:
	_sling(ev.tip, ev.aim_dir, 1.0)
	cue("brand_out", ev.tip)


func burst() -> void:
	for i in 3:
		_sling(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * (i - 1)), 1.0 / 3.0)
	cue("brand_out", ev.tip)


func beam() -> void:
	hold_t = 0.0


func nova() -> void:
	var c := source.torso.global_position
	var n := int(cfg.nova_slugs)
	for i in n:
		var d := Vector3(cos(TAU * i / n), 0.04, sin(TAU * i / n))
		_sling(c + d * 0.7, d, 1.0 / 3.0)
	cue("brand_out", c)


func wall() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if not spot.is_finite():
		return
	lasting = true
	var side := flat_aim().cross(UP).normalized()
	var n := int(cfg.rack_n)
	for i in n:
		var foot := ground(spot + side * lerpf(-1.0, 1.0, float(i) / (n - 1)) * spec.radius_m * float(cfg.rack_k))
		if foot.is_finite():
			rack.append({"at": foot + UP * (0.65 + 0.55 * (i % 2)), "foot": foot, "t": -0.05 * i, "cold": false})
	cue("brand_rack", spot)


func rune() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		buried = {"at": spot, "r": spec.radius_m, "arm": age + float(cfg.arm_s)}
		cue("brand_rack", spot)


func raise() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		hornet = {"at": spot + UP * 1.8, "vel": UP * 2.0, "left": int(cfg.stings), "next": age + 0.8, "dive": false}
		cue("brand_rack", spot)


func imbue() -> void:
	# The ferrule of his wand is a forge iron. Whoever comes within its reach is branded by it.
	ferrule = int(cfg.ferrule_n)
	_tick = 0.4
	cue("brand_rack", ev.caster.tip())


# ------------------------------------------------------------------------------------------------ the slug

func _lodge(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	if p.ward_hit:
		note("ward")
		cue("brand_clang", hit.at)
		return
	p.state = SolidPieces.GONE
	cue("brand_clang", hit.at)
	if hit.body and home.can_hit(hit.fighter):
		_brand(hit.fighter, hit.part, hit.at, k)
		return
	var b: Breakable = SolidPieces.breakable_of(hit.collider)
	var n: Vector3 = hit.get("normal", UP)
	slugs.append({"f": null, "part": null, "prop": b, "local": b.to_local(hit.at) if b != null else hit.at, "at": hit.at + n * 0.04, "n": n, "t": 0.0, "next": 0.0, "k": k, "cold": 0.0, "fell": false, "vel": Vector3.ZERO, "beats": 0})
	note("stuck", hit.at)


func _brand(f: Fighter, part: VoxelPart, at: Vector3, k: float) -> void:
	var n := (at - part.global_position).normalized()
	slugs.append({"f": f, "part": part, "prop": null, "local": part.to_local(at), "at": at, "n": n, "nl": part.global_basis.inverse() * n, "t": 0.0, "next": float(cfg.beat_s), "k": k, "cold": 0.0, "fell": false, "vel": Vector3.ZERO, "beats": 0})
	note("lodged", String(part.part_name))
	pay_off(f, (f.torso.global_position - source.torso.global_position).slide(UP).normalized() + UP * 0.12, float(cfg.recoil_mps) * sqrt(clampf(k * 1.5, 0.25, 1.0)), {"kind": "smoulder", "linger_s": float(cfg.lodge_s) + 3.0}, "metal")
	# One control: the dead weight on that limb. He walks, but he drags it.
	if RuneTrap.claim_control(f, float(cfg.lodge_s)):
		f.slow(float(cfg.lodge_s), float(cfg.drag_k))


## Every beat it eats a little further in, at the same spot.
func _burn(s: Dictionary) -> void:
	s.beats = int(s.beats) + 1
	var J := budget * float(s.k) * (1.0 - float(cfg.blow_k)) / float(cfg.beats)
	if s.f != null:
		var part: VoxelPart = s.part
		var inward: Vector3 = -(part.global_basis * s.nl as Vector3).normalized()
		strike(s.f, part, s.at, inward, J, "fire", "burn", float(cfg.heat))
		s.local = part.to_local(s.at + inward * float(cfg.sink_m))
	elif is_instance_valid(s.prop) and not s.prop.broken:
		var b: Breakable = s.prop
		b.struck(s.at, J * float(cfg.prop_k), -(s.n as Vector3))
		if is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, s.at, "fire", null, float(cfg.prop_heat))
		s.local = b.to_local(s.at - (s.n as Vector3) * float(cfg.sink_m))
	puffs.append({"at": s.at, "t": 0.0, "steam": false})
	note("seared", s.beats)
	home.play("brand_sizzle", s.at, cast_id + int(s.beats))


func _drop(s: Dictionary, why: String) -> void:
	if s.fell:
		return
	s.fell = true
	var foot := ground(s.at, 2.5)
	if foot.is_finite() and float(s.cold) <= 0.0:
		home.scar.mark(foot, 0.3, "char")
		home.scar.smoke(foot, 0.14, 2.2)
	s.t = 0.0
	s.vel = (s.n as Vector3) * 1.6 + UP * 1.4
	note(why, s.at)
	if s.f != null and is_instance_valid(s.f):
		s.f.slow_timer = minf(s.f.slow_timer, 0.05)


## A solid blow on the branded part shakes it loose, whoever strikes. His own ally can do it for him.
func _knocked(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if h.caster_id == source.slot and (h.spell_name == spec.name or h.school in ["metal", "fire"]):
		return     # (his own slugs and their burning)
	for s: Dictionary in slugs:
		if s.f == f and s.part == part and not s.fell and (h.school == "lightning" or h.mass_kg * h.velocity.length() >= float(cfg.knock_J)):
			_drop(s, "knocked")


func step(dt: float) -> void:
	for x: Dictionary in shots:
		_steer(x.p, dt)
	shots = shots.filter(func(x): return x.p.in_flight())
	for s: Dictionary in slugs:
		_age_slug(s, dt)
	slugs = slugs.filter(func(s): return float(s.t) < (float(cfg.lie_s) if s.fell else 60.0))
	for q in puffs:
		q.t = float(q.t) + dt
	puffs = puffs.filter(func(q): return float(q.t) < 1.1)
	for q in drops:
		q.t = float(q.t) + dt
		q.vel += Vector3.DOWN * 9.8 * dt
		q.at += (q.vel as Vector3) * dt
	drops = drops.filter(func(q): return float(q.t) < 0.7)
	if hold_t >= 0.0:
		_stream(dt)
	if age > spec.duration_s or retired or not source.alive:
		rack.clear()
		buried = {}
		hornet = {}
		ferrule = 0
	for r: Dictionary in rack:
		r.t = float(r.t) + dt
	if not rack.is_empty() or not buried.is_empty():
		_wait()
	if not hornet.is_empty():
		_fly(dt)
	if ferrule > 0:
		_reach(dt)


## A seated slug is real iron. Losing the slug breaks a weld made to it.
func iron_sites(list: Array, ignore: Fighter) -> void:
	for s: Dictionary in slugs:
		if not s.fell and (ignore == null or s.f != ignore):
			list.append({"at": s.at, "slug": s, "host": self})


## It bends toward his wand arm, never faster than turn_deg_s, so a man who runs across it still escapes.
func _steer(p: SolidPieces.Piece, dt: float) -> void:
	if not p.in_flight():
		return
	var f := foe()
	if f == null:
		return
	var arm: VoxelPart = f.torso
	for name_: String in ["handR", "forearmR"]:
		var a: VoxelPart = f.by_name.get(name_)
		if is_instance_valid(a) and not a.severed and not a.missing:
			arm = a
	var to := arm.global_position + arm.linear_velocity * minf(0.25, p.pos.distance_to(arm.global_position) / maxf(1.0, p.vel.length())) - p.pos
	if to.length() > float(cfg.home_m) or to.normalized().dot(p.vel.normalized()) < 0.55:
		return
	var turn := minf(p.vel.angle_to(to), deg_to_rad(lerpf(float(cfg.turn_near_deg_s), float(cfg.turn_deg_s), clampf(to.length() / float(cfg.near_m), 0.0, 1.0))) * dt)
	var axis := p.vel.cross(to)
	if axis.length() > 0.0001:
		p.vel = p.vel.rotated(axis.normalized(), turn)


func _age_slug(s: Dictionary, dt: float) -> void:
	s.t = float(s.t) + dt
	if float(s.cold) > 0.0:
		s.cold = minf(1.0, float(s.cold) + dt * 3.0)
	if s.fell:
		s.vel += Vector3.DOWN * 9.8 * dt
		var next: Vector3 = s.at + s.vel * dt
		var foot := ground(s.at, 0.45)
		if foot.is_finite() and next.y < foot.y + 0.07 and s.vel.y < 0.0:
			next.y = foot.y + 0.07
			s.vel = Vector3(s.vel.x * 0.5, -s.vel.y * 0.25 if s.vel.y < -0.8 else 0.0, s.vel.z * 0.5)
		s.at = next
		return
	if s.f != null:
		if not is_instance_valid(s.part) or s.part.severed or s.part.missing:
			_drop(s, "shed")
			return
		s.at = s.part.to_global(s.local)
		if not s.part.freeze:
			s.part.apply_central_force(Vector3.DOWN * 9.8 * float(cfg.lodge_kg))
		if home.soaked(s.at):
			water(s.at, 0.1)
			return
	elif s.prop != null:
		if not is_instance_valid(s.prop) or s.prop.broken:
			_drop(s, "shed")
			return
		s.at = s.prop.to_global(s.local)
	s.next = float(s.next) - dt
	if fposmod(float(s.t) * 9.0, 1.0) < dt * 9.0 and drops.size() < 24:
		drops.append({"at": s.at, "vel": (s.n as Vector3) * 0.7 + Vector3(sin(s.t * 31.0), 0.3, cos(s.t * 47.0)) * 0.5, "t": 0.0})
	if float(s.next) <= 0.0:
		if int(s.beats) >= int(cfg.beats):
			_drop(s, "cooled")
			return
		s.next = float(cfg.beat_s)
		_burn(s)


## Held: a stream of small slugs down one line, all at one spot.
func _stream(dt: float) -> void:
	hold_t += dt
	if hold_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		hold_t = -1.0
		return
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = float(cfg.stream_s)
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	_sling(hand, aim, _tick / spec.duration_s)
	home.play("brand_out", hand, cast_id + int(hold_t * 20.0))


func _wait() -> void:
	for f: Fighter in others():
		var body := f.torso.global_position
		for r: Dictionary in rack.duplicate():
			if float(r.t) < 0.3 or (brushes(f, r.at, float(cfg.rack_near_m)) == null if f is Creature \
					else (r.at as Vector3).distance_to(body) > float(cfg.rack_near_m) + f.torso.half_ext.x):
				continue
			rack.erase(r)
			var way := (body - (r.at as Vector3)).slide(UP).normalized()
			if warded(f, way, r.at, "metal"):
				continue
			_strike_and_brand(f, _nearest(f, r.at), way, 1.0 / 3.0)
		if not buried.is_empty() and age >= float(buried.arm) and not f.in_air() and flat_gap(f, buried.at) <= float(buried.r):
			buried = {}
			var limb: VoxelPart = Growth.lowest(f)
			note("sprung", f)
			if Knockback.rune_ward_k(f) >= 1.0:
				_strike_and_brand(f, limb, UP, 1.0)


func _nearest(f: Fighter, at: Vector3) -> VoxelPart:
	var best: VoxelPart = f.torso
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and p.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = p
	return best


func _strike_and_brand(f: Fighter, part: VoxelPart, way: Vector3, k: float) -> void:
	var at := part.global_position - way * part.half_ext.length() * 0.5
	strike(f, part, at, way, budget * k * float(cfg.blow_k), "metal", "blunt")
	cue("brand_clang", at)
	_brand(f, part, at, k)


## The iron hornet: it hangs, turns its nose, dives, stings and climbs away again.
func _fly(dt: float) -> void:
	var f := foe()
	var goal: Vector3 = hornet.at
	if f != null:
		var body := f.torso.global_position
		if not hornet.dive and age >= float(hornet.next) and sees(hornet.at, body):
			hornet.dive = true
			cue("brand_out", hornet.at)
		goal = body if hornet.dive else body + Vector3(cos(age * 1.7) * 2.2, 1.5, sin(age * 1.7) * 2.2)
		if hornet.dive and (hornet.at as Vector3).distance_to(body) < 0.55 + f.torso.half_ext.x:
			var way := (hornet.vel as Vector3).normalized()
			hornet.dive = false
			hornet.left = int(hornet.left) - 1
			hornet.next = age + float(cfg.sting_every_s)
			hornet.vel = -way * 3.0 + UP * 5.0
			if not warded(f, way, hornet.at, "metal"):
				_strike_and_brand(f, _nearest(f, hornet.at), way, 1.0 / float(cfg.stings))
			if int(hornet.left) <= 0:
				hornet = {}
				return
	var want := (goal - (hornet.at as Vector3)).limit_length(1.0) * (float(cfg.dive_mps) if hornet.dive else float(cfg.fly_mps))
	hornet.vel = (hornet.vel as Vector3).lerp(want, clampf(dt * (7.0 if hornet.dive else 3.0), 0.0, 1.0))
	var next: Vector3 = hornet.at + hornet.vel * dt
	# (its nose meets the wall, not its middle)
	if sees(hornet.at, next + (hornet.vel as Vector3).normalized() * float(cfg.hornet_nose_m) * float(cfg.hornet_k)):
		hornet.at = next
	else:
		hornet.vel = -(hornet.vel as Vector3) * 0.5
		hornet.dive = false
	hornet.fit = minf(_room(f) / float(cfg.hornet_long_m), float(hornet.get("fit", 0.0)) + float(cfg.hornet_grow_s) * dt)


## The clear way (m) from the hornet to the man it hunts and to the walls about it.
func _room(f: Fighter) -> float:
	var room := float(cfg.hornet_long_m) * float(cfg.hornet_k) * float(cfg.hornet_far_k)
	if f != null:
		room = minf(room, (hornet.at as Vector3).distance_to(f.torso.global_position) - f.torso.half_ext.x)
	var b := SolidPieces.basis_fwd(hornet.vel)
	for way: Vector3 in [b.z, -b.z, b.x, -b.x]:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hornet.at, hornet.at + way * room, MASK))
		if not hit.is_empty():
			room = (hornet.at as Vector3).distance_to(hit.position)
	return maxf(0.0, room)


## How large it is drawn. Larger far from the eye, so that the man it hunts and the man who sent it both see it across the yard;
## never larger than the room about it, so it is back at its own size when it strikes and never shows through a head or a wall.
func hornet_size() -> float:
	var eye := get_viewport().get_camera_3d()
	var far := clampf(eye.global_position.distance_to(hornet.at) / float(cfg.hornet_near_m), 1.0, float(cfg.hornet_far_k)) if eye != null else 1.0
	return float(cfg.hornet_k) * clampf(float(hornet.get("fit", 0.0)) / float(cfg.hornet_k), 1.0, far)


func _reach(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	var tip := ev.caster.tip()
	for f: Fighter in others():
		var part := _nearest(f, tip)
		if part.global_position.distance_to(tip) > float(cfg.ferrule_m) or not sees(tip, part.global_position):
			continue
		_tick = 0.9
		ferrule -= 1
		var way := tip.direction_to(part.global_position)
		if not warded(f, way, tip, "metal"):
			_strike_and_brand(f, part, way, 1.0 / float(cfg.ferrule_n))
		return


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	for s: Dictionary in slugs:
		if not s.fell and (s.at as Vector3).distance_to(at) <= r + 0.7:
			s.cold = maxf(float(s.cold), 0.01)
			for i in 5:
				puffs.append({"at": s.at + Vector3(sin(i * 2.1), 0.2 * i, cos(i * 2.1)) * 0.14, "t": 0.0, "steam": true})
			_drop(s, "quenched")
			cue("steam_hiss", s.at)
	if not buried.is_empty() and (buried.at as Vector3).distance_to(at) <= r + float(buried.r):
		buried = {}
		note("quenched", at)
	rack = rack.filter(func(q): return (q.at as Vector3).distance_to(at) > r + 0.4)


func spark(at: Vector3, r: float) -> void:
	for s: Dictionary in slugs:
		if (s.at as Vector3).distance_to(at) <= r + 0.4:
			_drop(s, "knocked")


func over() -> bool:
	return age > 0.3 and slugs.is_empty() and shots.is_empty() and puffs.is_empty() and rack.is_empty() and buried.is_empty() and hornet.is_empty() \
		and hold_t < 0.0 and ferrule <= 0


# ------------------------------------------------------------------------------------------------ the look

## 1 = straight from the forge, 0 = cold iron.
static func forge(k: float, i: int) -> Color:
	var u := clampf(1.0 - k + 0.13 * float(i % 3), 0.0, 1.0) * 5.0
	if u >= 4.2:
		return IRON[i % 4]
	return (HOT[mini(4, int(u))] as Color).lerp(HOT[mini(4, int(u) + 1)], u - int(u))


## A forged billet: a square iron bar with a hammered head, collars and a chisel nose.
static func billet(out: Array, t: Transform3D, size: float, heat: float, seed_ := 0, bite := 0.0) -> void:
	var rows := 8
	var s := size / 5.0
	for z in rows:
		var u := float(z) / (rows - 1)
		var half := 2 if z < 2 else (1 if z < 6 else 0)
		for x in range(-half, half + 1):
			for y in range(-half, half + 1):
				if half == 2 and absi(x) == 2 and absi(y) == 2:
					continue
				if maxi(absi(x), absi(y)) < half and z > 0 and z < 7:
					continue
				var i := x * 3 + y * 5 + z * 7 + seed_
				# (Lodged, only the end in him is hot: what stands out of him is black iron.)
				var hot := clampf(heat * lerpf(0.55 + 0.75 * u, 1.5 * u * u - 0.05, bite), 0.0, 1.0)
				out.append(VoxelShape.cube(t * Vector3(x * s, y * s, (3.0 - z) * s), s * 1.04, forge(hot, absi(i)), 0.15 + 2.1 * hot * hot, 0.0 if hot > 0.3 else 1.0))


func _slug_cubes(t: float, _v: float) -> Array:
	var out := []
	billet(out, Transform3D(Basis(Vector3.FORWARD, t * 8.0), Vector3.ZERO), by_size("slug_m"), 1.0)
	# Scale flakes tear off behind it and darken. They fall away: this is hot iron, not a fireball.
	for i in 14:
		var u := fposmod(t * 3.1 + i * 0.173, 1.0)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(cos(a) * (0.08 + 0.12 * u), sin(a) * 0.1 - 0.5 * u * u, 0.25 + 1.5 * u), 0.075 * (1.0 - 0.7 * u), forge(1.0 - u, i), 2.0 * (1.0 - u)))
	return out


func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	for s: Dictionary in slugs:
		_draw_slug(out, s)
	for r: Dictionary in rack:
		if float(r.t) < 0.0:
			continue
		var up := clampf(float(r.t) * 3.5, 0.0, 1.0)
		# An iron post with the billet clamped across the top, nose to the foe.
		for j in int(((r.at as Vector3).y - (r.foot as Vector3).y) / 0.13 * up):
			out.append(VoxelShape.cube(r.foot + UP * (0.13 * j + 0.05), 0.115 + 0.03 * float(j % 4 == 0), IRON[j % 4], 0.0, 1.0, 1.0))
		billet(out, Transform3D(SolidPieces.basis_fwd(flat_aim()), (r.foot as Vector3).lerp(r.at, up)), float(cfg.rack_m), 0.8 + 0.15 * sin(age * 3.0 + (r.at as Vector3).z * 4.0), 3)
	if not buried.is_empty():
		_draw_buried(out)
	if not hornet.is_empty():
		_draw_hornet(out)
	if ferrule > 0:
		var tip := ev.caster.tip()
		billet(out, Transform3D(SolidPieces.basis_fwd(ev.caster.f.torso.global_basis.z), tip), 0.2, 0.75 + 0.2 * sin(age * 6.0), 1)
	for q in puffs:
		var u := float(q.t) / 1.1
		for i in 4:
			var a := i * 1.7 + (q.at as Vector3).x * 9.0
			# Lit matter (no emission: a trace of it would draw them unlit, as black holes): charcoal at the iron, warm grey above.
			var c := Color("dfe9ee") if q.steam else Color("57504c").lerp(Color("a89c90"), minf(1.0, u + 0.12 * i))
			out.append(VoxelShape.cube(q.at + Vector3(cos(a) * 0.12 * (1 + u), 0.15 + u * (0.7 + 0.14 * i), sin(a) * 0.12 * (1 + u)), 0.15 * (1.0 - 0.12 * i) * minf(1.0, u * 8.0) * (1.0 - u), c, 0.0))
	for q in drops:
		var u := float(q.t) / 0.7
		out.append(VoxelShape.cube(q.at, 0.065 * (1.0 - 0.6 * u), forge(1.0 - u * 0.8, 0), 2.2 * (1.0 - u)))
	if hold_t >= 0.0:
		var hand := ev.caster.tip()
		for i in 8:
			var a := TAU * i / 8.0 + age * 5.0
			out.append(VoxelShape.cube(hand + (Vector3(cos(a), sin(a), 0)) * 0.14, 0.07, forge(0.85, i), 1.4))
	vox.set_cubes(Ice.clear_eye(out, get_viewport().get_camera_3d()))
	_lamps()


func _draw_slug(out: Array, s: Dictionary) -> void:
	var heat := 1.0 - float(s.cold)
	if s.fell:
		heat = minf(heat, 0.75) * clampf(1.0 - float(s.t) / float(cfg.lie_s), 0.0, 1.0)
	else:
		heat *= 1.0 - 0.35 * float(s.beats) / float(cfg.beats)
		# Each beat it flares.
		heat = minf(1.0, heat + 0.4 * maxf(0.0, float(s.next) / float(cfg.beat_s) - 0.7))
	var n: Vector3 = s.n if s.f == null or s.fell else (s.part.global_basis * (s.nl as Vector3)).normalized()
	var shrink := 1.0 if not s.fell else clampf((float(cfg.lie_s) - float(s.t)) * 2.0, 0.0, 1.0)
	var size := by_size("slug_m") * lerpf(0.6, 1.0, sqrt(clampf(float(s.k) * 1.4, 0.0, 1.0)))
	billet(out, Transform3D(SolidPieces.basis_fwd(-n) if not s.fell else Basis(Vector3.RIGHT, 1.3), s.at + n * size * (0.35 if s.fell else 0.55)), size * shrink * (1.0 if s.fell else float(cfg.lodged_k)), heat, int(s.beats), 0.0 if s.fell else 1.0 - 0.15 * float(s.beats))
	if s.fell:
		return
	# The ring of glowing matter round the bite widens beat by beat: this is where the hole will be.
	var side := n.cross(UP).normalized() if absf(n.y) < 0.95 else Vector3.RIGHT
	var up := side.cross(n)
	var r := size * (0.45 + 0.09 * int(s.beats))
	for i in 12:
		var a := TAU * i / 12.0
		out.append(VoxelShape.cube(s.at + (side * cos(a) + up * sin(a)) * r * (1.0 + 0.12 * sin(i * 5.0)), 0.07, forge(0.62 + 0.3 * sin(age * 9.0 + i * 1.9), i), 1.3))


func _draw_buried(out: Array) -> void:
	var at: Vector3 = buried.at
	var r := float(buried.r) * clampf(age * 2.2, 0.0, 1.0)
	# A smith's floor plate: a square iron grate with riveted corners, the billet standing in its middle and heat in the seams.
	var n := int(r / 0.16)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var edge := maxi(absi(x), absi(z))
			var seam := x % 3 == 0 or z % 3 == 0
			if edge == n or (seam and edge > 1):
				var u := float(edge) / maxf(1, n)
				var hot := clampf(0.9 - u + 0.25 * sin(age * 2.6 - u * 5.0), 0.0, 1.0)
				out.append(VoxelShape.cube(at + Vector3(x * 0.16, 0.02, z * 0.16), 0.15, forge(hot, absi(x * 3 + z)), 1.5 * hot, 0.0 if hot > 0.3 else 1.0))
	for k in 4:
		var c := Vector3(cos(PI * 0.25 + PI * 0.5 * k), 0, sin(PI * 0.25 + PI * 0.5 * k)) * n * 0.16 * 1.414
		out.append(VoxelShape.cube(at + c + UP * 0.08, 0.17, IRON[3], 0.0, 1.0, 1.0))
	billet(out, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at + UP * 0.12), 0.34, 0.8 + 0.2 * sin(age * 2.6), 2)


func _draw_hornet(out: Array) -> void:
	var big := hornet_size()
	var t := Transform3D(SolidPieces.basis_fwd(hornet.vel if (hornet.vel as Vector3).length() > 0.4 else flat_aim()) * Basis.from_scale(Vector3.ONE * big), hornet.at)
	# Head, thorax, three-ringed belly and a white-hot sting; four iron wings that blur.
	for i in 5:
		var w: float = [0.17, 0.21, 0.23, 0.19, 0.12][i]
		for k in 6:
			var a := TAU * k / 6.0
			out.append(VoxelShape.cube(t * Vector3(cos(a) * w * 0.6, sin(a) * w * 0.6, -0.26 + 0.14 * i), 0.13 * big, forge(0.45 + 0.16 * i if i > 1 else 0.0, k + i), 0.6 * i, 1.0 if i < 2 else 0.0))
	for j in 4:
		out.append(VoxelShape.cube(t * Vector3(0, -0.03 * j, 0.42 + 0.07 * j), (0.085 - 0.014 * j) * big, HOT[0], 2.6))
	for s in [-1.0, 1.0]:
		out.append(VoxelShape.cube(t * Vector3(s * 0.08, 0.06, -0.36), 0.075 * big, HOT[1], 2.0))
		for w in 2:
			var beat := sin(age * 60.0 + w) * 0.5
			for j in 5:
				out.append(VoxelShape.cube(t * Vector3(s * (0.14 + 0.1 * j), 0.16 + beat * 0.07 * j, -0.05 + 0.2 * w), 0.09 * big, IRON[(j + w) % 4], 0.1, 1.0, 1.0))


func _lamps() -> void:
	var d := VfxDirector.current
	if not is_instance_valid(d):
		return
	var spots := []
	for s: Dictionary in slugs:
		if spots.size() < 3 and float(s.cold) <= 0.0 and not s.fell:
			spots.append(s.at)
	for r: Dictionary in rack:
		if spots.size() < 3 and rack.find(r) % 3 == 1:
			spots.append(r.at)
	if not hornet.is_empty():
		spots.append(hornet.at)
	if not buried.is_empty():
		spots.append(buried.at + UP * 0.3)
	while lamps.size() > spots.size():
		d.lights.release(lamps.pop_back())
	for i in spots.size():
		if i >= lamps.size():
			lamps.append(d.lights.request("travel", HOT[2], 2.4, 3.6, spots[i]))
		d.lights.move(lamps[i], spots[i])


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		for l in lamps:
			VfxDirector.current.lights.release(l)


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	if not buried.is_empty() and near_flat(buried.at, at, float(buried.r)):
		return buried.at
	for r: Dictionary in rack:
		if near_flat(r.at, at, float(cfg.rack_near_m)):
			return r.at
	return Vector3.INF
