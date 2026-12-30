extends "res://scripts/duel/pairs/pair_cast.gd"
## What the first eight pairs each wrote for themselves, once: the picture's voxels, one budget for each body, a held Beam, a
## trap that waits, a coat on the caster, and loose matter that falls, bounces off what it meets and lies still. A pair's own
## file says only what its matter IS. `work` replaces step(), `paint` adds its cubes, `busy` says that its matter still lives.
const Zone := preload("res://scripts/duel/pairs/floor_zone.gd")
const Steam := preload("res://scripts/duel/pairs/steam.gd")
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const IceFloor := preload("res://scripts/duel/pairs/ice_floor.gd")
const Rime := preload("res://scripts/duel/pairs/rime.gd")
const Snow := preload("res://scripts/duel/pairs/snow.gd")
const Eye := preload("res://scripts/duel/pairs/crystal.gd")
var vox: VoxelShape
var held := -1.0                     # seconds of the held Beam (< 0: none)
var trap := {}                       # {at, r, arm}
var coat := 0.0                      # seconds left of the Imbue
var bits: Array = []                 # {at, vel, size, c, emit, t, life, lies}
var ice: IceFloor                    # frozen floor of this cast (make_ice)
var snow: Snow                       # its snow (make_snow)
var rimes: Array = []                # Rime: limbs it froze (freeze)
var thrown: Array = []               # its bodies in flight: the cast lives as long as they do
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
	if ice != null:
		if retired:
			ice.life = minf(ice.life, 1.0)
		ice.ride(dt)
	if snow != null:
		snow.step(dt)
	for m: Rime in rimes.duplicate():
		if not m.step(dt):
			rimes.erase(m)
			thawed(m)
	_fall(dt)


func over() -> bool:
	if (ice != null and not ice.cells.is_empty()) or (snow != null and not (snow.flakes.is_empty() and snow.packs.is_empty())) or not rimes.is_empty():
		return false
	thrown = thrown.filter(func(p): return p.in_flight())
	return age > 0.3 and thrown.is_empty() and bits.is_empty() and held < 0.0 and trap.is_empty() and coat <= 0.0 and not busy()


# ------------------------------------------------------------------------------------------------ blows

## A blow inside the budget of the whole cast: whatever the form throws, one body never takes more than one Bolt carries.
func blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	# A living lottery can be aimed again after the quote. Check the
	# current owner before the native result reserves any impact budget.
	if has_meta(&"rolled_receipt") and get_meta(&"rolled_receipt") in ["life+chaos","chaos+life"]:
		if not is_instance_valid(f) or not is_instance_valid(source) or f==source:
			return null
		if f is Creature:
			var owner_seat := int((f as Creature).memory.get("summoner",-1))
			if owner_seat>=0 and (owner_seat==source.slot or SpellHits.teammate(owner_seat,source)):
				return null
		elif friend(f):
			return null
	J = minf(J, left_for(f))
	if J <= 0.05 or not is_instance_valid(part):
		return null
	_given[f.get_instance_id()] = float(_given.get(f.get_instance_id(), 0.0)) + J
	var h := strike(f, part, at, way, J, school, kind, heat)
	if h != null and has_meta(&"rolled_receipt"):
		h.set_meta(&"rolled_actor", get_instance_id())
	return h


func throw_body(school: String, J: float, hit: Callable, look: Callable, from := Vector3.INF, dir := Vector3.INF, mps := -1.0) -> SolidPieces.Piece:
	if get_meta(&"rolled_receipt","")=="psychic+chaos" and school=="psychic":
		look = func(t: float,speed: float) -> Array:
			return preload("res://scripts/duel/pairs/psychic_lens.gd").flight(t,speed,Color("ffa1dc"))
	var p := super(school, J, hit, look, from, dir, mps)
	if p != null:
		thrown.append(p)
	return p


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


