extends "res://scripts/duel/pairs/pair_cast.gd"
## What the first eight pairs each wrote for themselves, once: the picture's voxels, one budget for each body, a held Beam, a
## trap that waits, a coat on the caster, and loose matter that falls, bounces off what it meets and lies still. A pair's own
## file says only what its matter IS. `work` replaces step(), `paint` adds its cubes, `busy` says that its matter still lives.
const Zone := preload("res://scripts/duel/pairs/floor_zone.gd")
const Steam := preload("res://scripts/duel/pairs/steam.gd")
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const Eye := preload("res://scripts/duel/pairs/crystal.gd")
var vox: VoxelShape
var held := -1.0                     # seconds of the held Beam (< 0: none)
var trap := {}                       # {at, r, arm}
var coat := 0.0                      # seconds left of the Imbue
var bits: Array = []                 # {at, vel, size, c, emit, t, life, lies}
var _given := {}                     # body -> N s it took from this cast
var _lamps: Array = []
var _beat := 0


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	super()


func work(_dt: float) -> void: pass
func paint(_out: Array) -> void: pass
func glows() -> Array: return []     # [{at, c, e, r}] at most three lights
func busy() -> bool: return false
func meets() -> bool: return true


static func rnd(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func step(dt: float) -> void:
	coat = maxf(0.0, coat - dt) if is_instance_valid(source) and source.alive else 0.0
	if not trap.is_empty() and (age > spec.duration_s or retired):
		trap = {}
	work(dt)
	_fall(dt)


func over() -> bool:
	return age > 0.3 and bits.is_empty() and held < 0.0 and trap.is_empty() and coat <= 0.0 and not busy()


# ------------------------------------------------------------------------------------------------ blows

## A blow inside the budget of the whole cast: whatever the form throws, one body never takes more than one Bolt carries.
func blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	J = minf(J, left_for(f))
	if J <= 0.05 or not is_instance_valid(part):
		return null
	_given[f.get_instance_id()] = float(_given.get(f.get_instance_id(), 0.0)) + J
	return strike(f, part, at, way, J, school, kind, heat)


## Matter that eats its way in (melt, acid): a hole of `m` metres through the robe and what is under it, for one blow.
static func eats(h: HitEvent, m: float) -> void:
	if h != null:
		h.set_meta(&"crush", m)


func left_for(f: Fighter) -> float:
	return budget - float(_given.get(f.get_instance_id(), 0.0))


## His lowest live limb on `side` ("" either), or the lowest part of a beast.
func leg(f: Fighter) -> VoxelPart:
	var legs := RuneTrap.shins_of(f)
	return legs[cast_id % legs.size()] if not legs.is_empty() else Growth.lowest(f)


## Bodies whose trunk is within `r` of `at` and not behind something solid: [fighter, metres].
func near(at: Vector3, r: float, own := false) -> Array:
	var out := []
	for f: Fighter in others() + ([source] if own else []):
		var part := brushes(f, at, r) if f is Creature else f.torso
		if part == null:
			continue
		var d := maxf(0.0, part.global_position.distance_to(at) - (part.half_ext.length() if f is Creature else 0.25))
		if d <= r and sees(at, part.global_position):
			out.append([f, d, part])
	return out


# ------------------------------------------------------------------------------------------------ forms

func spot_ahead() -> Vector3:
	return ground(ev.lock_point + UP * 0.2)


## Three or `n` points of a wall across the way he aims.
func row(n: int, half: float) -> Array:
	var mid := spot_ahead()
	var out := []
	if mid.is_finite():
		var side := flat_aim().cross(UP).normalized()
		for i in n:
			var foot := ground(mid + side * lerpf(-half, half, float(i) / maxi(1, n - 1)))
			if foot.is_finite():
				out.append(foot)
	return out


func ring(n: int, r: float, from := Vector3.INF, turn := 0.0) -> Array:
	var c: Vector3 = from if from.is_finite() else feet_point()
	var a0 := flat_aim()
	var out := []
	for i in n:
		var foot := ground(c + a0.rotated(UP, TAU * i / n + turn) * r)
		if foot.is_finite() and sees(c + UP * 0.6, foot + UP * 0.6):
			out.append(foot)
	return out


func set_trap(at: Vector3, r: float) -> void:
	lasting = true
	trap = {"at": at, "r": r, "arm": age + float(cfg.arm_s)}


## Who has just stepped into the waiting trap. It is spent by it.
func sprung() -> Fighter:
	if trap.is_empty() or age < float(trap.arm):
		return null
	for f: Fighter in others():
		if not f.in_air() and flat_gap(f, trap.at) <= float(trap.r):
			note("sprung", f)
			return f
	return null


func beam() -> void:
	held = 0.0


## The held Beam this step: {from, dir, to, hit} or {} once it is let go.
func stream(dt: float) -> Dictionary:
	if held < 0.0:
		return {}
	held += dt
	if held > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		held = -1.0
		return {}
	var hand := ev.caster.tip()
	var mark: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
	var dir := hand.direction_to(mark)
	var far := float(cfg.beam_m)
	var hit := SpellPhysics.beam_contact(hand, hand + dir * far, source)
	var to: Vector3 = hit.at if not hit.is_empty() and hand.distance_to(hit.at) <= far else hand + dir * far
	return {"from": hand, "dir": dir, "to": to, "hit": hit if to == hit.get("at", Vector3.INF) else {}}


## A coat over the caster; `hit` is told of every blow he takes from another while it lasts: (HitEvent, VoxelPart).
func set_coat(hit: Callable) -> void:
	coat = spec.duration_s
	court.hits.landed.connect(func(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
		if coat > 0.0 and f == source and h.caster_id != source.slot:
			hit.call(h, part))


# ------------------------------------------------------------------------------------------------ loose matter

func fling(at: Vector3, vel: Vector3, size: float, c: Color, emit := 0.0, life := 1.2, sheen := 0.0) -> void:
	if bits.size() < int(Tuning.value("lab.pairs").bits_max) and vox != null:
		bits.append({"at": at, "vel": vel, "size": size, "c": c, "emit": emit, "t": 0.0, "life": life, "lies": false, "sheen": sheen})


## A crown of `n` drops thrown up off a surface with normal `out`.
func splash(at: Vector3, out: Vector3, n: int, mps: float, size: float, colors: Array, emit := 0.0, sheen := 0.0) -> void:
	var side := out.cross(UP).normalized() if absf(out.y) < 0.9 else Vector3.RIGHT
	var up := side.cross(out)
	var k := bits.size() + cast_id
	for i in n:
		var a := TAU * (i + rnd(i, k)) / n
		var v := (out * (0.7 + 0.7 * rnd(i, k + 1)) + (side * cos(a) + up * sin(a)) * (0.5 + 0.7 * rnd(i, k + 2))) * mps
		fling(at + out * 0.06, v, size * (0.6 + 0.8 * rnd(i, k + 3)), colors[i % colors.size()], emit, 0.7 + 0.8 * rnd(i, k + 4), sheen)


func _fall(dt: float) -> void:
	if bits.is_empty():
		return
	_beat += 1
	var space := get_world_3d().direct_space_state
	for i in bits.size():
		var b: Dictionary = bits[i]
		b.t = float(b.t) + dt
		if b.lies:
			continue
		b.vel += Vector3.DOWN * 9.8 * dt
		if (i + _beat) % 3 == 0:         # (each looks ahead over the three steps it is about to take)
			var way: Vector3 = b.vel * dt * 3.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(b.at, b.at + way + way.normalized() * float(b.size) * 0.5, SolidPieces.mask()))
			if not hit.is_empty():
				b.at = hit.position + (hit.normal as Vector3) * float(b.size) * 0.45
				if (hit.normal as Vector3).y > 0.6 and not hit.collider is VoxelPart:
					b.lies = true
					continue
				b.vel = (b.vel as Vector3).slide(hit.normal) * 0.3 + (hit.normal as Vector3) * 0.4
		b.at += (b.vel as Vector3) * dt
	bits = bits.filter(func(b): return float(b.t) < float(b.life))


# ------------------------------------------------------------------------------------------------ the picture

func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	paint(out)
	for b: Dictionary in bits:
		var u := float(b.t) / float(b.life)
		var s := float(b.size) * minf(1.0, (1.0 - u) * 3.0)
		out.append(VoxelShape.cube(b.at, s, b.c, float(b.emit) * (1.0 - u), 1.0, float(b.sheen)))
	vox.set_cubes(Eye.clear_eye(out, get_viewport().get_camera_3d()))
	var d := VfxDirector.current
	if not is_instance_valid(d):
		return
	var spots := glows().slice(0, 3)
	while _lamps.size() > spots.size():
		d.lights.release(_lamps.pop_back())
	for i in spots.size():
		var g: Dictionary = spots[i]
		if i >= _lamps.size():
			_lamps.append(d.lights.request("travel", g.c, float(g.e), float(g.r), g.at))
		d.lights.move(_lamps[i], g.at)
		d.lights.set_energy(_lamps[i], float(g.e))


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		for l in _lamps:
			VfxDirector.current.lights.release(l)