## Moves his whole body over the floor toward the speed `v`, by no more than `mps2`: he slides, his boots with him. A wall stops him.
## A beast goes by its own share of a pull. Returns false when something solid is in the way.
func carry(f: Fighter, v: Vector3, mps2: float, dt: float) -> bool:
	var beast := f is Creature
	var now := f.torso.linear_velocity.slide(UP)
	var dv := (v.slide(UP) - now).limit_length(mps2 * (f.plumb_response() if "gravity" in [spec.subject,spec.payload] else 1.0) * dt * float(home.room.yields(f)))
	var next := now + dv
	if not beast and f.on_ground and f.state == "stand" and next.length() > 0.2:
		if not thing_ahead(f, next.normalized(), 0.35).is_empty():
			return false
		f.reel_v = next
		f.reel_s = dt
		f.reel_t = 2.0 * dt
		for foot: Variant in f.feet.values():
			if foot != null and not foot.swing:
				foot.anchor += next * dt
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(dv * part.mass)
	return true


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
## A ray out of the floor needs a settled collider after a landing or
## teleport. Recheck proximity next step, before spending the trap.
func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age < float(trap.arm):
		return null
	for f: Fighter in others():
		if not f.in_air() and flat_gap(f, trap.at) <= float(trap.r):
			if settle and trap.get("landing", 0) != f.get_instance_id():
				trap["landing"] = f.get_instance_id()
				return null
			note("sprung", f)
			return f
	if settle:
		trap.erase("landing")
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
	if ev.has_meta(&"ord_sleeve_fire"):
		# The lock was translated once at release. Preserve its relative aim
		# after a seal and never let a later cuff steal this stream.
		if not ev.aim_fn.is_valid():
			mark = hand + (ev.lock_point - ev.tip)
		if source.has_meta(&"ord_sleeve"):
			var link: Variant = source.get_meta(&"ord_sleeve")
			if is_instance_valid(link) and link.get_instance_id() == int(ev.get_meta(&"ord_sleeve_fire")):
				var start: Vector3 = link.launch_point(source,hand)
				mark += start-hand
				hand = start
	var dir := hand.direction_to(mark)
	var far := float(cfg.beam_m)
	# These hands trace again on the actual beam pulse. Passing a bent
	# direction here would restart it at the hand, skipping the first leg
	# and spending the same lens twice, even between pulses.
	if spec.subject == "light" and spec.payload in ["fire","levitation","telekinesis"]:
		return {"from":hand, "dir":dir, "to":hand+dir*far, "hit":{}}
	if spec.subject == "light" and is_inside_tree() and (get_tree().has_group(&"pair_mirage") or get_tree().has_group(&"ord_dark_wells")):
		var arch := preload("res://scripts/duel/pairs/light_path.gd").trace(self, hand, hand + dir * far)
		if arch.turn.is_finite():
			note("mirage", arch.turn)
			return {"from":hand, "dir":arch.dir, "to":arch.to, "hit":arch.hit, "turn":arch.turn}
	var hit := SpellPhysics.beam_contact(hand, hand + dir * far, source)
	var to: Vector3 = hit.at if not hit.is_empty() and hand.distance_to(hit.at) <= far else hand + dir * far
	return {"from": hand, "dir": dir, "to": to, "hit": hit if to == hit.get("at", Vector3.INF) else {}}


## Wizard seats and creature instance IDs are independent. Keep only
## the ID across the deferred reply, never a reference to a dead body.
static func coat_hit(h: HitEvent, at: Vector3) -> Dictionary:
	return {"slot": h.caster_id, "beast": int(h.get_meta(&"attacking_creature", 0)), "at": at}


## A physical grip carries the holder itself instead of a HitEvent.
static func coat_grab(holder: Node, at: Vector3) -> Dictionary:
	if not is_instance_valid(holder) or not holder is Fighter:
		return {"slot": -1, "beast": 0, "at": at}
	return {"slot": (holder as Fighter).slot,
		"beast": holder.get_instance_id() if holder is Creature else 0, "at": at}


static func coat_from(f: Fighter, reply: Dictionary) -> bool:
	if not is_instance_valid(f) or not f.alive or f.is_queued_for_deletion():
		return false
	var id := int(reply.get("beast", 0))
	if id != 0:
		return f is Creature and f.get_instance_id() == id
	return not f is Creature and int(reply.slot) >= 0 and f.slot == int(reply.slot)


## The queue reports refused hits too. A blow absorbed by a worn plate
## reaches the robe, but a separate barrier or an immunity does not.
static func robe_contact(res: Dictionary) -> bool:
	if res.is_empty() or res.get("cocoon", false) or res.get("clot", false) or res.get("deflected", false) or res.get("stone", false):
		return false
	return not res.get("blocked", false) or res.get("armor", false)


func set_coat(hit: Callable) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+fire":
		set_meta(&"fuel_coat",hit)
	coat = spec.duration_s
	# A Dusk Draw mantle chooses its body on the blow that spends it.
	if get_meta(&"rolled_receipt","") == "chaos+shadow":
		set_meta(&"dusk_reply",hit)
		return
	court.hits.landed.connect(func(h: HitEvent, f: Fighter, part: VoxelPart, result: Dictionary) -> void:
		if coat <= 0.0 or f != source or f.untouchable or not robe_contact(result):
			return
		# A creature can share the wearer's slot. Its owner, not that
		# slot, determines allegiance. Anonymous falling debris still hits.
		if h.has_meta(&"attacking_creature"):
			var attacker := instance_from_id(int(h.get_meta(&"attacking_creature"))) as Creature
			if not is_instance_valid(attacker) or _allied_summon(attacker):
				return
		elif h.caster_id == f.slot or SpellHits.teammate(h.caster_id, f):
			return
		hit.call(h, part))


# ------------------------------------------------------------------------------------------------ frozen

func make_ice(secs: float, mps := 7.0) -> IceFloor:
	ice = IceFloor.new(self, mps)
	ice.life = secs
	ice.grip = float(cfg.grip)
	return ice


func make_snow(wind: Callable) -> Snow:
	snow = Snow.new(self)
	snow.wind = wind
	return snow


## Ice closes over `limbs` of his for `secs`. The next blow that lands on him, of any other cast, breaks it off and bites.
func freeze(f: Fighter, limbs: Array, secs: float, at: Vector3, thick := 1.0) -> Rime:
	for m: Rime in rimes:
		if m.f == f:
			m.secs = maxf(m.secs, m.t + secs)
			return m
	if rimes.is_empty() and not court.hits.landed.is_connected(_on_ice):
		court.hits.landed.connect(_on_ice)
	var made := Rime.new(self, f, limbs, secs, at, thick)
	rimes.append(made)
	note("froze", f)
	return made


func frozen(f: Fighter) -> Rime:
	for m: Rime in rimes:
		if m.f == f:
			return m
	return null


func thawed(_m: Rime) -> void: pass


func _on_ice(h: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	var m := frozen(f)
	# Only a matched Pitchglass strike resonates with the small frozen limb.
	# A draw bills its outer order. Its own freezing blow must not crack
	# that same actor's new ice when the queued hit arrives.
	if h.get_meta(&"rolled_actor", 0) == get_instance_id():
		return
	if h.get_meta(&"off_pitch", false):
		return
	if m != null and h.get_meta(&"pair", "") != spec.subject + "+" + spec.payload and h.kind != "burn":
		_crack.call_deferred(m, h.velocity.normalized())


func _crack(m: Rime, way: Vector3) -> void:
	if m.done or not m.f.alive:
		return
	rimes.erase(m)
	m.crack(way)
	note("cracked", m.f)
	var part: VoxelPart = m.parts[0] if not m.parts.is_empty() and is_instance_valid(m.parts[0]) else m.f.torso
	eats(blow(m.f, part, part.global_position, way, budget * float(cfg.crack_k), "ice", "blunt"), float(cfg.crack_m))
	thawed(m)


## Fire's answer to anything frozen: the floor runs away as water and he comes free.
func melt(at: Vector3, r: float) -> void:
	if ice != null and ice.melt(at, r + 0.3):
		note("melted", at)
		splash(at, UP, 6, 1.6, 0.1, [Color("5fc0e6"), Color("9fdcf2")], 0.0, 1.0)
	for m: Rime in rimes.duplicate():
		if m.parts.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(at) < r + 0.3) or (m.f is Creature and brushes(m.f, at, r) != null):
			rimes.erase(m)
			m.thaw()
			note("thawed", m.f)
			cue("steam_hiss", at)
			thawed(m)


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
	var fields: Array = get_tree().get_nodes_in_group(&"pair_hour_fields") if get_tree().has_group(&"pair_hour_fields") else []
	for i in bits.size():
		var b: Dictionary = bits[i]
		var local_dt := dt
		for hour: Node in fields:
			if is_instance_valid(hour) and hour.solid == court.solid:
				local_dt = minf(local_dt, dt * float(hour.rate(b.at)))
		b.t = float(b.t) + local_dt
		if b.lies:
			continue
		b.vel += Vector3.DOWN * 9.8 * local_dt
		if (i + _beat) % 3 == 0:         # (each looks ahead over the three steps it is about to take)
			var way: Vector3 = b.vel * local_dt * 3.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(b.at, b.at + way + way.normalized() * float(b.size) * 0.5, SolidPieces.mask()))
			if not hit.is_empty():
				b.at = hit.position + (hit.normal as Vector3) * float(b.size) * 0.45
				if (hit.normal as Vector3).y > 0.6 and not hit.collider is VoxelPart:
					b.lies = true
					continue
				b.vel = (b.vel as Vector3).slide(hit.normal) * 0.3 + (hit.normal as Vector3) * 0.4
		b.at += (b.vel as Vector3) * local_dt
	bits = bits.filter(func(b): return float(b.t) < float(b.life))


# ------------------------------------------------------------------------------------------------ the picture

func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	paint(out)
	if ice != null:
		ice.paint(out)
	if snow != null:
		snow.paint(out)
	for m: Rime in rimes:
		m.paint(out)
	for b: Dictionary in bits:
		var u := float(b.t) / float(b.life)
		var s := float(b.size) * minf(1.0, (1.0 - u) * 3.0)
		out.append(VoxelShape.cube(b.at, s, b.c, float(b.emit) * (1.0 - u), 1.0, float(b.sheen)))
	if is_instance_valid(court) and court.has_meta(&"stale_spell") and is_instance_valid(court.get_meta(&"stale_spell")):
		out = court.get_meta(&"stale_spell").old_spell(self,out)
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
	if ice != null:
		ice.let_go()
	if is_instance_valid(VfxDirector.current):
		for l in _lamps:
			VfxDirector.current.lights.release(l)
