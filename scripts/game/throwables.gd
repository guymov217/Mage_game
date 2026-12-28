class_name Throwables
extends Node3D
## Pots, arrows, darts and the rest (throwables.js, weaponFx.js): what each one does where it
## breaks, the zones they leave on the sand (sand cloud, fire, acid, caltrops, oil, honey,
## smoke), the burning spray of Greek fire, the hotbar of a campaign kit, and the weapons that
## shoot (bows, crossbows, flame poles). Host side; `m` is the Match.

const POTS := {"thunderPot": "pot_thunder", "nailPot": "pot_nail", "greekFire": "pot_fire", "vitriol": "pot_acid",
	"caltrops": "pot_caltrops", "goat": "pot_goat", "bola": "pot_bola", "oliveOil": "pot_oil", "garum": "pot_garum", "honey": "pot_honey", "smoke": "pot_smoke",
	"mystery": "pot_mystery", "chickens": "pot_chickens", "anvil": "pot_anvil", "harpoon": "pot_harpoon", "discus": "pot_discus", "net": "net", "bigNet": "pot_bignet"}
## The things a hand holds ready that are not pots (thrown with F all the same).
const HELD := {"darts": "pot_dart", "torch": "torch"}
## The special arrows (user: arrows for archers, bought one at a time and kept in the bag; its number
## picks one for the bow, which looses it, a stack's worth, till it runs out, and its number again
## puts it back): the kit id and the arrow it looses. ARROW_IDS numbers them on the wire (0: none).
const ARROWS := {"fireArrow": "pot_arrow_fire", "poisonArrow": "pot_arrow_poison", "frostArrow": "pot_arrow_ice",
	"blastArrow": "pot_arrow_blast", "bodkinArrow": "pot_arrow_pierce", "barbedArrow": "pot_arrow_barb"}
const ARROW_IDS := ["", "fireArrow", "poisonArrow", "frostArrow", "blastArrow", "bodkinArrow", "barbedArrow"]
## A blasting arrow's burst: a small blast that wounds what is round it (a thunder pot's is THUNDER).
const BLAST_ARROW := {"power": 12.0, "radius": 1.8}
## Kit items that are no more, and what an old bag's are now (user: the sand pot and the smoke
## pot made one; the beehive and the fireball gone, the honey pot's bees and Greek fire in their
## place).
const RENAMED := {"sandPot": "smoke", "beehive": "honey", "fireball": "greekFire"}
const ANVIL_CRUSH_MAX := 0.4   # how wide a crater (its radius, of S) a falling anvil pulps at the most
const ANVIL_BLEED := 0.1       # what its blow adds to the part's bleeding, by its force
const NET_HOLD := {"net": 3.0, "pot_bignet": 4.0}   # seconds a man is held in the net that came down on him
const SMOKE_R := 3.2           # m: the cloud of a smoke pot, across the sand...
const SMOKE_T := 8.0           # ...and the seconds it stands
const SMOKE_SIGHT := 1.8       # m: how far a man sees in it, and how near he is seen from outside
const SMOKE_H := 2.6           # m: how high it stands
const THROW_SPEED := {"pot_anvil": 7.2, "pot_harpoon": 19.0, "pot_discus": 18.0, "pot_bola": 15.5, "pot_bignet": 10.0, "net": 9.0}
const NAILS := 120
const CALTROPS := 14
const ZONE_COLORS := {"sand": Color(0.85, 0.75, 0.54, 0.45), "fire": Color(1.0, 0.48, 0.1, 0.55), "acid": Color(0.56, 0.83, 0.23, 0.7), "caltrops": Color(0.36, 0.37, 0.4, 1.0),
	"oil": Color(0.16, 0.23, 0.06, 0.7), "honey": Color(0.91, 0.63, 0.13, 0.75), "smoke": Color(0.6, 0.6, 0.6, 0.5)}

var m: Node
var zones: Array = []
var drops: Array = []
var swarms: Array = []   # bees out of a broken hive on their way to a man: {pos, target, owner, t, node}
var hives: Array = []    # a honey pot's bees on a man: {target, owner, t, buzz, bees: [{p, v, on, cool, ph, dive, at, part}]}
var _bee_mm: MultiMeshInstance3D = null
var _bee_send := 0.0
var _bee_guest := PackedVector3Array()   # on a guest: where the host last said the bees are
var next_zone := 1
var headless := false

func _init(match_: Node) -> void:
	m = match_
	headless = match_.headless

## What a bag holds: nine kinds at most (one for each number key), and of each as many as can
## be carried into a fight: one of a heavy thing, three pots or bombs, five of something light.
const BAG_KINDS := 9
const STACK_HEAVY := ["anvil", "goat", "bigNet", "harpoon", "telekinesis"]
const STACK_LIGHT := ["bandage", "bread", "wine", "waterSkin", "bananas", "cheese", "darts", "caltrops", "discus"]

static func stack_max(id: String) -> int:
	return 1 if STACK_HEAVY.has(id) else (5 if STACK_LIGHT.has(id) or ARROWS.has(id) else 3)

## Whether one more `id` fits in the bag: below its stack, and a new kind only while there are
## fewer than nine.
static func bag_has_room(inv: Dictionary, id: String) -> bool:
	var have := int(inv.get(id, 0))
	if have >= stack_max(id):
		return false
	if have > 0:
		return true
	var kinds := 0
	for k in inv:
		if int(inv[k]) > 0:
			kinds += 1
	return kinds < BAG_KINDS

## A bag cut down to what it may hold (an old save, a guest's kit): each stack to its most,
## and only the first nine kinds.
static func bag_clamp(inv: Dictionary) -> Dictionary:
	inv = renamed(inv)
	var out := {}
	for id in Data.shop.get("throwables", {}):
		var n := mini(int(inv.get(id, 0)), stack_max(id))
		if n > 0 and out.size() < BAG_KINDS:
			out[id] = n
	return out

## A bag with its old kinds under their new names (RENAMED), counts added together.
static func renamed(inv: Dictionary) -> Dictionary:
	if not inv.keys().any(func(k): return RENAMED.has(str(k))):
		return inv
	var out := {}
	for k in inv:
		var id := str(RENAMED.get(str(k), str(k)))
		out[id] = int(out.get(id, 0)) + int(inv[k])
	return out

static func hotbar_of(inv: Dictionary) -> Array:
	var out := []
	for id in Data.shop.get("throwables", {}):
		if int(inv.get(id, 0)) > 0:
			out.append(id)
	return out

# ---------- Effects (cheap one-shot particle bursts) ----------

## A burst of particles in the colours of `color` (the effects module picks the kind).
func burst(p: Vector3, color: Color, n: int, speed := 2.0, _life := 0.7, _size := 0.05, _up := 1.0) -> void:
	var fx: Fx = m.fx
	if fx == null:
		return
	var kind := "debris"
	if color.r > 0.9 and color.g < 0.75 and color.b < 0.4:
		kind = "fire"
	elif color.g > color.r and color.g > color.b + 0.2:
		kind = "acid"
	elif color.r > 0.6 and color.g > 0.55 and color.b > 0.35 and color.b < color.g:
		kind = "dust"
	elif color.r > 0.7 and color.g < 0.3:
		kind = "blood"
	elif color.b > 0.8 and color.g > 0.8:
		kind = "sparks"
	fx.burst(kind, p, n, Vector3.UP, speed / 2.0)

func flash(p: Vector3, color: Color, energy := 8.0, r := 6.0) -> void:
	if m.fx:
		m.fx.flash(p, color, energy, r)

# ---------- Hits ----------

func _hit(c, part: VoxelPart, J: float, type: String, point: Vector3, dir: Vector3, owner_, extra := {}) -> Dictionary:
	var was_alive: bool = c.alive
	var h := {"impulse": J, "type": type, "hardness": extra.get("hardness", 0.9 if type == "point" else 0.6), "sharpness": extra.get("sharpness", 0.9 if type == "point" else 0.0), "point": point, "dir": dir, "axis": dir, "crush": extra.get("crush", 0.0), "heavy": extra.get("heavy", 0.0)}
	if extra.has("through"):
		h.through = true   # (a bodkin: the channel it makes runs right through the part, Fighter.apply_hit)
	if extra.has("pierce_armor"):
		h.pierce_armor = true   # (and goes through the plate over it, leaving a hole: Fighter.apply_hit)
	if extra.has("mangle"):
		h.mangle = true   # (an anvil: no cap on how many voxels it pulps, nor on how much of a head's brain: Fighter.apply_hit)
	if extra.has("blast"):
		h.blast = extra.blast
		h.blast_r = extra.blast_r
		h.blast_power = extra.get("blast_power", J)
		h.blast_radius = extra.get("blast_radius", 3.0)
	var res: Dictionary = c.apply_hit(part, h)
	if owner_ and owner_ != c:
		c.last_attacker = owner_
	# (A blast's blows on every part in reach are heard as the blast: a knock and a crack for each
	# of them, all at once, was a burst of static over the boom, user.)
	m.report_hit({"kind": "hit", "p": point, "dir": dir, "J": J, "type": type, "char": c, "part": part, "attacker": owner_, "res": res, "killed": was_alive and not c.alive, "blast": extra.has("blast")})
	return res

func _near(p: Vector3, r: float) -> Array:
	var out := []
	for e in m.entities:
		var c = e.f
		if not c.alive:
			continue
		var d: float = c.torso.global_position.distance_to(p)
		if d < r:
			out.append({"c": c, "d": d, "e": e})
	out.sort_custom(func(a, b): return a.d < b.d)
	return out

## A blast: every part of everyone in reach takes a blow on the side turned to it, harder the
## closer it is, and what was right where it went off is blown away.
func blast(p: Vector3, radius := 3.5, power := 24.0, owner_ = null) -> void:
	# The crater it blows out of what it went off against (a thunder pot's, 0.24 m wide); a
	# part farther off loses less, and none half a metre away.
	var rb := 0.06 + 0.006 * power
	for e in m.entities:
		var c = e.f
		if not c.alive:
			continue
		var hits := []
		for part in c.parts:
			if part.severed:
				continue
			var centre: Vector3 = part.global_position
			var to_p := p - centre
			var dc := to_p.length()
			var face := centre + to_p.normalized() * minf(dc, 0.1 * c.S)
			var d := face.distance_to(p)
			if d > radius:
				continue
			hits.append({"part": part, "face": face, "f": pow(1.0 - d / radius, 1.5)})
		hits.sort_custom(func(a, b): return a.f > b.f)
		var first := true
		for h in hits:
			if h.part.severed:
				continue
			var J: float = power * h.f
			# A monster's hide takes the blast hardest where it went off against it.
			if first and c is Beast:
				J *= 1.4
			first = false
			if J < 3.0:
				continue
			_hit(c, h.part, J, "blunt", h.face, (h.face - p).normalized(), owner_, {"hardness": 0.6, "blast": p, "blast_r": rb, "blast_power": power, "blast_radius": radius})
			# The shock goes through the trunk and the skull: what is inside is hurt under the
			# skin, a beast's as a man's, wherever the blast struck him.
			if c.alive and (h.part == c.torso or h.part == c.head) and c.has_method("blast_shock"):
				c.blast_shock(h.part, J)

## Greek fire (or vitriol) breaks like a firebomb: the liquid bursts out mostly the way the pot
## was flying and fans out along whatever it hit, flying as drops on their own momentum. A drop
## that meets a body clings and catches there, and some of it runs on down him; one that meets a
## wall runs down the wall; one that meets the floor (or a table, a crate) skates along it as a
## sheet, wetting the ground as it goes. What is on the ground spreads from wet to dry, thins
## out, and burns (or eats) until its fuel is spent.
const POT_FUEL := 7.0          # what one pot holds
func splash_burning(p: Vector3, dir, n: int, owner_, hit_part, hit_char, kind := "fire", seed_ := -1, visual := false) -> void:
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
		seed_ = int(rng.seed % 1000000)
	var fwd: Vector3 = (dir as Vector3).normalized() if dir is Vector3 and (dir as Vector3).length_squared() > 1e-4 else Vector3.ZERO
	# The face it broke on: a body (away from him), the ground, or a wall.
	var face := Vector3.UP
	if hit_part and is_instance_valid(hit_part):
		face = p - hit_part.global_position
		face = face.normalized() if face.length_squared() > 1e-4 else -fwd
	elif p.y > 0.3 and fwd != Vector3.ZERO:
		var hit := _ray(p - fwd * 0.3, p + fwd * 0.4)
		if not hit.is_empty():
			face = hit.normal
	var speed := 8.0
	# Momentum along the face carries on; into the face it is mostly lost.
	var along := fwd - face * fwd.dot(face)
	for i in n:
		var a := rng.randf() * TAU
		var spread := Vector3(cos(a), 0, sin(a))
		spread = (spread - face * spread.dot(face)).normalized() if absf(face.y) < 0.99 else spread
		var v := along * speed * (0.35 + 0.55 * rng.randf()) + spread * speed * (0.15 + 0.4 * rng.randf()) + face * (0.4 + 1.4 * rng.randf())
		drops.append({"p": p + face * 0.03 + Vector3(rng.randf_range(-0.04, 0.04), 0.0, rng.randf_range(-0.04, 0.04)), "v": v, "fuel": POT_FUEL / n * (0.5 + rng.randf()),
			"owner": owner_, "acid": kind == "acid", "from": hit_char, "age": 0.0, "slide": false, "y": 0.0, "visual": visual, "skip": null})
	if not visual:
		if hit_part and hit_char and hit_char.alive:
			m.add_spot(hit_char, hit_part, kind, 6.0, owner_, p)
		if m.role == "host":
			Net.send_all("splash", {"p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "d": [snappedf(fwd.x, 0.01), snappedf(fwd.y, 0.01), snappedf(fwd.z, 0.01)], "k": kind, "n": n, "s": seed_})
	burst(p, Color(1.0, 0.5, 0.1) if kind == "fire" else Color(0.56, 0.83, 0.23), 24, 2.5, 0.6, 0.04)
	if kind == "fire":
		# The whump of it catching.
		flash(p, Color(1.0, 0.55, 0.2), 7.0, 6.0)
		if m.fx:
			m.fx.burst("blastfire", p + Vector3(0, 0.2, 0), 30, Vector3.UP, 0.8)

## One glob of a breath: burning fuel (or venom) flying from `p` at `v`.
func spit(kind: String, p: Vector3, v: Vector3, owner_, visual := false) -> void:
	if drops.size() > 600:
		return
	drops.append({"p": p, "v": v, "fuel": 0.05, "owner": owner_, "acid": kind == "acid", "from": owner_, "age": 0.0, "slide": false, "y": 0.0, "visual": visual, "skip": null, "glob": true})

## What a splash meets in the world: the ground, walls, crates, and a shield or blade held up.
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_WEAPON)
	q.hit_from_inside = false
	return get_world_3d().direct_space_state.intersect_ray(q)

func _update_drops(dt: float) -> void:
	for d in drops.duplicate():
		d.age += dt
		var from: Vector3 = d.p
		var done := false
		if d.slide:
			# A sheet on a surface: it slows as it wets the ground, leaving fuel along its way.
			var sp: float = Vector3(d.v.x, 0, d.v.z).length()
			d.v *= exp(-3.0 * dt)
			d.p += Vector3(d.v.x, 0, d.v.z) * dt
			d.p.y = d.y + 0.01
			var left: float = d.fuel * minf(1.0, dt * 3.0)
			d.fuel -= left
			_deposit(d, d.p, left)
			# Off the edge of a crate: it falls again.
			if _ray(d.p + Vector3(0, 0.05, 0), d.p - Vector3(0, 0.12, 0)).is_empty() and d.y > 0.05:
				d.slide = false
			if sp < 0.25 or d.fuel < 0.01:
				_deposit(d, d.p, d.fuel)
				done = true
		else:
			d.v.y -= 9.81 * dt
			d.v *= pow(0.85, dt)
			d.p += d.v * dt
			# On someone: it clings there, and part of it runs on down him.
			var body := _drop_on_body(d)
			if not body.is_empty():
				var c = body.c
				var part: VoxelPart = body.part
				if not d.visual:
					m.add_spot(c, part, "acid" if d.acid else "fire", 1.5 + 3.0 * minf(1.0, d.fuel * 4.0), d.owner, d.p)
					if d.get("glob", false):
						# A breath's stream has weight: it shoves what it pours onto.
						part.apply_central_impulse(d.v * 0.04 * float(c.MS))
						if d.owner and d.owner != c:
							c.last_attacker = d.owner
				if randf() < 0.5:
					d.v = part.velocity_at(d.p) * 0.5 + Vector3(0, -0.6, 0)
					d.fuel *= 0.5
					d.skip = part
					d.from = null
				else:
					done = true
			elif d.p.y < 3.0 or d.age > 0.05 or d.get("glob", false):
				# (A breath's globs are checked from the first step: out of a mouth held a hand
				# from a wall, at nine metres a second, they were past it before the check began,
				# and the fire went through the wall.)
				var hit := _ray(from, d.p)
				if not hit.is_empty():
					var nrm: Vector3 = hit.normal
					if nrm.y > 0.6:
						# A floor or the top of something: it lands and runs on along it.
						d.slide = true
						d.y = hit.position.y
						d.p = hit.position
						d.v = (d.v - nrm * d.v.dot(nrm)) * 0.7
						_deposit(d, d.p, d.fuel * 0.25)
						d.fuel *= 0.75
					else:
						# A wall: it splashes on it and runs down it.
						_wall_mark(hit.position, nrm, d.acid)
						d.p = hit.position + nrm * 0.03
						d.v = (d.v - nrm * d.v.dot(nrm)) * 0.15 + Vector3(0, -0.5, 0)
			if not d.slide and d.p.y <= 0.0:
				d.slide = true
				d.y = 0.0
			if d.age > 6.0:
				done = true
		if done:
			drops.erase(d)
	_draw_drops()

func _drop_on_body(d: Dictionary) -> Dictionary:
	for e in m.entities:
		var c = e.f
		if not c.alive or (c == d.from and d.age < 0.3):
			continue
		if c.torso.global_position.distance_squared_to(d.p) > pow(3.2 * float(c.S), 2.0):
			continue
		for part in c.parts:
			if part.severed or part == d.skip:
				continue
			# (Out of reach of the part's box altogether first, by its round: every drop of a
			# dragon's breath set against every part of a beast, a frame, was a hitch of its own.)
			var reach: float = part.half_ext.length() + 0.03
			if part.global_position.distance_squared_to(d.p) > reach * reach:
				continue
			if Social.box_distance(part, d.p) < 0.03:
				return {"c": c, "part": part}
	return {}

# ---------- Liquid on the ground ----------

const CELL := 0.22
const FILM := 0.1          # thinner than this it no longer runs
const MAX_CELLS := 700
var wet := {}              # Vector3i(x, level, z) -> {"k": "fire"|"acid", "f": fuel, "y": height, "owner"}
var _wet_t := 0.0
var _wet_hurt := 0.0
var _wet_send := 0.0
var _wet_mm: MultiMeshInstance3D
var _drop_mm: MultiMeshInstance3D
var _wet_light: OmniLight3D
var _wall_marks := 0
var _wall_fires := 0

static func _key(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), roundi(p.y / 0.4), floori(p.z / CELL))

func _deposit(d: Dictionary, p: Vector3, amount: float) -> void:
	if d.visual or m.role == "guest" or amount <= 0.0:
		return
	add_liquid("acid" if d.acid else "fire", p, amount, d.owner)

func add_liquid(kind: String, p: Vector3, amount: float, owner_ = null) -> void:
	var k := _key(p)
	var c = wet.get(k)
	if c == null:
		if wet.size() >= MAX_CELLS:
			return
		c = {"k": kind, "f": 0.0, "y": p.y, "owner": owner_}
		wet[k] = c
	c.f += amount
	c.k = kind
	if owner_:
		c.owner = owner_

func _update_wet(dt: float) -> void:
	if m.role != "guest":
		_wet_t += dt
		if _wet_t >= 0.1:
			var step := _wet_t
			_wet_t = 0.0
			# It runs from wet to drier ground beside it (walls stop it), thinning out.
			var flow := {}
			for k in wet:
				var c: Dictionary = wet[k]
				if c.f <= FILM:
					continue
				for o in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
					var nk: Vector3i = k + o
					var n = wet.get(nk)
					var nf: float = n.f if n != null else 0.0
					if c.f - nf <= 0.02:
						continue
					if n == null:
						var cp := Vector3((k.x + 0.5) * CELL, c.y + 0.08, (k.z + 0.5) * CELL)
						var np := Vector3((nk.x + 0.5) * CELL, c.y + 0.08, (nk.z + 0.5) * CELL)
						if not _ray(cp, np).is_empty() or _ray(np + Vector3(0, 0.1, 0), np - Vector3(0, 0.25, 0)).is_empty() and c.y > 0.05:
							continue
					var amt: float = (c.f - nf) * 0.06 * minf(1.0, step * 10.0)
					flow[k] = flow.get(k, 0.0) - amt
					flow[nk] = flow.get(nk, 0.0) + amt
					if n == null and not wet.has(nk) and wet.size() < MAX_CELLS:
						wet[nk] = {"k": c.k, "f": 0.0, "y": c.y, "owner": c.owner}
			for k in flow:
				if wet.has(k):
					wet[k].f += flow[k]
			# Fire eats its fuel, faster where it is thick; vitriol soaks away slowly.
			for k in wet.keys():
				var c: Dictionary = wet[k]
				c.f -= step * (0.013 + 0.08 * c.f if c.k == "fire" else 0.0065 + 0.032 * c.f)
				if c.f < 0.012:
					wet.erase(k)
		_wet_hurt -= dt
		if _wet_hurt <= 0.0 and not wet.is_empty():
			_wet_hurt = 0.4
			_wet_burns()
		_wet_send -= dt
		if m.role == "host" and _wet_send <= 0.0 and (not wet.is_empty() or _wet_mm and _wet_mm.multimesh.visible_instance_count > 0):
			_wet_send = 0.35
			var cells := []
			for k in wet:
				var c: Dictionary = wet[k]
				cells.append([k.x, k.y, k.z, roundi(c.y * 100.0), roundi(c.f * 100.0), 0 if c.k == "fire" else 1])
			Net.send_all("wet", {"c": cells.slice(0, MAX_CELLS)}, false)
	_draw_wet(dt)

## What lies in a burning (or corrosive) pool catches: feet and shins of a man standing in it,
## all of a man lying in it.
func _wet_burns() -> void:
	for e in m.entities:
		var c = e.f
		if not c.alive:
			continue
		var lying: bool = c.state != "stand"
		for part in c.parts:
			if part.severed:
				continue
			var pp: Vector3 = part.global_position
			var cell = wet.get(_key(Vector3(pp.x, pp.y - (0.0 if lying else 0.6 * c.S), pp.z)))
			if cell == null:
				cell = wet.get(_key(Vector3(pp.x, 0.0, pp.z)))
			if cell == null or cell.f < 0.04:
				continue
			# (As high as a pool's flames reach, a man's knee: a beast three times a man's size
			# stood in one burning or poisoned to the shoulders, and it never went out, user.)
			if pp.y - cell.y > (0.45 if lying else 0.5) * minf(c.S, 1.3) + 0.15:
				continue
			if randf() < 0.6:
				m.add_spot(c, part, cell.k, 2.0 + 2.0 * minf(1.0, cell.f), cell.owner, Vector3(pp.x, cell.y, pp.z))
		if wet.has(_key(Vector3(c.torso.global_position.x, 0.0, c.torso.global_position.z))) and wet[_key(Vector3(c.torso.global_position.x, 0.0, c.torso.global_position.z))].k == "fire":
			c.blood = maxf(0.0, c.blood - 0.4)

## The guests are told the pools: they draw them, the host burns with them.
func set_wet(cells: Array) -> void:
	wet.clear()
	for r in cells.slice(0, MAX_CELLS):
		if r is Array and r.size() == 6:
			wet[Vector3i(int(r[0]), int(r[1]), int(r[2]))] = {"y": float(r[3]) / 100.0, "f": clampf(float(r[4]) / 100.0, 0.0, 20.0), "k": "fire" if int(r[5]) == 0 else "acid", "owner": null}

func _mm(color_mesh: Mesh, cap: int) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = color_mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 12, 80))
	mm.custom_aabb = mi.custom_aabb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _draw_drops() -> void:
	if headless:
		return
	if _drop_mm == null:
		var sm := SphereMesh.new()
		sm.radius = 0.022
		sm.height = 0.044
		sm.radial_segments = 6
		sm.rings = 3
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mat
		_drop_mm = _mm(sm, 400)
	var mm := _drop_mm.multimesh
	var n := mini(drops.size(), mm.instance_count)
	for i in n:
		var d: Dictionary = drops[i]
		var s := 1.0 if not d.slide else 0.7
		var v: Vector3 = d.v
		var stretch := clampf(v.length() * 0.06, 1.0, 2.6)
		var b := Basis.IDENTITY
		if v.length_squared() > 0.01 and absf(v.normalized().dot(Vector3.UP)) < 0.99:
			b = Basis.looking_at(v.normalized(), Vector3.UP)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(s, s, s * stretch)), d.p))
		mm.set_instance_color(i, Color(0.56, 0.86, 0.22) if d.acid else Color(1.0, 0.62, 0.2))
	mm.visible_instance_count = n

## A blot of liquid: solid in the middle, soft and a little ragged at the rim.
static var _ptex: ImageTexture
static func _puddle_tex() -> ImageTexture:
	if _ptex:
		return _ptex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	# In blocks (16 across), the way the voxel sand is.
	for yy in n:
		for xx in n:
			var x := (xx / 4) * 4 + 2
			var y := (yy / 4) * 4 + 2
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var edge := 0.78 + 0.16 * noise.get_noise_2d(x, y)
			var a := 0.9 if (edge - d) / 0.22 + 0.5 > 0.5 else 0.0
			img.set_pixel(xx, yy, Color(1, 1, 1, a))
	_ptex = ImageTexture.create_from_image(img)
	return _ptex

const FLAMES := 26
var _flame_pool: Array = []
var _smoke: Node3D
var _flame_t := 0.0
func _draw_wet(dt: float) -> void:
	if headless:
		return
	if _wet_mm == null:
		var pm := PlaneMesh.new()
		pm.size = Vector2(CELL * 2.3, CELL * 2.3)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.45
		mat.metallic_specular = 0.35
		mat.albedo_texture = _puddle_tex()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pm.material = mat
		_wet_mm = _mm(pm, MAX_CELLS)
		_wet_light = OmniLight3D.new()
		_wet_light.light_color = Color(1.0, 0.55, 0.2)
		_wet_light.shadow_enabled = false
		add_child(_wet_light)
	var mm := _wet_mm.multimesh
	var i := 0
	var heat := 0.0
	var centre := Vector3.ZERO
	var t := Time.get_ticks_msec() / 1000.0
	var burning := []
	for k in wet:
		if i >= mm.instance_count:
			break
		var c: Dictionary = wet[k]
		var at := Vector3((k.x + 0.5) * CELL, c.y + 0.05 + 0.003 * (i % 3), (k.z + 0.5) * CELL)
		var s := clampf(0.8 + sqrt(c.f) * 0.7, 0.8, 1.5)
		var rot := float((k.x * 73856093) ^ (k.z * 19349663)) * 0.001
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, 1, s)), at))
		var a := clampf(0.4 + c.f * 4.0, 0.4, 0.92)
		if c.k == "fire":
			# Pitch soaked into the sand: dark and glossy, glowing where it burns hot.
			var glow := clampf(c.f * 1.5, 0.0, 0.6) * (0.8 + 0.2 * sin(t * 11.0 + k.x * 1.7 + k.z * 2.3))
			mm.set_instance_color(i, Color(0.1 + 0.6 * glow, 0.045 + 0.2 * glow, 0.02, a))
			heat += c.f
			centre += at * c.f
			burning.append([c.f, at])
		else:
			mm.set_instance_color(i, Color(0.45, 0.85, 0.15, a * 0.85))
		i += 1
	mm.visible_instance_count = i
	_place_flames(burning, dt)
	if heat > 0.6 and m.fx:
		# A big fire smokes: black pitch smoke rising off the middle of it.
		if _smoke == null:
			_smoke = Node3D.new()
			add_child(_smoke)
			m.fx.emitter("pool_smoke", _smoke, 30, 0.6)
		_smoke.visible = true
		_smoke.global_position = centre / heat + Vector3(0, 0.6, 0)
	elif _smoke:
		_smoke.visible = false
	if _wet_light:
		_wet_light.visible = heat > 0.05
		if heat > 0.05:
			_wet_light.global_position = centre / heat + Vector3(0, 1.3, 0)
			_wet_light.light_energy = clampf(heat * 0.25, 0.4, 2.2) * (0.85 + 0.15 * sin(t * 17.0))
			_wet_light.omni_range = clampf(2.5 + sqrt(heat) * 1.5, 2.5, 8.0)

## Flames stand where the pool burns thickest: a few dozen fires moved onto the hottest spots,
## each as tall as the fuel under it.
func _place_flames(burning: Array, dt: float) -> void:
	_flame_t -= dt
	if _flame_t > 0.0 or m.fx == null:
		return
	_flame_t = 0.25
	burning.sort_custom(func(x, y): return x[0] > y[0])
	var chosen := []
	for b in burning:
		if chosen.size() >= FLAMES:
			break
		if chosen.all(func(o): return (o[1] as Vector3).distance_to(b[1]) > 0.42):
			chosen.append(b)
	while _flame_pool.size() < chosen.size():
		var holder := Node3D.new()
		add_child(holder)
		var ps: GPUParticles3D = m.fx.emitter("pool_fire", holder, 20, 0.24)
		if ps == null:
			holder.queue_free()
			break
		# Every flame smokes, a little; the big plume over a large fire is on top of it.
		var sm: GPUParticles3D = m.fx.emitter("fire_smoke", holder, 14, 0.2)
		if sm:
			sm.position = Vector3(0, 0.55, 0)
		_flame_pool.append({"node": holder, "ps": ps, "smoke": sm})
	for j in _flame_pool.size():
		var fl: Dictionary = _flame_pool[j]
		var ps: GPUParticles3D = fl.ps
		if j < chosen.size():
			fl.node.global_position = chosen[j][1]
			ps.emitting = true
			ps.amount_ratio = clampf(0.3 + chosen[j][0] * 1.5, 0.3, 1.0)
			ps.speed_scale = clampf(0.8 + chosen[j][0], 0.8, 1.6)
			if fl.smoke:
				fl.smoke.emitting = true
				fl.smoke.amount_ratio = clampf(0.25 + chosen[j][0] * 2.0, 0.25, 1.0)
		else:
			ps.emitting = false
			if fl.smoke:
				fl.smoke.emitting = false

## A splash on a wall: a scorch (or a green stain) where it hit, and for fire a lick of flame.
func _wall_mark(p: Vector3, n: Vector3, acid: bool) -> void:
	if headless or _wall_marks > 60 or m.fx == null:
		return
	_wall_marks += 1
	var dcl := Decal.new()
	dcl.texture_albedo = m.fx.texture("splat")
	dcl.modulate = Color(0.45, 0.75, 0.2, 0.85) if acid else Color(0.08, 0.06, 0.05, 0.8)
	dcl.size = Vector3(0.35, 0.3, 0.35)
	add_child(dcl)
	var up := n
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	dcl.global_transform = Transform3D(Basis(side, up, side.cross(up)), p)
	var dr := weakref(dcl)   # (weak: the match may be gone before the mark fades)
	var me := weakref(self)
	get_tree().create_timer(20.0, false).timeout.connect(func():
		var d = dr.get_ref()
		if d:
			d.queue_free()
		var t = me.get_ref()
		if t:
			t._wall_marks -= 1)
	if not acid and _wall_fires < 8:
		# A lick of flame on the wall where it struck, burning out in a few seconds.
		var holder := Node3D.new()
		add_child(holder)
		holder.global_position = p + n * 0.06
		m.fx.emitter("fire", holder, 14, 0.12)
		var sm: GPUParticles3D = m.fx.emitter("fire_smoke", holder, 6, 0.1)
		if sm:
			sm.position = Vector3(0, 0.25, 0)
		_wall_fires += 1
		var hr := weakref(holder)
		var me2 := weakref(self)
		get_tree().create_timer(2.0 + randf() * 2.0, false).timeout.connect(func():
			var t = me2.get_ref()
			if t:
				t._wall_fires -= 1
			var h = hr.get_ref()
			if h:
				h.queue_free())

# ---------- What breaks where ----------

## A pot (or an arrow, a dart, a stone) went off at `p`: on `hit_char`'s `hit_part` if it
## struck someone, else on the sand.
## Every pot breaks like a pot, whatever was in it: glazed shards flung off the way it was going
## and bouncing on the sand, a puff of clay dust, a splash of what it held, a crack of clay.
const CONTENTS := {"pot_fire": Color(1.0, 0.5, 0.12), "pot_acid": Color(0.56, 0.86, 0.22), "pot_oil": Color(0.25, 0.22, 0.08), "pot_honey": Color(0.95, 0.66, 0.12), "pot_garum": Color(0.55, 0.4, 0.18), "pot_smoke": Color(0.5, 0.5, 0.52), "pot_bees": Color(0.95, 0.75, 0.15), "pot_mystery": Color(0.85, 0.3, 0.7), "pot_nail": Color(0.55, 0.57, 0.6), "pot_caltrops": Color(0.3, 0.3, 0.3), "pot_chickens": Color(1.0, 0.95, 0.85), "pot_goat": Color(0.9, 0.88, 0.8), "pot_thunder": Color(0.4, 0.3, 0.5)}
## A thing that breaks as a pot does: not a bolt, an arrow, a dart, a discus, a harpoon, a bola, a net or an anvil.
static func is_pot(type: String) -> bool:
	return type.begins_with("pot_") and not ["pot_bolt", "pot_dart", "pot_discus", "pot_harpoon", "pot_bola", "pot_bignet", "pot_anvil"].has(type) and not type.begins_with("pot_arrow")

## What is heard of a pot bursting is the sound of its kind (Sfx.pot: the clay, then what was in it; the thunder pot's
## has the blast in it too), whole, with nothing laid over it: a pot made a clang, a slash or a boom of its own on top.
## A mystery pot's own sound is the chime of the surprise, the pot it turns out to be then bursts as well.
func shatter(p: Vector3, type: String, dir = null) -> void:
	m.pot_sound(type, p, 0.8 if type == "pot_mystery" else 1.0)
	var fx: Fx = m.fx
	if fx == null:
		return
	var glaze := Color.hex(int(Items.TYPES.get(type, {}).get("pot", 0x8a6a4a)) << 8 | 0xff)
	var d: Vector3 = (dir as Vector3) if dir is Vector3 and (dir as Vector3).length_squared() > 1e-4 else Vector3.UP
	var fling := (d.normalized() * Vector3(1, 0, 1) + Vector3(0, 1.2, 0)).normalized()
	fx.burst("debris", p, 28, fling, 1.2, glaze.darkened(0.15))
	fx.burst("debris", p, 14, Vector3.UP, 0.8, Color(0.7, 0.45, 0.3))   # the bare clay inside
	fx.burst("dust", p, 18, Vector3.UP, 0.8, Color(0.72, 0.55, 0.4, 0.5))
	fx.burst("bloodmist", p + Vector3(0, 0.1, 0), 16, fling, 1.0, Color(CONTENTS.get(type, glaze), 0.6))
	if p.y < 0.6:
		fx.mark("splat", Vector3(p.x, 0.01, p.z), 0.6)

## The chickens out of their pot one a frame, where the game brings things in over frames
## (Match.staging): the six made in the step the pot broke were a tenth of a second's stop.
func _chickens_out(chicken: Dictionary, p: Vector3) -> void:
	for i in 6:
		if i > 0:
			await get_tree().process_frame
			if not is_inside_tree() or not is_instance_valid(m) or not m.is_inside_tree():
				return
		var w = m.spawn_loose_weapon(chicken, p + Vector3(randf_range(-0.2, 0.2), 0.4 + i * 0.1, randf_range(-0.2, 0.2)))
		if w:
			w.linear_velocity = Vector3(randf_range(-3.5, 3.5), 4.0 + randf() * 4.0, randf_range(-3.5, 3.5))

## A thunder pot's blast (user: it was too strong): the force at the middle of it, how far the
## blows carry, how near a man must be to be shoved, rung and put down, and how hard. About two
## fifths less than it was (power 44, carrying 3.8 m, shoving 160, ringing 0.55, down inside 2.3 m).
## The Hot Potato's bomb goes off as the pot used to (BOMB_BLAST): that was not what was said.
const THUNDER := {"power": 30.0, "radius": 3.3, "reach": 3.0, "shove": 110.0, "stun": 0.4, "fell": 0.4}
const BOMB_BLAST := {"power": 44.0, "radius": 3.8, "reach": 3.5, "shove": 160.0, "stun": 0.55, "fell": 0.35}

func explode(type: String, p: Vector3, owner_ = null, dir = null, hit_char = null, hit_part = null, power := 1.0, bomb := false) -> void:
	if is_pot(type):
		shatter(p, type, dir)
	match type:
		"pot_thunder":
			flash(p, Color(1.0, 0.8, 0.55), 14.0, 10.0)
			if m.fx:
				m.fx.burst("blastfire", p + Vector3(0, 0.25, 0), 70, Vector3.UP)
				m.fx.burst("dust", p, 140, Vector3.UP, 2.2)
				m.fx.burst("smoke", p + Vector3(0, 0.4, 0), 50, Vector3.UP, 1.5)
				m.fx.burst("sparks", p, 120, Vector3.UP, 2.0)
				m.fx.burst("debris", p, 50, Vector3.UP, 1.6)
				m.fx.mark("scorch", p, 2.6)
			var k: Dictionary = BOMB_BLAST if bomb else THUNDER
			blast(p, k.radius, k.power, owner_)
			for x in _near(p, k.reach):
				var c = x.c
				var f: float = 1.0 - x.d / k.reach
				c.concussion = minf(1.0, c.concussion + k.stun * f)
				var out: Vector3 = c.torso.global_position - p
				out.y = 0.5
				out = out.normalized()
				c.torso.apply_central_impulse(Vector3(out.x * k.shove * f, 60.0 * f, out.z * k.shove * f))
				if f > k.fell and not c.mods.get("unstoppable", false):
					c.fall(1.6, true)
				if owner_:
					c.last_attacker = owner_
			m.feed.emit("BOOM!")
		"pot_nail":
			# The pot bursts into a hail of nails flying out every way, up, down and all round
			# (a few carried on with the pot). Each
			# is a real little dart: it goes in only where it meets a body and stays in it. The
			# man it broke on takes the nails that go his way.
			var fwd: Vector3 = (dir as Vector3).normalized() if dir is Vector3 and (dir as Vector3).length_squared() > 1e-4 else Vector3.ZERO
			var sd := randi()
			nail_burst(p, fwd, sd, owner_, false)
			if m.role == "host":
				Net.send_all("fx", {"k": "nails", "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "d": [snappedf(fwd.x, 0.01), snappedf(fwd.y, 0.01), snappedf(fwd.z, 0.01)], "n": sd}, false)
		"pot_fire":
			# Broken on the ground, most of it is a pool there at once; the rest flies.
			if p.y < 0.35 or hit_char == null:
				for k in 9:
					add_liquid("fire", Vector3(p.x + randf_range(-0.25, 0.25), _floor_y(p), p.z + randf_range(-0.25, 0.25)), 0.25, owner_)
			splash_burning(p, dir, 48, owner_, hit_part if hit_char and hit_char.alive else null, hit_char if hit_char and hit_char.alive else null)
		"pot_acid":
			if p.y < 0.35 or hit_char == null:
				for k in 9:
					add_liquid("acid", Vector3(p.x + randf_range(-0.25, 0.25), _floor_y(p), p.z + randf_range(-0.25, 0.25)), 0.3, owner_)
			splash_burning(p, dir, 48, owner_, hit_part if hit_char and hit_char.alive else null, hit_char if hit_char and hit_char.alive else null, "acid")
		"pot_caltrops":
			# The pot bursts and scatters real caltrops over the sand: each lands with a spike
			# up, and whoever walks over them (anyone) gets one in the foot.
			for i in CALTROPS:
				var a := randf() * TAU
				var out := 1.2 + randf() * 3.4
				m.items.spawn("caltrop", Vector3(p.x + cos(a) * 0.08, maxf(0.2, p.y), p.z + sin(a) * 0.08), Vector3(cos(a) * out, 1.0 + randf() * 2.5, sin(a) * out), owner_)
			m.feed.emit("Caltrops all over the sand. Watch your step.")
		"pot_bees":
			var stung := false
			for x in _near(p, 3.0):
				if x.c == owner_:
					continue
				x.c.bee_timer = 5.0
				if owner_:
					x.c.last_attacker = owner_
				m.feed.emit(Loc.t("%s is covered in bees!") % x.c.display_name)
				stung = true
			# The swarm comes out of the broken hive and goes for the nearest foe of the thrower
			# (anyone but him, if he has no side) within nine metres, a cloud of bees in the air
			# that flies at him and covers him when it gets there. (A pot that broke on the sand
			# short of the man did nothing anyone could see: user.)
			if not stung:
				var my_team = null
				for e in m.entities:
					if e.f == owner_:
						my_team = e.get("team")
				var best = null
				for x in _near(p, 9.0):
					if x.c == owner_ or (my_team != null and x.e.get("team") == my_team):
						continue
					best = x.c
					break
				if best != null:
					var sw := {"pos": p + Vector3(0, 0.4, 0), "target": best, "owner": owner_, "t": 0.0, "node": null}
					if not headless and m.fx:
						var node := Node3D.new()
						m.add_child(node)
						node.global_position = sw.pos
						var em = m.fx.emitter("bees", node, 160, 0.4)
						if em:
							em.local_coords = false
						sw.node = node
					swarms.append(sw)
					m.feed.emit(Loc.t("The hive breaks open: the swarm goes for %s!") % best.display_name)
		"pot_goat":
			# (Brought in over the frames that follow where the game can, Match.bring_in: made
			# in the step its pot broke, the goat stopped the fight for a seventh of a second.)
			m.bring_in([{"kind": "beast", "beast": "goat", "team": 2, "pos": Vector3(p.x, 0.1, p.z), "yaw": 0.0, "harmless": true}])
			m.feed.emit("The crowd laughs. Every beast wants the goat.")
		"pot_bola":
			for x in _near(p, 1.5):
				var c = x.c
				if c == owner_:
					continue
				c.set_net(true, 2.5)
				c.fall(4.0 if c.mods.get("cyclops", false) else 1.6, true)
				if owner_:
					c.last_attacker = owner_
				m.feed.emit(Loc.t("%s's legs are tied up") % c.display_name)
			m.sfx("slap", p)
		"pot_oil":
			add_zone("oil", Vector3(p.x, 0, p.z), 2.6, 14.0, owner_)
		"pot_garum":
			var dropped := 0
			for x in _near(p, 3.0):
				var c = x.c
				if c == owner_ or c.kind == "beast":
					continue
				c.stagger = minf(1.0, c.stagger + 0.5)
				c.concussion = minf(1.0, c.concussion + 0.2)
				for side in ["R", "L"]:
					var w = c.weapons.get(side)
					if w and not w.is_shield:
						c.release(side)
						dropped += 1
				if owner_:
					c.last_attacker = owner_
			m.feed.emit(Loc.t("Rotten fish sauce! %s") % (Loc.t("%d weapons dropped in disgust." if dropped > 1 else "%d weapon dropped in disgust.") % dropped if dropped else Loc.t("The crowd holds its nose.")))
			if owner_:
				m.crowd_add(owner_, 4, "disgusting")
		"pot_honey":
			add_zone("honey", Vector3(p.x, 0, p.z), 2.0, 12.0, owner_)
			# Bees love it: the man it broke on has a swarm on him, the thrower's, and whoever else
			# the honey splashed over a few (bees_on).
			for x in _near(p, 1.6):
				if x.c == owner_:
					continue
				var on_him: bool = x.c == hit_char
				if not on_him and x.d > 1.0:
					continue
				bees_on(x.c, owner_, p, BEES if on_him else BEES_SPLASHED)
				m.feed.emit(Loc.t("%s is dripping honey, and the bees have found him!") % x.c.display_name)
		"pot_smoke":
			# A smoke screen (the sand pot and the smoke pot made one, user; and the cloud looked horrible and nobody could tell what it did): the pot bursts in a billow of pale smoke that
			# fills a ring of the sand for eight seconds. Nobody sees across it: whoever is in it sees to arm's length, and whoever is outside sees nothing of what is inside it (smoke_blocks:
			# the bots lose their marks), and what it does to the one who stands in it shows on his screen (the HUD's haze). It hurts nobody.
			add_zone("smoke", Vector3(p.x, 0, p.z), SMOKE_R, SMOKE_T, owner_)
			if m.fx:
				m.fx.burst("smokescreen", Vector3(p.x, 0.5, p.z), 140, Vector3.UP, 1.5)
				m.fx.burst("dust", Vector3(p.x, 0.1, p.z), 40, Vector3.UP, 1.4)
		"torch":
			# A torch thrown: what it strikes catches fire; on the sand it lies burning a while,
			# and spilled oil it falls in (or beside) goes up in flames.
			m.sfx("whoosh", p, 0.6)
			if m.fx:
				m.fx.burst("sparks", p, 24, Vector3.UP, 1.0)
			if hit_char and hit_char.alive and hit_part:
				m.add_spot(hit_char, hit_part, "fire", TORCH_BURN + 1.5, owner_, p)
			add_zone("fire", Vector3(p.x, 0, p.z), 0.5, TORCH_LIE, owner_)
			var yaw := randf() * TAU
			lay_torch(p, yaw)
			if m.role == "host":
				Net.send_all("fx", {"k": "torch", "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "y": snappedf(yaw, 0.01)})
			for z in zones.duplicate():
				if z.type == "oil" and z.t > 0.0 and Vector2(p.x - z.p.x, p.z - z.p.z).length() < float(z.r) + 0.5:
					ignite_oil(z, owner_)
		"pot_mystery":
			var pick: String = ["pot_thunder", "pot_nail", "pot_goat", "pot_bees", "pot_chickens", "pot_confetti", "pot_grape", "pot_oil"][randi() % 8]
			m.feed.emit(Loc.t({"pot_thunder": "The mystery amphora was... thunder!", "pot_nail": "The mystery amphora was... nails!", "pot_goat": "The mystery amphora was... a goat!", "pot_bees": "The mystery amphora was... bees!", "pot_chickens": "The mystery amphora was... chickens!", "pot_confetti": "The mystery amphora was... confetti!", "pot_grape": "The mystery amphora was... a grape!", "pot_oil": "The mystery amphora was... oil!"}[pick]))
			explode(pick, p, owner_)
		"pot_confetti":
			if m.fx:
				m.fx.burst("confetti", p + Vector3(0, 0.5, 0), 160, Vector3.UP, 1.3)
			m.sfx("cheer", p)
			if owner_:
				m.crowd_add(owner_, 15, "confetti!")
		"pot_grape":
			m.feed.emit("A single grape rolls out. The crowd is silent.")
			if owner_:
				m.crowd_add(owner_, -3, "a grape")
		"pot_chickens":
			var chicken := Data.preset("chicken")
			if m.has_method("staging") and m.staging():
				_chickens_out(chicken, p)
			else:
				for i in 6:
					var w = m.spawn_loose_weapon(chicken, p + Vector3(randf_range(-0.2, 0.2), 0.4 + i * 0.1, randf_range(-0.2, 0.2)))
					if w:
						w.linear_velocity = Vector3(randf_range(-3.5, 3.5), 4.0 + randf() * 4.0, randf_range(-3.5, 3.5))
			m.feed.emit("CHICKENS EVERYWHERE!")
			if owner_:
				m.crowd_add(owner_, 10, "chickens")
		"pot_harpoon":
			var hv = hit_char if hit_char and hit_char != owner_ else null
			if hv == null:
				for x in _near(p, 1.2):
					if x.c != owner_:
						hv = x.c
						break
			if hv == null:
				return
			var hdir: Vector3 = (p - owner_.torso.global_position).normalized() if owner_ else Vector3(0, 0, 1)
			_hit(hv, hv.torso, 14.0 * arm_blow(owner_), "point", hv.torso.global_position, hdir, owner_)
			hv.torso.bleed += 1.5
			if owner_:
				var pull: Vector3 = owner_.torso.global_position - hv.torso.global_position
				pull.y = 0.4
				hv.torso.apply_central_impulse(pull.normalized() * 260.0 * hv.S * hv.S)
				if hv.state == "stand":
					hv.fall(1.2)
				m.feed.emit(Loc.t("%s reeled in %s!") % [owner_.display_name, hv.display_name])
				m.crowd_add(owner_, 8, "catch of the day")
		"pot_bolt", "pot_arrow", "pot_arrow_fire", "pot_arrow_poison", "pot_arrow_ice", "pot_arrow_blast", "pot_arrow_pierce", "pot_arrow_barb", "pot_dart", "nail":
			_dart(type, p, owner_, dir, hit_char, hit_part, power)
		"rock":
			if hit_char and hit_part:
				_hit(hit_char, hit_part, 9.0 * arm_blow(owner_), "blunt", p, dir if dir != null else Vector3.DOWN, owner_, {"hardness": 0.7})
		"boulder":
			# A giant's rock (Polyphemus's, at a man who keeps out of his reach): a heavy blow, and a man on his feet is
			# knocked down by it as often as not.
			if hit_char and hit_part:
				_hit(hit_char, hit_part, BOULDER_J * arm_blow(owner_), "blunt", p, dir if dir != null else Vector3.DOWN, owner_, {"hardness": 0.8})
				if hit_char.state == "stand" and float(hit_char.get("S")) < 1.5 and randf() < BOULDER_FELL:
					hit_char.fall(1.2)

## The hail of a nail pot: every nail a real little iron body (user: the nail is a physical
## body, flying through the air), let go from all round the burst, every way, up, down and all
## round (a few carried on the way the pot was going), each at its own speed. It flies point
## first under its own weight; a shield or a blade in its way knocks it aside; where its line
## meets a body it goes in (_dart: a hole, blood, it stays); the ones that meet nobody strike the
## sand, skip and lie there. `sd` seeds the burst so a guest sees the same hail (`visual`: his
## nails only show, the host's do the harm).
func nail_burst(p: Vector3, fwd: Vector3, sd: int, owner_, visual: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in NAILS:
		var a := rng.randf() * TAU
		var y := -0.55 + rng.randf() * 1.45
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if fwd != Vector3.ZERO and rng.randf() < 0.2:
			d = (d * 0.55 + fwd).normalized()   # carried on the way the pot was going
		# From all round the burst, each a little way out along its own line (let go from one
		# spot, a hundred of them went into the one voxel the pot broke on in a clump).
		var from := Vector3(p.x, maxf(0.15, p.y), p.z) - fwd * 0.06 + d * (0.12 + rng.randf() * 0.22) + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.08, 0.12), rng.randf_range(-0.12, 0.12))
		from.y = maxf(0.08, from.y)
		var b := _nail_body(from, d * (16.0 + rng.randf() * 20.0))
		if b == null:
			return
		# In flight it is in nobody's way but a shield's, a blade's and the ground's: its hits on
		# bodies are found along its line each step (below), not by bouncing off them.
		b.collision_layer = 0
		b.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_WEAPON
		flying_nails.append({"b": b, "owner": owner_, "prev": Vector3(p.x, maxf(0.15, p.y), p.z), "age": 0.0, "visual": visual})

const LOOSE_NAILS := 48
var loose_nails: Array = []
var flying_nails: Array = []
static var _nail_pm: PhysicsMaterial = null
static var _nail_shape: BoxShape3D = null

func _nail_body(at: Vector3, vel: Vector3) -> RigidBody3D:
	if not m.is_inside_tree():
		return null
	var b := RigidBody3D.new()
	b.mass = 0.02
	b.continuous_cd = true
	# (One shape and one way of bouncing for every nail: a pot's hundred and twenty each had
	# their own made in the step it broke.)
	if _nail_pm == null:
		_nail_pm = PhysicsMaterial.new()
		_nail_pm.bounce = 0.35
		_nail_pm.friction = 0.7
		_nail_shape = BoxShape3D.new()
		_nail_shape.size = Vector3(0.014, 0.014, 0.09)
	b.physics_material_override = _nail_pm
	var cs := CollisionShape3D.new()
	cs.shape = _nail_shape
	b.add_child(cs)
	if not m.headless:
		b.add_child(Items.visual("nail"))
	m.add_child(b)
	var d := vel.normalized() if vel.length_squared() > 1e-6 else Vector3.DOWN
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	b.global_transform = Transform3D(Basis.looking_at(-d, up), at)
	b.linear_velocity = vel
	return b

## Down on the sand, its flight over: it lies there a while among the others (walked over, not
## tripped on), at most LOOSE_NAILS of them, the oldest going first.
func _lay_nail(b: RigidBody3D) -> void:
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
	while loose_nails.size() >= LOOSE_NAILS:
		var old = loose_nails.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	loose_nails.append(b)
	var wb := weakref(b)
	m.get_tree().create_timer(4.0).timeout.connect(func():
		var n = wb.get_ref()
		if n:
			n.freeze = true)
	m.get_tree().create_timer(25.0).timeout.connect(func():
		var n = wb.get_ref()
		if n:
			loose_nails.erase(n)
			n.queue_free())

## Each step of each nail in the air: along the line it flew this step, the first body it met it
## goes into; it flies point first; slowed to a roll on the sand, it lies down (not at the top
## of its arc, where it hung in the air).
func _nails_tick(dt: float) -> void:
	if flying_nails.is_empty():
		return
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state if m.is_inside_tree() else null
	for n in flying_nails.duplicate():
		var b = n.b
		if not is_instance_valid(b):
			flying_nails.erase(n)
			continue
		n.age += dt
		var now: Vector3 = b.global_position
		var v: Vector3 = b.linear_velocity
		if space and v.length() > 2.0:
			# Whoever is in its line takes it (user): friend or foe, the one who threw the pot too
			# when it bursts by him; the living hurt by it, the dead stuck with it all the same.
			var q := PhysicsRayQueryParameters3D.create(n.prev, now + v.normalized() * 0.045, VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE)
			var h: Dictionary = space.intersect_ray(q)
			if h and h.collider is VoxelPart:
				var part: VoxelPart = h.collider
				var c = part.fighter
				if not n.visual and not part.severed and c is Fighter and c.alive:
					_dart("nail", h.position, n.owner, v.normalized(), c, part)
				else:
					part.stick("nail", h.position, v.normalized())
				flying_nails.erase(n)
				b.queue_free()
				continue
			# Point first, as a nail thrown flies.
			var d := v.normalized()
			var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
			b.global_transform = Transform3D(Basis.looking_at(-d, up), now)
			b.angular_velocity = Vector3.ZERO
		elif (v.length() < 1.2 and now.y < 0.35) or n.age > 6.0 or now.y < -0.5:
			flying_nails.erase(n)
			if now.y < -0.5 or m.headless:
				b.queue_free()
			else:
				_lay_nail(b)
			continue
		n.prev = now

## Nails in a body whose wounds are still to be dealt: [char, part, entry (part's frame),
## direction (part's frame), thrower].
var nail_hits_due: Array = []
const NAIL_HITS_A_STEP := 1

func _nail_hits_tick() -> void:
	var n := 0
	while not nail_hits_due.is_empty() and n < NAIL_HITS_A_STEP:
		var q: Array = nail_hits_due.pop_front()
		var c = q[0]
		var part = q[1]
		if not is_instance_valid(c) or not is_instance_valid(part) or part.severed or not c.alive:
			continue
		n += 1
		var gt: Transform3D = part.global_transform
		var entry: Vector3 = gt * (q[2] as Vector3)
		var hd: Vector3 = (gt.basis.orthonormalized() * (q[3] as Vector3)).normalized()
		var owner_ = q[4] if is_instance_valid(q[4]) else null
		var was: int = part.alive_count
		var res: Dictionary = c.apply_hit(part, {"impulse": 3.6, "type": "point", "hardness": 1.0, "sharpness": 1.0, "point": entry + hd * 0.01, "dir": hd, "axis": hd, "wsz": 0.5 / maxf(1.0, c.S), "weapon": true})
		if owner_ and owner_ != c:
			c.last_attacker = owner_
		# (Heard as the hail it is: a stab's sound for each of ten at once was a din.)
		m.report_hit({"kind": "hit", "p": entry, "dir": hd, "J": 3.6, "type": "point", "char": c, "part": part, "attacker": owner_ if owner_ != c else null, "res": res, "killed": not c.alive, "blast": true})
		part.bleed += 0.2 / maxf(1.0, c.S)
		if part.alive_count == was:
			part.wound(q[2], 0.02 * c.S, "blood")
		part.apply_impulse(hd * 0.9, entry - part.global_position)

var _arrow_pierced := false   # the arrow in `_dart` stays in the man it has gone through (a bodkin)
func _dart(type: String, p: Vector3, owner_, dir, hit_char, hit_part, power := 1.0) -> void:
	# A nail only wounds what it actually met: one that reaches the sand lies there, a thing
	# of iron on the sand (it bounces, rolls and stays), not gone.
	if type == "nail" and (hit_char == null or hit_part == null):
		return
	if type == "pot_arrow_fire":
		add_zone("fire", Vector3(p.x, 0.0, p.z), 0.8, 3.0, owner_)
	if type == "pot_arrow_blast":
		# Bursts where it lands, on a man or on the sand: a small blast, a third of a thunder pot's.
		m.sfx("boom", p, 0.55)
		flash(p, Color(1.0, 0.72, 0.4), 6.0, 5.0)
		if m.fx:
			m.fx.burst("blastfire", p + Vector3(0, 0.15, 0), 24, Vector3.UP, 0.7)
			m.fx.burst("sparks", p, 30, Vector3.UP, 1.2)
			m.fx.burst("smoke", p + Vector3(0, 0.3, 0), 12, Vector3.UP, 0.9)
		blast(p, float(BLAST_ARROW.radius), float(BLAST_ARROW.power), owner_)
	# (A nail goes into whoever it met, the thrower too; the rest find the one they struck.)
	var c = hit_char if hit_char and hit_char.alive and (hit_char != owner_ or type == "nail") else null
	if c == null:
		for x in _near(p, 0.9 if type == "pot_dart" else 1.0):
			if x.c != owner_:
				c = x.c
				break
	if c == null:
		return
	var part: VoxelPart = hit_part if hit_part and c.parts.has(hit_part) and not hit_part.severed else null
	if part == null:
		var bd := INF
		for q in c.parts:
			if q.severed:
				continue
			var d: float = q.global_position.distance_to(p)
			if d < bd:
				bd = d
				part = q
	if part == null:
		return
	var hdir: Vector3 = dir if dir != null else ((p - owner_.torso.global_position).normalized() if owner_ else Vector3(0, 0, 1))
	var was_alive: bool = c.alive
	var arrow := type.begins_with("pot_arrow")
	# (It was stopped by the part's collider, a body voxel off a beast's flesh at most: it strikes where the line it came by meets the flesh, as a thrown weapon does, Combat._blow.)
	if (arrow or type == "pot_bolt") and c is Beast:
		var on: Vector2 = part.line_in(p, hdir.normalized(), VoxelPart.BURY_REACH * float(c.S))
		if on.x != INF and on.x > 0.5 * part.vf * part.part_scale:
			p += hdir.normalized() * on.x
	var headshot: bool = part == c.head and (arrow or type == "pot_bolt")
	# An arrow strikes as hard as the bow was drawn (a half draw stings, a full one goes deep);
	# a crossbow's bolt always has the whole of the prod behind it.
	if type == "nail":
		# A nail is iron driven in at forty metres a second (user: the nails did next to nothing,
		# no holes where they went in, no bleeding): it punches a hole of its own through the
		# skin and into the flesh along its line, where it went in, the wound bleeds, the limb is
		# knocked by it, and it stays in. Out of one burst the first fourteen in a body each do all
		# of that; the rest go in and stay (a dragon catches half the hail, and every one of a
		# hundred at full weight bled it dry in seconds and stalled the game).
		var now := int(VoxelPart.clock() * 1000.0)
		var nh: Array = c.get_meta("nail_hits", [0, 0])
		if now - int(nh[0]) > 1500:
			nh = [now, 0]
		nh[1] = int(nh[1]) + 1
		c.set_meta("nail_hits", nh)
		var hd: Vector3 = hdir.normalized() if hdir.length_squared() > 1e-6 else Vector3.DOWN
		# Where it went in: back along its line to the skin.
		var gt: Transform3D = part.global_transform
		var lp: Vector3 = gt.affine_inverse() * p
		var ld: Vector3 = (gt.basis.orthonormalized().inverse() * hd).normalized()
		var back := 0.3
		for k in 3:
			var v := -ld[k]
			if absf(v) > 1e-4:
				back = minf(back, maxf(0.0, ((part.half_ext[k] if v > 0.0 else -part.half_ext[k]) - lp[k]) / v))
		var entry: Vector3 = gt * (lp - ld * back)
		if int(nh[1]) <= 14:
			# Its wound is dealt over the next steps, NAIL_HITS_A_STEP a step (where it went in,
			# in the part's own frame): a dozen wounds dealt in the one step the hail landed in
			# took a fifth of a second of it (user: a hitch every time a nail pot hits).
			nail_hits_due.append([c, part, lp - ld * back, ld, owner_])
		part.stick("nail", entry + hd * 0.03, hd)
		return
	var J := (17.0 if type == "pot_bolt" else ((3.0 + 13.0 * clampf(power, 0.0, 1.6)) * arrow_blow(owner_) if arrow else 10.0 * arm_blow(owner_))) * ((1.2 if c.S >= 1.5 else 1.8) if headshot else 1.0)
	# (A bodkin's head is narrow and hard: it goes in a little deeper, through his armour, and through him.)
	var through_res: Dictionary = _hit(c, part, J, "point", p, hdir, owner_, {"hardness": 1.0, "sharpness": 1.0, "through": true, "pierce_armor": true} if type == "pot_arrow_pierce" else {})
	if headshot:
		c.concussion = minf(1.0, c.concussion + (0.2 if c.S >= 1.5 else 0.5))
		var down_now: bool = was_alive and not c.alive
		if owner_:
			m.feed.emit(Loc.t("HEADSHOT! %s puts one in %s's head. Down and out." if down_now else "HEADSHOT! %s puts one in %s's head") % [owner_.display_name, c.display_name])
		else:
			m.feed.emit(Loc.t("HEADSHOT! Right in %s's head. Down and out." if down_now else "HEADSHOT! Right in %s's head") % c.display_name)
	if type == "pot_bolt":
		part.bleed += 1.0
		part.stick("pot_bolt", p, hdir)
	if arrow:
		part.bleed += (0.5 + 1.0 * clampf(power, 0.0, 1.6)) / maxf(1.0, c.S * 0.6)
		# (A bodkin stays in him through and through if its channel went out of his far side: its point stands out of it.)
		# (As deep as it was driven: a full draw as it always went in, a quarter draw less than half as far, VoxelPart.stick.)
		part.stick(type, p, hdir, _arrow_pierced and bool(through_res.get("through", false)), 0.25 + 0.75 * clampf(power, 0.0, 1.0))
	if type == "pot_arrow_barb":
		part.bleed += 2.0   # (barbs that hold in the flesh: it bleeds on)
	if type == "pot_arrow_fire":
		m.add_spot(c, part, "fire", 4.0, owner_, p)
	if type == "pot_arrow_poison":
		part.bleed += 2.0
		c.slow(3.0, 0.7)
		m.add_spot(c, part, "acid", 5.0, owner_, p)
	if type == "pot_arrow_ice":
		c.slow(4.0, 0.45)
		burst(p, Color(0.66, 0.91, 1.0), 12, 1.5, 0.6, 0.03)

## What an item event means: a splat (it broke, or struck someone), food eaten, a banana
## slipped on, a cheese wheel bowling a man over.
func on_item(ev: Dictionary) -> void:
	var c = ev.get("char")
	var it: Dictionary = ev.item
	var owner_ = it.get("owner")
	match ev.kind:
		"strike":
			# A heavy thing's blow is its momentum: 30 kg of iron at a walking throw's speed
			# crushes what it lands on and puts a man down.
			var part: VoxelPart = ev.part
			var spd: float = ev.speed
			var J := minf(95.0, float(ev.mass) * spd * 0.42 * arm_blow(owner_))
			m.sfx("thud", ev.p, 1.0)
			burst(ev.p, Color(0.6, 0.5, 0.4), 14, 2.0)
			if part and c and c.alive:
				burst(ev.p, Color(0.75, 0.05, 0.05), 24, 3.5)   # (the blood and the flesh it throws up)
				# It crushes what it lands on: thirty kilos of iron, flesh and bone pulped over the width of the anvil itself (a hammer's blow
				# was a dent a hand wide, and a man hit by an anvil lost a few dozen voxels of a limb and stood up: user), and the wound bleeds.
				var crush := minf(ANVIL_CRUSH_MAX, 0.08 + J * 0.0036) * sqrt(float(c.S))
				_hit(c, part, J, "blunt", ev.p, ev.dir, owner_, {"hardness": 1.0, "crush": crush, "heavy": clampf(J / 60.0, 0.0, 1.0), "mangle": true})
				if not part.severed:
					part.bleed += J * ANVIL_BLEED
				var push: Vector3 = (ev.dir as Vector3) * float(ev.mass) * spd * 0.35
				c.torso.apply_central_impulse(Vector3(push.x, maxf(0.0, push.y), push.z))
				if c.state == "stand" and J > 25.0 and not c.mods.get("unstoppable", false):
					c.fall(2.0)
				m.feed.emit(Loc.t("An anvil hits %s. Classic.") % c.display_name)
				if owner_ and owner_ != c:
					m.crowd_add(owner_, 10, "anvil")
		"discus":
			# A hard plate at speed on the part it met: a blunt blow by its speed, and a ricochet (it had struck the wall, the sand or another man before) pays the crowd.
			m.sfx("clang", ev.p, 0.7)
			burst(ev.p, Color(0.9, 0.85, 0.5), 6, 2.0)
			var dpart: VoxelPart = ev.part
			if dpart and c and c.alive:
				var dj := clampf(5.0 + float(ev.speed) * 1.05, 8.0, 30.0) * arm_blow(owner_)
				_hit(c, dpart, dj, "blunt", ev.p, ev.dir, owner_, {"hardness": 0.85})
				if c == owner_:
					m.feed.emit(Loc.t("%s got hit by their own discus") % c.display_name)
				elif owner_ and bool(ev.get("ricochet", false)):
					m.crowd_add(owner_, 6, "ricochet")
		"net":
			# A net has come down over him and holds (Items, NetSim): he is slow as a man in rope, a quarter of his pace, until he is out of it, and the net hangs on him till then.
			if c and c.alive:
				c.set_net(true, NET_HOLD.get(String(ev.type), 3.0), false)
				if owner_ and owner_ != c:
					c.last_attacker = owner_
				m.sfx("slap", ev.p, 0.6)
				m.feed.emit(Loc.t("%s is caught in a net") % c.display_name)
		"bounce":
			m.sfx("clang", ev.p, 0.4)
		"land":
			m.sfx("thud", ev.p, minf(1.0, float(ev.speed) / 8.0))
			if m.fx:
				m.fx.burst("dust", ev.p, 16, Vector3.UP, 0.8)
				m.fx.mark("crater", ev.p, 0.5)
		"splat":
			if ev.type == "tomato":
				if c:
					m.feed.emit(Loc.t("SPLAT! A tomato hits %s") % c.display_name)
					m.crowd_add(c, -2, "tomato")
				burst(ev.p, Color(0.82, 0.16, 0.11), 10, 1.5, 0.5, 0.03)
			else:
				_arrow_pierced = bool(ev.get("pierced", false))
				explode(ev.type, ev.p, owner_, ev.get("dir"), c, ev.get("part"), float(it.get("power", 1.0)))
				_arrow_pierced = false
		"eat":
			match ev.type:
				"bread":
					c.blood = minf(100.0, c.blood + 30.0)
					m.feed.emit(Loc.t("%s eats the bread") % c.display_name)
				"wine":
					c.drink_wine()
					m.feed.emit(Loc.t("%s downs the wine") % c.display_name)
				"coin":
					m.feed.emit(Loc.t("%s pockets a gold coin") % c.display_name)
					m.on_coin(c)
		"caltrop":
			var part: VoxelPart = ev.part
			var foot: bool = part.def.get("leg", false) and c.state == "stand"
			var Jc := 7.0 * sqrt(float(c.S)) if foot else 4.0
			var was: bool = c.alive
			var res: Dictionary = c.apply_hit(part, {"impulse": Jc, "type": "point", "hardness": 0.95, "sharpness": 1.0, "point": ev.p, "dir": Vector3.UP, "axis": Vector3.UP})
			part.bleed += 0.8
			if not headless:
				part.stick("caltrop", ev.p, Vector3.UP)
			if foot:
				# He snatches the foot up and hops: slower for a while, the leg buckling under him.
				c.slow(2.5, 0.5)
				part.flinch_t = maxf(part.flinch_t, 0.8)
				c.stagger = minf(1.0, c.stagger + 0.35 / float(c.S))
				m.feed.emit(Loc.t("%s steps on a caltrop!") % c.display_name)
				m.crowd_add(c, -2, "caltrop")
			if owner_ and owner_ != c:
				c.last_attacker = owner_
			m.report_hit({"kind": "hit", "p": ev.p, "dir": Vector3.UP, "J": Jc, "type": "point", "char": c, "part": part, "attacker": owner_, "res": res, "killed": was and not c.alive})
		"slip":
			c.slip(1.6)
			if c is Fighter and not (c is Beast):
				c.torso.apply_central_impulse(Vector3(0, 30.0, 0))
			m.feed.emit(Loc.t("%s slipped on a banana peel!") % c.display_name)
			m.crowd_add(c, -3, "banana")
			m.sfx("whoosh", ev.p)
		"ram":
			# The wheel takes his feet from under him: his shins knocked on the way it rolls, his
			# trunk carried on the way he was going, so he goes down over it (face first, running
			# onto it), not down where he stood with his run sliding him along the sand.
			var iv: Vector3 = (ev.item as Dictionary).get("vel", Vector3.ZERO) if ev.get("item") is Dictionary else Vector3.ZERO
			var roll := Vector3(iv.x, 0.0, iv.z)
			c.fall(1.4, true)
			if roll.length() > 0.1:
				var sweep := roll.normalized() * clampf(roll.length(), 3.0, 8.0)
				for n in ["shinL", "shinR", "thighL", "thighR"]:
					var lp = c.by_name.get(n)
					if lp and not lp.severed:
						var k := 1.0 if String(n).begins_with("shin") else 0.45
						lp.apply_central_impulse((sweep * k + Vector3(0, 1.6 * k, 0)) * lp.mass)
				# The run goes into the fall: he pitches over it rather than skating on.
				var tv: Vector3 = c.torso.linear_velocity
				c.torso.linear_velocity = Vector3(tv.x * 0.75, maxf(tv.y, 0.6), tv.z * 0.75)
			m.feed.emit(Loc.t("%s is bowled over by a cheese wheel") % c.display_name)
			if owner_:
				m.crowd_add(owner_, 6, "cheese")

# ---------- Zones ----------

func add_zone(type: String, p: Vector3, r: float, t: float, owner_ = null) -> Dictionary:
	var z := {"id": next_zone, "type": type, "p": p, "r": r, "t": t, "owner": owner_, "tick": 0.0, "node": null}
	next_zone += 1
	if not headless:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ZONE_COLORS.get(type, Color.WHITE)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if type == "fire" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		if type == "smoke":
			mat.albedo_color = Color(0.72, 0.71, 0.68, 0.22)   # (only the ring of sand it covers: the cloud is the smoke)
		cm.material = mat
		if type == "fire" or type == "acid" or type == "oil" or type == "honey":
			cm.material = _zone_material(type, r)
			# Room for the splash's lobes and droplets (the shader draws the shape inside).
			cm.top_radius = r * 1.7
			cm.bottom_radius = r * 1.7
		mi.mesh = cm
		add_child(mi)
		mi.global_position = Vector3(p.x, 0.02, p.z)
		z.node = mi
	zones.append(z)
	if m.fx and (type == "fire" or type == "acid"):
		m.fx.mark("scorch" if type == "fire" else "acid", p, r * 2.2)
	if m.fx and type == "fire" and r >= 0.5 and t > 2.0 and z.node:
		var fl: GPUParticles3D = m.fx.emitter("fire", z.node, int(clampf(r * 40.0, 12.0, 80.0)), r * 0.8)
		if fl:
			fl.emitting = true
	if m.fx and type == "fire" and t > 1.0 and z.node:
		# Smoke off it, as much as the fire is big.
		var sm: GPUParticles3D = m.fx.emitter("fire_smoke", z.node, int(clampf(r * 26.0, 8.0, 40.0)), r * 0.6)
		if sm:
			sm.position = Vector3(0, 0.4, 0)
	if m.fx and type == "smoke" and z.node:
		# The cloud itself: big soft puffs of pale smoke rolling up out of the ring, and the grains of sand it lifts turning in it.
		var em: GPUParticles3D = m.fx.emitter("smokescreen", z.node, int(clampf(r * 34.0, 60.0, 160.0)), r * 0.8)
		if em:
			var spm := em.process_material as ParticleProcessMaterial
			spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			spm.emission_box_extents = Vector3(r * 0.7, 0.6, r * 0.7)
			em.position = Vector3(0, 0.8, 0)
			em.visibility_aabb = AABB(Vector3(-r - 2.0, -1.0, -r - 2.0), Vector3(2.0 * r + 4.0, 6.0, 2.0 * r + 4.0))
			em.emitting = true
			z.em = em
		var sc: GPUParticles3D = m.fx.emitter("sandcloud", z.node, int(clampf(r * 28.0, 40.0, 100.0)), r * 0.85)
		if sc:
			var spm2 := sc.process_material as ParticleProcessMaterial
			spm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			spm2.emission_box_extents = Vector3(r * 0.8, 0.75, r * 0.8)
			sc.position = Vector3(0, 0.8, 0)
			sc.emitting = true
	if m.fx and type == "acid" and z.node:
		var pz: GPUParticles3D = m.fx.emitter("poison", z.node, int(clampf(r * 30.0, 8.0, 60.0)), r * 0.8)
		if pz:
			pz.emitting = true
	if m.role == "host":
		Net.send_all("zone", {"type": type, "p": [p.x, p.y, p.z], "r": r, "t": t})
	return z

## Weapons near the ground in a fire or acid pool, held or loose, burn or fume; so do items
## lying in one (food and cloth flare and smoke, metal glows). Drawing only.
func _show_burning() -> void:
	var ws: Array = m.combat.loose_weapons.duplicate() if m.combat else []
	for e in m.entities:
		if e.f and e.f.get("weapons") is Dictionary:
			for side in e.f.weapons:
				if e.f.weapons[side]:
					ws.append(e.f.weapons[side])
	for w in ws:
		if not is_instance_valid(w) or w.is_hazard:
			continue
		var p: Vector3 = w.global_position
		var low := p.y < 0.7
		w.set_burn(low and inside("fire", p), low and inside("acid", p))
	_burn_items()

## Items (m.items) lying in fire or acid: each gets its flames or fumes once.
func _burn_items() -> void:
	if m.items == null:
		return
	for it in m.items.list:
		var n = it.get("node")
		if n == null or not is_instance_valid(n) or n.has_meta("burning") or it.has("net"):
			continue
		var p: Vector3 = it.p
		if p.y > 0.5:
			continue
		var fire := inside("fire", p)
		var acid := inside("acid", p)
		if not fire and not acid:
			continue
		var metal: bool = str(it.type) in ["coin", "rock", "boulder", "nail", "caltrop", "pot_anvil", "pot_discus"]
		var e := BurnFx.make(n, "metal" if metal else "cloth", fire, 0.5)
		if e:
			n.set_meta("burning", true)

## A burning or poisoned patch drawn on the sand's voxel grid (shaders/zone.gdshader).
static func _zone_material(type: String, r: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/zone.gdshader")
	sm.set_shader_parameter("radius", r)
	if type == "fire":
		sm.set_shader_parameter("color_a", Color(1.0, 0.72, 0.25, 0.9))
		sm.set_shader_parameter("color_b", Color(0.45, 0.07, 0.02, 0.75))
		sm.set_shader_parameter("glow", 2.2)
		sm.set_shader_parameter("speed", 6.0)
	elif type == "oil":
		sm.set_shader_parameter("color_a", Color(0.22, 0.26, 0.12, 0.9))
		sm.set_shader_parameter("color_b", Color(0.06, 0.07, 0.03, 0.85))
		sm.set_shader_parameter("glow", 0.15)
		sm.set_shader_parameter("speed", 0.6)
	elif type == "honey":
		sm.set_shader_parameter("color_a", Color(1.0, 0.75, 0.25, 0.92))
		sm.set_shader_parameter("color_b", Color(0.75, 0.42, 0.06, 0.85))
		sm.set_shader_parameter("glow", 0.35)
		sm.set_shader_parameter("speed", 0.4)
	else:
		sm.set_shader_parameter("color_a", Color(0.62, 0.95, 0.25, 0.85))
		sm.set_shader_parameter("color_b", Color(0.16, 0.36, 0.06, 0.7))
		sm.set_shader_parameter("glow", 0.9)
		sm.set_shader_parameter("speed", 2.0)
	return sm

func inside(type: String, pos: Vector3) -> bool:
	for z in zones:
		if z.type == type and Vector2(pos.x - z.p.x, pos.z - z.p.z).length() < z.r:
			return true
	return false

## Whether smoke stands between two men so that they cannot see each other: nearer than arm's length (SMOKE_SIGHT) they can, whatever is round them; farther off, not if either is in a
## cloud of smoke (whoever is in it sees only to arm's length, and from outside nobody sees into it), nor if the line between them passes through a good part of one. `a`, `b`: their trunks.
func smoke_blocks(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < SMOKE_SIGHT:
		return false
	for z in zones:
		if z.type != "smoke" or float(z.t) <= 0.0:
			continue
		var in_a: bool = Vector2(a.x - z.p.x, a.z - z.p.z).length() < float(z.r) and a.y < SMOKE_H
		var in_b: bool = Vector2(b.x - z.p.x, b.z - z.p.z).length() < float(z.r) and b.y < SMOKE_H
		if in_a or in_b:
			return true
		var through := 0
		for i in 9:
			var q: Vector3 = a.lerp(b, float(i) / 8.0)
			if Vector2(q.x - z.p.x, q.z - z.p.z).length() < z.r and q.y < SMOKE_H:
				through += 1
		if through >= 3:
			return true
	return false

func has_smoke() -> bool:
	for z in zones:
		if z.type == "smoke":
			return true
	return false

## How deep in smoke a point is, 0 (outside) to 1 (well inside, the cloud at its fullest): what the screen of the man standing there shows.
func smoke_depth(p: Vector3) -> float:
	var best := 0.0
	for z in zones:
		if z.type != "smoke":
			continue
		var d := Vector2(p.x - z.p.x, p.z - z.p.z).length()
		var k := clampf((float(z.r) - d) / (0.45 * float(z.r)), 0.0, 1.0) * clampf(float(z.t) / 2.0, 0.0, 1.0)
		best = maxf(best, k)
	return best

# ---------- A honey pot's bees ----------

## A honey pot that breaks on a man brings the bees down on him (user: the honey pot did nothing;
## it must bring bees that fight for the one who threw it, sting the man it hit and harm him, that
## he can kill and that can kill him). Each bee flies round his head and now and then dives at a
## part of him and stings it: the game's own point hit where it lands (armour turns it), and a
## sting that goes in is a little venom in the blood. A blade, a fist or a foot going fast through
## a bee kills it (anyone's); they leave him when he dies, or tire after BEE_LIFE.
const BEES := 14
const BEES_SPLASHED := 5
const BEE_LIFE := 25.0
const BEE_SPEED := 5.0
const BEE_STING_J := 4.0
const BEE_VENOM := 0.35      # blood a sting that goes in costs (of 100)
const BEE_SIZE := 0.045
const BEE_CAP := 64

func bees_on(c, owner_, at: Vector3, n := BEES) -> void:
	if c == null or not is_instance_valid(c) or not c.alive or m.role == "guest":
		return
	var bees := []
	for i in n:
		var a := randf() * TAU
		bees.append({"p": at + Vector3(cos(a) * 0.15, 0.1 + randf() * 0.3, sin(a) * 0.15), "v": Vector3(cos(a), 1.2, sin(a)) * 2.0, "on": true, "cool": 0.8 + randf() * 1.8, "ph": randf() * TAU, "dive": 0.0, "at": Vector3.ZERO, "part": null})
	hives.append({"target": c, "owner": owner_, "t": 0.0, "buzz": 0.0, "bees": bees})
	if owner_ and owner_ != c:
		c.last_attacker = owner_

## The part of him a bee goes for: anywhere, the head and the arms the likeliest.
func _bee_spot(c) -> VoxelPart:
	var pool := []
	for p in c.parts:
		if p.severed:
			continue
		var w := 3 if p == c.head else (2 if c.arm.has("R") and (p == c.arm.R.fore or p == c.arm.L.fore or p == c.arm.R.upper or p == c.arm.L.upper) else 1)
		for k in w:
			pool.append(p)
	return pool[randi() % pool.size()] if not pool.is_empty() else null

func _sting(hv: Dictionary, b: Dictionary) -> void:
	var c = hv.target
	var part = b.part
	if not is_instance_valid(c) or not c.alive or part == null or not is_instance_valid(part) or part.severed:
		return
	var at: Vector3 = b.p
	var d: Vector3 = part.global_position - at
	d = d.normalized() if d.length_squared() > 1e-6 else Vector3.DOWN
	var res: Dictionary = c.apply_hit(part, {"impulse": BEE_STING_J, "type": "point", "hardness": 0.5, "sharpness": 1.0, "point": at, "dir": d, "axis": d})
	if hv.owner and hv.owner != c:
		c.last_attacker = hv.owner
	if res.get("armor", false):
		return   # (on the plate: it turns the sting)
	c.blood = maxf(0.0, c.blood - BEE_VENOM)
	c.pain = minf(1.0, float(c.pain) + 0.05)
	part.flinch_t = maxf(part.flinch_t, 0.12)

## Anything going fast through a bee kills it: a weapon's blade or haft, a fist, a foot (anyone's).
func _swatted(bp: Vector3) -> bool:
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive:
			continue
		if f is Fighter and not (f is Beast):
			for sd in ["R", "L"]:
				var w = f.weapons.get(sd)
				if w and is_instance_valid(w):
					var lp: Vector3 = w.global_transform.affine_inverse() * bp
					if w.local_box().grow(0.03).has_point(lp) and w.velocity_at(bp).length() > 1.6:
						return true
				var fore: VoxelPart = f.arm[sd].fore
				if not fore.severed and fore.global_position.distance_to(bp) < 0.11 * f.S and fore.linear_velocity.length() > 2.2:
					return true
			for n in ["shinL", "shinR"]:
				var sh = f.by_name.get(n)
				if sh and not sh.severed and sh.global_position.distance_to(bp) < 0.12 * f.S and sh.linear_velocity.length() > 2.5:
					return true
	return false

func _bees_update(dt: float) -> void:
	var host: bool = m.role != "guest"
	if host:
		for hv in hives.duplicate():
			hv.t += dt
			var c = hv.target
			var gone: bool = not is_instance_valid(c) or not c.alive or hv.t > BEE_LIFE
			var head_at := Vector3.ZERO
			var S := 1.0
			if not gone:
				S = float(c.S)
				head_at = c.head.global_position if c.head and not c.head.severed else c.torso.global_position + Vector3(0, 0.3 * S, 0)
			var live := 0
			for b in hv.bees:
				if not b.on:
					continue
				if gone:
					# They leave him: up and away.
					b.v = b.v.lerp(Vector3(b.v.x, 3.0, b.v.z), minf(1.0, dt * 2.0))
					b.p += b.v * dt
					if b.p.y > 6.0:
						b.on = false
					else:
						live += 1
					continue
				live += 1
				b.ph += dt * (4.0 + fposmod(float(b.ph) * 13.0, 1.0))
				b.cool -= dt
				var goal: Vector3
				if b.dive > 0.0:
					goal = b.at
				else:
					var r := 0.36 * S
					goal = head_at + Vector3(cos(b.ph * 0.9) * r, sin(b.ph * 1.7) * 0.22 * S - 0.12 * S, sin(b.ph * 0.9) * r)
				var to: Vector3 = goal - b.p
				var want: Vector3 = to.normalized() * minf(BEE_SPEED * (1.6 if b.dive > 0.0 else 1.0), to.length() * 7.0) if to.length() > 1e-4 else Vector3.ZERO
				b.v = b.v.lerp(want, minf(1.0, dt * 7.0)) + Vector3(randf() - 0.5, (randf() - 0.5) * 0.6, randf() - 0.5) * 9.0 * dt
				b.p += b.v * dt
				if b.dive > 0.0:
					b.dive -= dt
					if b.p.distance_to(b.at) < 0.06 * S or b.dive <= 0.0:
						_sting(hv, b)
						b.dive = 0.0
						b.cool = 1.0 + randf() * 1.6
				elif b.cool <= 0.0:
					var part: VoxelPart = _bee_spot(c)
					if part:
						var out: Vector3 = b.p - part.global_position
						out = out.normalized() if out.length_squared() > 1e-6 else Vector3.UP
						b.part = part
						b.at = part.global_position + out * part.half_ext.length() * 0.55
						b.dive = 0.7
					else:
						b.cool = 0.5
				if _swatted(b.p):
					b.on = false
					live -= 1
					if m.fx:
						m.fx.burst("debris", b.p, 3, Vector3.DOWN, 0.3, Color(0.85, 0.65, 0.1))
			if not gone and live > 0:
				c.swarmed = 0.3
				hv.buzz -= dt
				if hv.buzz <= 0.0:
					hv.buzz = 0.5
					m.sfx("buzz", head_at, clampf(0.25 + 0.04 * live, 0.3, 0.8))
			if live <= 0:
				hives.erase(hv)
		_bee_send -= dt
		if m.role == "host" and _bee_send <= 0.0 and (not hives.is_empty() or _bee_guest.size() > 0):
			_bee_send = 0.1
			var flat := []
			for hv in hives:
				for b in hv.bees:
					if b.on and flat.size() < BEE_CAP * 3:
						flat.append_array([roundi(b.p.x * 100.0), roundi(b.p.y * 100.0), roundi(b.p.z * 100.0)])
			Net.send_all("bees", {"b": flat}, false)
			_bee_guest = PackedVector3Array() if flat.is_empty() else PackedVector3Array([Vector3.ONE])   # (a word that there were some: the empty list goes out once)
	_draw_bees(dt)

## A guest is told where the host's bees are (they hover about that a little between words).
func set_bees(flat: Array) -> void:
	var out := PackedVector3Array()
	for i in range(0, mini(flat.size(), BEE_CAP * 3) - 2, 3):
		out.append(Vector3(float(flat[i]), float(flat[i + 1]), float(flat[i + 2])) / 100.0)
	_bee_guest = out

func _draw_bees(dt: float) -> void:
	if headless:
		return
	var pts := PackedVector3Array()
	var vel := PackedVector3Array()
	if m.role != "guest":
		for hv in hives:
			for b in hv.bees:
				if b.on:
					pts.append(b.p)
					vel.append(b.v)
	else:
		var tt: float = m.time
		for i in _bee_guest.size():
			var q: Vector3 = _bee_guest[i]
			pts.append(q + Vector3(sin(tt * 11.0 + i), cos(tt * 13.0 + i * 1.7), sin(tt * 9.0 + i * 2.3)) * 0.04)
			vel.append(Vector3(cos(tt * 11.0 + i), 0.0, -sin(tt * 9.0 + i)))
		if _bee_guest.size() > 0 and fposmod(tt, 0.5) < dt:
			m.sfx("buzz", _bee_guest[0], 0.5)
	if _bee_mm == null or not is_instance_valid(_bee_mm):
		if pts.is_empty():
			return
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * BEE_SIZE
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.7
		bm.material = mat
		_bee_mm = _mm(bm, BEE_CAP * 2)
	var mm := _bee_mm.multimesh
	var n := mini(pts.size(), BEE_CAP)
	for i in n:
		# A bee: its yellow body and, along the way it flies, its black hind stripe.
		var d: Vector3 = vel[i].normalized() if vel[i].length_squared() > 1e-6 else Vector3.FORWARD
		mm.set_instance_transform(i * 2, Transform3D(Basis(), pts[i]))
		mm.set_instance_color(i * 2, Color(0.95, 0.74, 0.12))
		mm.set_instance_transform(i * 2 + 1, Transform3D(Basis().scaled(Vector3(1.05, 1.05, 0.5)), pts[i] - d * BEE_SIZE * 0.55))
		mm.set_instance_color(i * 2 + 1, Color(0.08, 0.06, 0.04))
	mm.visible_instance_count = n * 2

## Bots in the cloud of sand and smoke, or covered in bees, cannot fight properly.
func impaired(c) -> bool:
	return c.bee_timer > 0.0 or inside("smoke", c.torso.global_position)

# ---------- The torch, the oil, the water skin ----------

## A torch in hand (user: one that burns the foe, not only lights oil): burning pitch on a stick
## held upright in the fist. What its flame touches catches fire (anyone but the one who holds
## it); lowered into spilled oil, the oil goes up. Thrown (F), it does the same where it lands.
const TORCH_TIP := 0.47      # the flame over the fist (m)
const TORCH_REACH := 0.12    # a part this near the flame catches
const TORCH_BURN := 3.0      # s of fire where it touches
const TORCH_COOL := 0.6      # s before it sets anyone alight again
const TORCH_LIE := 6.0       # s it burns on where it lies, thrown
const OIL_BURN := 10.0       # s spilled oil burns once lit
var _torch_cool := {}        # instance id of the holder -> s
var _laid_torches: Array = []   # thrown torches lying burning (drawing only)
const TORCH_HEAD := 0.36     # the rag round the torch's head, up its stick (Items: "torch")
var _oil_t := 0.0

## The torch in the hand as a weapon (user: it can be swung, not only thrown, a burning weapon): a
## thin stick with a bulb of pitch-soaked rag on its end, the flame standing up out of it (Weapon's
## flame boxes), lent to the hand it is held in (Throwables.hold_item) and gone from it when it is
## put away or thrown. Every blow of it sets alight what it strikes (Match._coating).
##
## It does not burn for ever (user: it must be able to break, never be used without end): it burns
## down while it is held (TORCH_LIFE s) and every blow it lands costs it more (TORCH_BLOW s), the
## rag of its head burning away from the crown down and its flame shrinking with it; what is spent
## stays spent when it is put away and taken out again (`torch_burn` of the man's entry); and when
## it is all burnt, or knocked to pieces, one torch of the kit is used up and the weapon he put
## out of sight for it is back in his hand.
const TORCH_LIFE := 60.0     # s a torch burns in the hand before it is spent
const TORCH_BLOW := 2.0      # s of that each blow it lands costs it
const TORCH_GONE := 0.8      # of its head knocked off or burnt away: it is spent (burnt right down, this much of it is gone)
const TORCH_HEAD_FROM := 12  # the voxel row where the rag of its head begins
static var _torch_design: Dictionary = {}
static func torch_design() -> Dictionary:
	if _torch_design.is_empty():
		var vox := []
		for y in 4:
			vox.append([0, y, 0, "leather", "grip"])
		for y in range(4, TORCH_HEAD_FROM):
			vox.append([0, y, 0, "wood", "blunt"])
		# The head: rag wound thick round the end of the haft, a bulb: narrow at the neck and at
		# the crown, a full three voxels across in the belly (2 whole, 1 without its corners, 0 one).
		var rows := {12: 1, 13: 2, 14: 2, 15: 1, 16: 0}
		for y in rows:
			for x in range(-1, 2):
				for z in range(-1, 2):
					var k := absi(x) + absi(z)
					if rows[y] == 2 or (rows[y] == 1 and k <= 1) or (rows[y] == 0 and k == 0):
						vox.append([x, y, z, "leather", "blunt"])
		_torch_design = {"name": "Torch", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox, "imbue": "fire", "torch": true, "headFrom": TORCH_HEAD_FROM, "coatFrom": 15, "tip": [0, 14, 0]}
	return _torch_design.duplicate(true)

## The torch the man holds as a weapon, or null.
static func torch_weapon(c) -> Variant:
	if c == null or not is_instance_valid(c) or not ("held_item" in c) or c.held_item == null:
		return null
	var w = c.held_item.get("weapon")
	return w if w != null and is_instance_valid(w) else null

## Where the flame of a held torch is.
static func torch_tip(c) -> Vector3:
	var w = torch_weapon(c)
	if w != null:
		var t: Array = w.design.get("tip", [0, 12, 0])
		return w.global_transform * (Vector3(float(t[0]), float(t[1]), float(t[2])) * w.vs)
	var side: String = c.held_item.get("side", "")
	return (c.hand_world(side) if side != "" else c.head.global_position) + Vector3.UP * TORCH_TIP

## How many voxels a torch's head had and how many of them are gone (burnt away or knocked off).
static func _torch_head(w) -> Vector2i:
	var from_y := int(w.design.get("headFrom", TORCH_HEAD_FROM))
	var total := 0
	var dead := 0
	for i in w.vox.size():
		if int(w.vox[i][1]) >= from_y:
			total += 1
			if w.alive[i] == 0:
				dead += 1
	return Vector2i(total, dead)

## How much of a torch's head is gone, 0 to 1.
static func torch_gone(w) -> float:
	var hd := _torch_head(w)
	return float(hd.y) / float(maxi(1, hd.x))

## The head burnt away to `share` of it, from the crown down (the outer voxels of a row first), and
## the flame as small as what is left of it.
static func torch_trim(w, share: float) -> void:
	share = clampf(share, 0.0, 1.0)
	w.flame_size = lerpf(1.0, 0.45, share)
	var hd := _torch_head(w)
	var want := int(floor(share * TORCH_GONE * float(hd.x)))   # (burnt right down, TORCH_GONE of its head is gone)
	if hd.y >= want:
		return
	var from_y := int(w.design.get("headFrom", TORCH_HEAD_FROM))
	var idx := []
	for i in w.vox.size():
		if int(w.vox[i][1]) >= from_y and w.alive[i] == 1:
			idx.append(i)
	idx.sort_custom(func(a, b):
		var va: Array = w.vox[a]
		var vb: Array = w.vox[b]
		if int(va[1]) != int(vb[1]):
			return int(va[1]) > int(vb[1])
		var ra: int = absi(int(va[0])) + absi(int(va[2]))
		var rb: int = absi(int(vb[0])) + absi(int(vb[2]))
		if ra != rb:
			return ra > rb
		if int(va[0]) != int(vb[0]):
			return int(va[0]) < int(vb[0])
		return int(va[2]) < int(vb[2]))
	w.remove_voxels(idx.slice(0, want - hd.y))

## A blow of the torch that lands wears it down (TORCH_BLOW), a graze not.
func torch_struck(attacker, impact: float) -> void:
	if impact < 0.5 or attacker == null or not is_instance_valid(attacker) or torch_weapon(attacker) == null:
		return
	var e = m.entity_of(attacker)
	if e != null:
		e.torch_burn = minf(float(e.get("torch_burn", 0.0)) + TORCH_BLOW, TORCH_LIFE)

## A torch in the hand burns down a little (see TORCH_LIFE); true when it is spent.
func _torch_burns(e: Dictionary, w, dt: float) -> bool:
	var share := maxf((float(e.get("torch_burn", 0.0)) + dt) / TORCH_LIFE, torch_gone(w) / TORCH_GONE)
	e.torch_burn = minf(share, 1.0) * TORCH_LIFE
	if share >= 1.0:
		_burn_out(e)
		return true
	torch_trim(w, share)
	return false

## The torch burnt out or knocked to pieces: out of his hand (the weapon he put away for it is back
## in it), and one torch of the kit used up.
func _burn_out(e: Dictionary) -> void:
	var c = e.f
	var h = c.held_item
	if h == null:
		return
	var id := String(h.get("id", ""))
	var at := torch_tip(c)
	drop_held(c)
	e.torch_burn = 0.0
	var inv: Dictionary = e.get("inventory", {})
	if id != "" and int(inv.get(id, 0)) > 0:
		inv[id] = int(inv[id]) - 1
	if m.fx:
		m.fx.burst("fire_smoke", at, 6, Vector3.UP, 0.8)
		m.fx.burst("sparks", at, 8, Vector3.UP, 0.5)
	if e.kind == "local":
		m.feed.emit(Loc.t("The torch burns out"))

## Flames and a little light on a torch's head (drawing only).
func light_torch(node: Node3D) -> void:
	if headless or node == null or m.fx == null:
		return
	var fl = m.fx.emitter("fire", node, 24, 0.045)
	if fl:
		fl.position = Vector3(0, 0.43, 0)
		fl.emitting = true
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.62, 0.25)
	lt.light_energy = 1.4
	lt.omni_range = 3.0
	lt.position = Vector3(0, 0.5, 0)
	node.add_child(lt)

## A thrown torch lies where it fell, burning as long as its fire on the sand (drawing only;
## guests are sent it): the stick on its side, the flame standing up out of its head.
func lay_torch(p: Vector3, yaw: float) -> void:
	if headless:
		return
	var node := Items.visual("torch")
	add_child(node)
	node.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 - 0.1), Vector3(p.x, 0.04, p.z))
	var head: Vector3 = node.global_transform * Vector3(0, TORCH_HEAD, 0)
	_flicker(node, 0.0)
	light_torch(node)
	for ch in node.get_children():
		if ch is GPUParticles3D or ch is OmniLight3D:
			ch.global_transform = Transform3D(Basis(), head + Vector3.UP * (0.07 if ch is GPUParticles3D else 0.14))
	_laid_torches.append(node)
	get_tree().create_timer(TORCH_LIE, false).timeout.connect(node.queue_free)

## A torch in the hand stands upright whatever the hand does, and every torch's flame flickers
## (drawing only).
func _torch_looks() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for e in m.entities:
		var c = e.f
		if not is_instance_valid(c) or not ("held_item" in c) or c.held_item == null or c.held_item.get("type") != "torch":
			continue
		var nd = c.held_item.get("node")
		if nd and is_instance_valid(nd) and nd.is_inside_tree():
			nd.global_basis = Basis()
			_flicker(nd, t)
	for nd in _laid_torches.duplicate():
		if not is_instance_valid(nd):
			_laid_torches.erase(nd)
		elif nd.is_inside_tree():
			_flicker(nd, t)

## A torch's flame never stands still: each of its boxes grows and shrinks at its own pace, its
## foot on the rag, standing straight up however the torch lies.
static func _flicker(nd: Node3D, t: float) -> void:
	var head: Vector3 = nd.global_transform * Vector3(0, TORCH_HEAD, 0)
	var k0 := float(nd.get_instance_id() % 97)
	var i := 0
	for ch in nd.get_children():
		if not ch.has_meta("flame"):
			continue
		var fa: Vector3 = ch.get_meta("flame")
		var h: float = ch.get_meta("flame_h", 0.1)
		var k := k0 + 1.7 * i
		var sy := 1.0 + 0.22 * sin(t * 7.3 + k) + 0.08 * sin(t * 17.0 + 2.0 * k)
		var sxz := 1.0 + 0.1 * sin(t * 10.0 + 0.6 * k)
		ch.global_transform = Transform3D(Basis.from_scale(Vector3(sxz, sy, sxz)), head + Vector3(fa.x, fa.y - TORCH_HEAD + (sy - 1.0) * h * 0.5, fa.z))
		i += 1

func _torches(dt: float) -> void:
	for e in m.entities:
		var c = e.f
		if not is_instance_valid(c) or not ("held_item" in c) or c.held_item == null or c.held_item.get("type") != "torch" or not c.alive:
			continue
		# A torch that has left the hand (knocked out of it, the arm cut off) is not his to hold any more.
		var lent = c.held_item.get("weapon")
		if lent != null and (not is_instance_valid(lent) or (c.weapons.R != lent and c.weapons.L != lent)):
			c.held_item = null
			continue
		if lent != null and _torch_burns(e, lent, dt):
			continue   # (it is spent: gone from his hand)
		var tip := torch_tip(c)
		if tip.y < 0.6:
			for z in zones.duplicate():
				if z.type == "oil" and z.t > 0.0 and Vector2(tip.x - z.p.x, tip.z - z.p.z).length() < float(z.r):
					ignite_oil(z, c)
		var key: int = c.get_instance_id()
		var cool: float = float(_torch_cool.get(key, 0.0)) - dt
		_torch_cool[key] = cool
		if cool > 0.0:
			continue
		for x in _near(tip, 4.0):
			var o = x.c
			if o == c:
				continue
			var hit = null
			for part in o.parts:
				if part.severed or part.missing:
					continue
				var reach: float = part.half_ext.length() + TORCH_REACH
				if part.global_position.distance_squared_to(tip) > reach * reach:
					continue
				if Social.box_distance(part, tip) < TORCH_REACH:
					hit = part
					break
			if hit:
				m.add_spot(o, hit, "fire", TORCH_BURN, c, tip)
				_torch_cool[key] = TORCH_COOL
				if m.fx:
					m.fx.burst("sparks", tip, 10, Vector3.UP, 0.6)
				break

## Spilled oil set alight: where it lay, a fire as wide that burns a while.
func ignite_oil(z: Dictionary, by = null) -> void:
	if z.get("type") != "oil" or float(z.t) <= 0.0:
		return
	z.t = 0.0
	add_zone("fire", z.p, float(z.r), OIL_BURN, by if by != null else z.get("owner"))
	m.sfx("whoosh", z.p)
	if m.fx:
		m.fx.burst("blastfire", z.p + Vector3(0, 0.2, 0), 60, Vector3.UP, 1.2)
	m.feed.emit(Loc.t("The oil goes up in flames!"))
	if m.role == "host":
		Net.send_all("zone_off", {"type": "oil", "p": [z.p.x, z.p.y, z.p.z]})

## Oil that fire reaches catches too: a fire on the sand (a torch lying there, burning arrows) or
## burning liquid (Greek fire) within it.
func _oil_catches(dt: float) -> void:
	_oil_t -= dt
	if _oil_t > 0.0:
		return
	_oil_t = 0.25
	for z in zones.duplicate():
		if z.type != "oil" or z.t <= 0.0:
			continue
		var by = null
		var lit := false
		for f in zones:
			if f.type == "fire" and f.t > 0.0 and Vector2(f.p.x - z.p.x, f.p.z - z.p.z).length() < float(z.r) + float(f.r) * 0.8:
				lit = true
				by = f.get("owner")
				break
		if not lit:
			for k in wet:
				var w: Dictionary = wet[k]
				if w.k == "fire" and float(w.f) > FILM and Vector2((k.x + 0.5) * CELL - z.p.x, (k.z + 0.5) * CELL - z.p.z).length() < float(z.r):
					lit = true
					by = w.get("owner")
					break
		if lit:
			ignite_oil(z, by)

## A guest told the oil at `p` is gone (lit on the host).
func zone_off(type: String, p: Vector3) -> void:
	for z in zones:
		if z.type == type and Vector2(z.p.x - p.x, z.p.z - p.z).length() < 0.05:
			z.t = 0.0

## The water skin poured over him: the fire on him out, the acid washed off (frostbite stays).
func douse(c) -> void:
	var wet_parts := []
	for p in c.parts:
		if p.spots.is_empty():
			continue
		var keep: Array = p.spots.filter(func(s): return s.kind != "fire" and s.kind != "acid")
		if keep.size() == p.spots.size():
			continue
		p.spots = keep
		p.set_flames(false)
		p.set_poison(false)
		# (Out at once, not left to burn down: the flames already in the air go with it.)
		for fx_node in [p.flames, p.poison_fx]:
			if fx_node and is_instance_valid(fx_node):
				fx_node.visible = false
		Fire.cool(p)
		wet_parts.append(p)
	if m.fx:
		# Water poured over him: a splash off his head and shoulders (the blood's spray, clear and
		# pale blue), and steam off every part it put out.
		m.fx.burst("blood", c.head.global_position + Vector3(0, 0.2, 0), 70, Vector3.UP, 0.55, Color(0.62, 0.8, 1.0, 0.85))
		for p in wet_parts:
			m.fx.burst("dust", p.global_position, 14, Vector3.UP, 0.5, Color(0.92, 0.93, 0.95, 0.55))
	m.sfx("slap", c.torso.global_position, 0.5)
	if m.role == "host":
		var e = m.entity_of(c)
		if e:
			Net.send_all("douse", {"id": e.id})

## The height of what is under `p` (the sand, or the crate it broke on).
func _floor_y(p: Vector3) -> float:
	var hit := _ray(p + Vector3(0, 0.3, 0), p - Vector3(0, 1.5, 0))
	return float(hit.position.y) if not hit.is_empty() else 0.0

func update(dt: float) -> void:
	_bees_update(dt)
	_nails_tick(dt)
	_nail_hits_tick()
	_update_drops(dt)
	_update_wet(dt)
	_torch_looks()
	if m.role != "guest":
		_torches(dt)
		_oil_catches(dt)
	for z in zones.duplicate():
		z.t -= dt
		z.tick -= dt
		if z.node and z.type == "fire" and z.node.mesh.material is StandardMaterial3D:
			z.node.mesh.material.albedo_color.a = 0.4 + sin(m.time * 20.0) * 0.1
		if m.role != "guest" and z.tick <= 0.0:
			z.tick = 0.6 if z.type == "caltrops" else 0.5
			for e in m.entities:
				var c = e.f
				if not c.alive or Vector2(c.torso.global_position.x - z.p.x, c.torso.global_position.z - z.p.z).length() > z.r:
					continue
				var v: Vector3 = c.torso.linear_velocity
				match z.type:
					"oil":
						# Anyone who moves in it may go over, the faster the surer; standing still he
						# keeps his feet (only a runner went down in it, and in a fight nobody runs:
						# the oil did nothing, user). A beast's legs go from under it as a man's.
						if preload("res://scripts/duel/pairs/salt_ground.gd").boots(c, c):
							continue
						var spd_o := Vector2(v.x, v.z).length()
						if c.state != "stand" or spd_o < 0.35 * sqrt(float(c.S)) or randf() > 0.1 + 0.8 * clampf((spd_o - 0.35) / 1.1, 0.0, 1.0):
							continue
						c.slip(1.4)
						c.torso.apply_central_impulse(Vector3(v.x * 8.0, 40.0, v.z * 8.0))
						m.crowd_add(c, -3, "slip")
						m.feed.emit(Loc.t("%s slipped in the olive oil") % c.display_name)
					"honey":
						c.slow(0.7, 0.3)
						if c.bee_timer > 0.0:
							c.bee_timer += 0.3
					"fire":
						var low: float = c.S * 0.65
						for part in c.parts:
							if not part.severed and (c.state != "stand" or part.global_position.y < low) and randf() < 0.6:
								m.add_spot(c, part, "fire", 2.5, z.owner, Vector3(part.global_position.x, 0, part.global_position.z))
						c.blood = maxf(0.0, c.blood - 0.5)
					"acid":
						var low2: float = c.S * 0.45
						for part in c.parts:
							if not part.severed and (c.state != "stand" or part.global_position.y < low2) and randf() < 0.5:
								m.add_spot(c, part, "acid", 2.0, z.owner, Vector3(part.global_position.x, 0, part.global_position.z))
					"caltrops":
						if Vector2(v.x, v.z).length() < 0.5:
							continue
						var shin = null
						for so in c.soles():
							shin = so[0]
							break
						if shin:
							var sp2: Vector3 = shin.global_position
							_hit(c, shin, 5.0, "point", Vector3(sp2.x, 0.05, sp2.z), Vector3.UP, z.owner)
		if z.type == "smoke" and z.has("em") and is_instance_valid(z.em):
			# It thins in its last seconds, the puffs no longer made (what is in the air goes on rising and thinning).
			z.em.amount_ratio = clampf(z.t / 2.5, 0.0, 1.0)
			if z.t < 0.6:
				z.em.emitting = false
		if z.t <= 0.0:
			if z.node:
				if z.type == "smoke" and z.has("em") and is_instance_valid(z.em):
					# (The smoke in the air is let be a few seconds more: the cloud goes as smoke does, not all at once.)
					(z.node as MeshInstance3D).mesh = null
					get_tree().create_timer(4.5, false).timeout.connect(z.node.queue_free)
				else:
					z.node.queue_free()
			zones.erase(z)
	# Swarms in the air fly at their man, a little wavering, and cover him when they arrive.
	if not swarms.is_empty():
		for sw in swarms.duplicate():
			var tgt = sw.target
			if not is_instance_valid(tgt) or not tgt.alive or sw.t > 6.0:
				if sw.node and is_instance_valid(sw.node):
					sw.node.queue_free()
				swarms.erase(sw)
				continue
			sw.t += dt
			var goal: Vector3 = tgt.torso.global_position
			var to: Vector3 = goal - sw.pos
			var step := minf(to.length(), 5.5 * dt)
			sw.pos += to.normalized() * step + Vector3(sin(sw.t * 9.0), cos(sw.t * 7.0), sin(sw.t * 11.0)) * 0.6 * dt
			if sw.node and is_instance_valid(sw.node):
				sw.node.global_position = sw.pos
			if to.length() < 0.7 * float(tgt.S):
				if m.role != "guest":
					tgt.bee_timer = maxf(float(tgt.bee_timer), 5.0)
					if sw.owner:
						tgt.last_attacker = sw.owner
				m.feed.emit(Loc.t("%s is covered in bees!") % tgt.display_name)
				if sw.node and is_instance_valid(sw.node):
					sw.node.queue_free()
				swarms.erase(sw)
	# A swarm of voxel bees round whoever they cover (only the look; drawn wherever the timer runs).
	if not headless and m.fx:
		for e in m.entities:
			var bc = e.f
			if not is_instance_valid(bc) or bc.torso == null:
				continue
			var swarm = bc.get_meta("bee_swarm") if bc.has_meta("bee_swarm") else null
			var want: bool = bc.bee_timer > 0.0 and bc.alive
			if want and swarm == null:
				swarm = m.fx.emitter("bees", bc.torso, 140, 0.55)
				if swarm:
					swarm.local_coords = true
					bc.set_meta("bee_swarm", swarm)
			if swarm and is_instance_valid(swarm):
				swarm.emitting = want
	# Weapons and items lying in a fire or a pool of acid look it (only the look).
	if not headless and m.fx and not zones.is_empty():
		_show_burning()
	# Bees sting the man they cover now and then.
	if m.role != "guest":
		for e in m.entities:
			var c = e.f
			if c.bee_timer > 0.0:
				c.bee_timer -= dt
				# (Four stings a second that are felt: three a second at a third the sting were
				# a swarm that did nothing: user.)
				if c.alive and randf() < dt * 4.0:
					var part: VoxelPart = c.parts[randi() % c.parts.size()]
					if not part.severed:
						_hit(c, part, 6.0, "point", part.global_position, Vector3.DOWN, c.last_attacker, {"hardness": 0.6, "sharpness": 0.7})
						c.stagger = minf(1.0, c.stagger + 0.2)
						c.pain = minf(1.0, float(c.pain) + 0.15)

func clear() -> void:
	for z in zones:
		if z.node:
			z.node.queue_free()
	zones.clear()
	for sw in swarms:
		if sw.node and is_instance_valid(sw.node):
			sw.node.queue_free()
	swarms.clear()
	hives.clear()
	_bee_guest = PackedVector3Array()
	if _bee_mm and is_instance_valid(_bee_mm):
		_bee_mm.multimesh.visible_instance_count = 0
	drops.clear()
	wet.clear()

# ---------- The hotbar ----------

## A team-mate down within reach of `e` (the nearest), or null.
func _downed_friend(e: Dictionary):
	var p: Vector3 = e.f.torso.global_position
	var best = null
	var bd := 1.8 * float(e.f.S)
	for o in m.entities:
		if o == e or o.team != e.team or o.kind == "beast" or not is_instance_valid(o.f) or not o.f.alive:
			continue
		if o.f.state != "down" and o.f.state != "rising":
			continue
		var d: float = o.f.torso.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = o
	return best

## Uses the kit item in hotbar `slot`: food and bandages at once; anything thrown goes into the
## free hand for a player (aimed and thrown with F), straight at the target for a bot.
func use_item(e: Dictionary, slot: int) -> bool:
	var inv: Dictionary = e.get("inventory", {})
	var bar := hotbar_of(inv)
	if slot < 0 or slot >= bar.size():
		return false
	var id: String = bar[slot]
	var c = e.f
	if not c.alive:
		return false
	# An arrow: its number picks it for the bow (nothing is spent till it is loosed), its number
	# again puts it back.
	if ARROWS.has(id):
		pick_arrow(e, id)
		return true
	# Its number again: back into the kit.
	if c.held_item != null and c.held_item.id == id:
		put_away(e)
		return true
	var fwd := Vector3(sin(c.yaw), 0, cos(c.yaw))
	var player: bool = e.kind == "local" or e.kind == "remote"
	var hand_type = POTS.get(id, HELD.get(id))
	if hand_type != null and player:
		hold_item(e, hand_type, id)   # still in the kit (and on the hotbar) until it is thrown
		return true
	if id == "telekinesis":
		# The Hand of Jupiter: a man in the crosshair seized in an unseen grip (Social). The glove is not used up: it recharges (Social.MIND_RECHARGE).
		return m.social.mind_hold(e)
	inv[id] = int(inv[id]) - 1
	match id:
		"bandage":
			# A friend down beside him: the bandage is for the friend, who is on his feet twice
			# as soon. Otherwise his own wounds.
			var friend = _downed_friend(e)
			var who = friend.f if friend else c
			for p in who.parts:
				p.bleed = 0.0
				p.artery = 0.0
				p.stump = false
			who.torso.hp = minf(100.0, who.torso.hp + 15.0)
			if friend:
				who.help_up()
				m.feed.emit(Loc.t("%s bandages %s and helps them up") % [c.display_name, who.display_name])
			else:
				m.feed.emit(Loc.t("%s bandaged up") % c.display_name)
		"bread":
			c.blood = minf(100.0, c.blood + 40.0)
		"wine":
			c.drink_wine()
		"waterSkin":
			douse(c)
			m.feed.emit(Loc.t("%s empties a water skin over the burns") % c.display_name)
		"cheese":
			var cp: Vector3 = c.torso.global_position + fwd * 0.8
			var it: Dictionary = m.items.spawn("cheese", Vector3(cp.x, 0.21, cp.z), fwd * 7.0, c)   # on its edge on the sand
			it.grounded = true
			m.feed.emit(Loc.t("%s bowled a cheese wheel") % c.display_name)
		"bananas":
			for i in [-1, 0, 1]:
				var bp: Vector3 = c.torso.global_position + fwd * 1.2 + Vector3(fwd.z * i * 0.6, 0, -fwd.x * i * 0.6)
				var it2: Dictionary = m.items.spawn("banana", Vector3(bp.x, 0.06, bp.z), Vector3.ZERO, c)
				it2.grounded = true
			m.feed.emit(Loc.t("%s laid a banana trap") % c.display_name)
		_:
			var tgt = m.nearest_enemy(e)
			var aim: Vector3 = tgt.f.torso.global_position if tgt else c.torso.global_position + fwd * 6.0
			var ia = e.get("last_aim")
			if player and ia is Vector3:
				aim = Social.aim_ahead(c, ia, e.get("input", {}).get("look"), e.get("last_aim_from"))   # a player's pot goes to the crosshair
			throw_type(c, hand_type, aim, null, player)
	return true

## Picks the arrow of kit item `id` for the bow, or (if it is the one picked) puts it back: the
## arrows loosed are plain again.
func pick_arrow(e: Dictionary, id: String) -> void:
	var c = e.f
	c.arrow_pick = "" if String(c.arrow_pick) == id else id
	if e.kind == "local":
		var nm := Loc.t(String(Data.shop.throwables.get(id, {}).get("name", id)))
		m.feed.emit((Loc.t("%s ready: the bow looses it till it is used up (its number again puts it back)") % nm) if c.arrow_pick != "" else (Loc.t("%s put back: plain arrows again") % nm))

## A pot readied in the free hand (the left, or the right if the left is busy): held where it
## can be seen until F throws it.
func hold_item(e: Dictionary, type: String, id: String) -> void:
	var c = e.f
	put_away(e)
	var side: String = c.item_hand()
	if side == "":
		return   # no hand left to hold it
	# A torch is a weapon too: with both hands empty it goes in the right, the one the main button swings.
	if type == "torch" and side == "L" and c.weapons.get("R") == null and c.hand_works("R") and not c.two_handed:
		side = "R"
	if side == c.two_off() and c.two_handed:
		c.toggle_grip()   # the off hand lets go of the haft to take the pot (H takes it back)
	# Both hands full: that hand puts what it holds out of sight and takes the pot instead; the
	# weapon is back in it once the pot is thrown or put away (user).
	if c.weapons.get(side):
		c.stow(side)
	if type == "torch":
		c.equip(side, torch_design())
		var tw = c.weapons.get(side)
		if tw != null:
			torch_trim(tw, float(e.get("torch_burn", 0.0)) / TORCH_LIFE)   # (what burnt of it is gone still)
			c.held_item = {"type": type, "id": id, "node": null, "side": side, "weapon": tw}
			if e.kind == "local":
				m.feed.emit(Loc.t("%s lit: swing it like a weapon, or hold F to aim and let go to throw") % Loc.t(String(Data.shop.throwables.get(id, {}).get("name", id))))
			return
	var node = null
	if not headless:
		node = Items.visual(type)
		c.arm[side].fore.add_child(node)
		node.position = c.hand_point
		if type == "torch":
			light_torch(node)
	c.held_item = {"type": type, "id": id, "node": node, "side": side}
	if e.kind == "local":
		m.feed.emit(Loc.t("%s ready: hold F to aim, let go to throw") % Loc.t(String(Data.shop.throwables.get(id, {}).get("name", id))))

## The readied pot goes back into the kit (its number pressed again, or another pot readied):
## it was never taken out, so nothing is owed.
func put_away(e: Dictionary) -> void:
	var c = e.f
	if c.held_item == null:
		return
	var id: String = c.held_item.id
	drop_held(c)
	if e.kind == "local":
		m.feed.emit(Loc.t("%s put away") % Loc.t(String(Data.shop.throwables.get(id, {}).get("name", id))))

func drop_held(c) -> void:
	if c.held_item == null:
		return
	if c.held_item.node and is_instance_valid(c.held_item.node):
		c.held_item.node.queue_free()
	# A torch lent to the hand as a weapon goes from it, and is not left lying about.
	var tw = torch_weapon(c)
	if tw != null:
		for sd in ["R", "L"]:
			if c.weapons[sd] == tw:
				var lw = c.release(sd)
				if lw != null:
					if Combat.current:
						Combat.current.loose_weapons.erase(lw)
					lw.queue_free()
		if is_instance_valid(tw) and not tw.is_queued_for_deletion():
			tw.queue_free()
	c.held_item = null

## Throws the readied pot where the player looks (power from the wind-up).
func throw_held(e: Dictionary, inp: Dictionary) -> void:
	var c = e.f
	var h = c.held_item
	if h == null:
		return
	var side: String = c.item_hand()   # (read before the pot leaves the hand)
	drop_held(c)
	var inv: Dictionary = e.get("inventory", {})
	if int(inv.get(h.id, 0)) <= 0:
		return   # the kit ran out under it (shared purse, a sale): nothing to throw
	inv[h.id] = int(inv[h.id]) - 1
	if h.type == "torch":
		e.torch_burn = 0.0   # (the one thrown was the one in his hand: the next is whole)
	var look = inp.get("look", {"yaw": c.yaw, "pitch": 0.0})
	var power := clampf(float(inp.get("throwPower", 0.8)), 0.3, 1.0)
	var dir := Vector3(sin(look.yaw) * cos(look.pitch), sin(look.pitch), cos(look.yaw) * cos(look.pitch))
	var reach := 4.0 + 10.0 * power
	var aim: Vector3 = c.head.global_position + dir * reach
	if inp.get("aimAt") is Vector3:
		aim = Social.aim_ahead(c, inp.aimAt, look, inp.get("aimFrom"))
	aim.y = maxf(0.1, aim.y)
	throw_type(c, h.type, aim, null, true, power, side)

## How fast a thrown thing leaves the hand, of its full speed, for a wind-up of `power` (0.3, a
## flick, to 1, held to the full).
static func throw_speed_k(power: float) -> float:
	return 0.35 + 0.8 * clampf(power, 0.0, 1.0)

## The thrower's strength (the trainer's Vis) in what he throws by hand: it leaves the hand that
## much faster, as his weapon does (Fighter.launch_velocity), and half of it goes into the blow
## it lands, as into a weapon's (Combat._blow).
static func arm_speed(c) -> float:
	return float(c.mods.get("strength", 1.0)) if is_instance_valid(c) and "mods" in c else 1.0

const BOULDER_J := 34.0     # a giant's thrown rock (before arm_blow)
const BOULDER_FELL := 0.5   # the chance it knocks a man standing down

static func arm_blow(c) -> float:
	return 1.0 + 0.5 * (arm_speed(c) - 1.0)

## The archer's strength (the trainer's Vis) draws a stiffer bow: the arrow leaves it faster, by the
## root of the strength (what a bow pushes with is the force that draws it, and the speed an arrow
## has of that push goes as its root); and what he looses strikes as hard as a blow of his weapon
## does (Combat._blow): half of his strength and the whole of his Ictus (user: the shooting of arrows
## must grow with the stats of strength as they are raised).
static func arrow_pull(c) -> float:
	return sqrt(arm_speed(c))

static func arrow_blow(c) -> float:
	var ictus := float(c.mods.get("blow", 1.0)) if is_instance_valid(c) and "mods" in c else 1.0
	return arm_blow(c) * ictus

## `straight`: a player's throw flies along the line to the crosshair (the flat one of the two
## arcs that reach it, or along the line itself when it is out of reach), never a lob.
func throw_type(c, type: String, aim: Vector3, _dir, straight := false, power := 0.8, side := "") -> void:
	# From the hand that throws it, a hand's breadth on toward the mark (clear of the fist): it
	# was always the left hand's place, a span over it, whichever hand held it.
	var sd: String = side if side != "" else c.item_hand()
	if sd == c.two_off() and c.two_handed:
		c.toggle_grip()
	# (A bot throws at once: the hand full, it puts its weapon out of sight for the throw and has
	# it back when the arm comes through.)
	if sd != "" and c.weapons.get(sd) and c.stow(sd):
		c.throw_anim = {"side": sd, "phase": "follow", "t": 0.35}
	var hand: Vector3 = c.hand_world(sd) if sd != "" else c.head.global_position
	var from: Vector3 = hand + (aim - hand).normalized() * 0.12 * c.S if aim.distance_to(hand) > 0.3 else hand
	var sk := arm_speed(c)
	if type == "pot_dart":
		var fwd: Vector3 = (aim - from)
		fwd.y = 0.0
		fwd = fwd.normalized()
		for i in [-1, 0, 1]:
			var da := aim + Vector3(fwd.z * i * 0.5, i * 0.15, -fwd.x * i * 0.5)
			if straight:
				m.items.spawn("pot_dart", from, Items.flat_shot(da - from, 19.0 * sk * throw_speed_k(1.0)).normalized() * 19.0 * sk * throw_speed_k(power), c)
			else:
				m.items.throw_at("pot_dart", from, da, c, 15.0 * sk)
	elif type == "pot_bignet" or type == "net":
		# (A net is thrown to come down over what it is thrown at, not lobbed like a pot: Items.throw_net.)
		m.items.throw_net(type, from, aim, c, float(THROW_SPEED.get(type, 9.0)) * sk)
	elif straight:
		# The wind-up is the throw: a quick flick tosses it a few paces (short of a far mark),
		# held to the full it flies hard and far.
		# Along the line a full throw takes to the mark, whatever the wind-up: it says how far,
		# not which way (at its own speed every throw left at another angle: user).
		var full: float = float(THROW_SPEED.get(type, 14.5)) * sk
		m.items.spawn(type, from, Items.flat_shot(aim - from, full * throw_speed_k(1.0)).normalized() * full * throw_speed_k(power), c)
	else:
		m.items.throw_at(type, from, aim, c, float(THROW_SPEED.get(type, 14.5)) * sk)
	m.sfx("whoosh", from)

# ---------- Weapons that shoot ----------

## A bow: hold the button to draw, let go to loose an arrow where the archer looks (bots at their
## target). Power comes from the draw time and the length of the limbs. A crossbow shoots a bolt
## on a thrust; a flame pole sets alight what its jet plays over.
func update_shooters(dt: float) -> void:
	for e in m.entities:
		var c = e.f
		if c.kind == "beast" or not c.alive:
			continue
		c.off_goal = null
		for side in ["R", "L"]:
			var w = c.weapons.get(side)
			if w == null or not w.design.has("shoots"):
				continue
			var inp: Dictionary = e.get("input", {})
			match String(w.design.shoots):
				"arrow":
					_draw_bow(e, w, inp, dt)
				"bolt":
					# A thrust, or (a player) a click of that hand's button.
					var click := false
					if e.kind == "local" or e.kind == "remote":
						var pw: bool = inp.get("power", false)
						click = pw and not w.get_meta("pw", false)
						w.set_meta("pw", pw)
					_crossbow(e, w, 1.0 if click else float(inp.get("thrust" if side == "R" else "offThrust", 0.0)), dt, inp)
				"flame":
					_flame(e, w, float(inp.get("thrust" if side == "R" else "offThrust", 0.0)), dt)

func _draw_bow(e: Dictionary, w: Weapon, inp: Dictionary, dt: float) -> void:
	var c = e.f
	# A bow takes two good hands, one to hold it and one to draw the string (user: with one hand out the player can shoot no more, whichever hand it is,
	# and a bow taken up by the one good hand is no use either): a draw begun is let down, not loosed, and the player is told, now and then.
	if not c.bow_hands_ok():
		if float(w.get_meta("draw", 0.0)) > 0.0:
			w.set_meta("draw", 0.0)
			w.set_meta("hold_t", 0.0)
			_show_draw(w, c, 0.0)
		if e.kind == "local" and bool(inp.get("power", false)) and m.time - float(w.get_meta("hands_note", -99.0)) > 4.0:
			w.set_meta("hands_note", m.time)
			m.feed.emit(Loc.t("A bow takes two good hands: with one out you cannot draw it"))
		return
	var pull := arrow_pull(c)   # (a strong arm's draw: faster arrows)
	var held: bool = inp.get("power", false)
	# A war bow is hard work: a long pull (longer the longer the limbs, slower tired), a pause to
	# nock the next arrow after each shot, and a full draw held costs breath fast.
	var bow: Dictionary = _bow_stats(w)   # (what its blocks make it: BowDesign; the smith's Hunting Bow is 1.0 in all of it)
	var draw_time := float(bow.draw_s) * (1.0 + 0.6 * (1.0 - minf(1.0, c.stamina / 100.0)))
	var nock: float = maxf(0.0, float(w.get_meta("nock", 0.0)) - dt)
	w.set_meta("nock", nock)
	var draw: float = w.get_meta("draw", 0.0)
	var hold_t: float = w.get_meta("hold_t", 0.0)
	if held and nock > 0.0 and draw <= 0.0:
		return
	if held:
		if draw <= 0.0:
			m.sfx("draw", w.global_position, 0.6)
		draw = minf(1.0, draw + dt / draw_time)
		hold_t += dt
		if draw >= 1.0:
			c.stamina = maxf(0.0, c.stamina - 12.0 * float(bow.breath) * dt)
		w.set_meta("draw", draw)
		w.set_meta("hold_t", hold_t)
		_show_draw(w, c, draw)
		return
	_show_draw(w, c, 0.0)
	w.set_meta("draw", 0.0)
	w.set_meta("hold_t", 0.0)
	if draw <= 0.2:
		return
	w.set_meta("nock", 0.8)
	var from: Vector3 = w.global_transform * w.center_of_mass + Vector3(0, 0.15, 0)
	var vel: Vector3
	var look = inp.get("look")
	var player: bool = e.kind == "local" or e.kind == "remote"
	if player and inp.get("aimAt") is Vector3:
		# Where the crosshair sits, allowing for the drop over the distance (weaponFx.js): a
		# short draw, a long hold or a tired arm scatters it a little.
		var speed := (ARROW_SPEED.x + ARROW_SPEED.y * draw) * pull * float(bow.speed_k)
		from = _on_sight(from, inp)
		var dd: Vector3 = (inp.aimAt as Vector3) - from
		var dist := dd.length()
		var wobble := _bow_wobble(c, draw, hold_t, float(bow.steady))
		var a1 := randf() * TAU
		var r1 := sqrt(randf()) * wobble
		var sd := Vector3(dd.z, 0, -dd.x).normalized()
		var upv := sd.cross(dd).normalized()
		dd += sd * cos(a1) * r1 * dist + upv * sin(a1) * r1 * dist
		# The flat shot that lands on the mark at this speed, solved exactly (the old guess of
		# the flight time from the straight distance fell short of a far mark).
		vel = Items.flat_shot(dd, speed, 9.81)
		from += dd.normalized() * 0.5
	elif player and look != null:
		var speed := (ARROW_SPEED.x + ARROW_SPEED.y * draw) * pull * float(bow.speed_k)
		var wobble := _bow_wobble(c, draw, hold_t, float(bow.steady))
		var dir := Vector3(sin(look.yaw) * cos(look.pitch), sin(look.pitch) + 0.06, cos(look.yaw) * cos(look.pitch)).normalized()
		dir = dir.rotated(Vector3.UP, randf_range(-wobble, wobble)).normalized()
		dir.y += randf_range(-wobble, wobble)
		vel = dir.normalized() * speed
		from += dir * 0.5
	else:
		var tgt = m.nearest_enemy(e)
		var speed := (ARROW_SPEED.x + ARROW_SPEED.y * draw) * pull * float(bow.speed_k)
		var aim: Vector3 = bot_aim(e, tgt.f, from, speed, _bow_wobble(c, draw, hold_t, float(bow.steady))) if tgt else from + Vector3(sin(c.yaw) * 8.0, 0.5, cos(c.yaw) * 8.0)
		var dd := aim - from
		var t := maxf(0.15, dd.length() / speed)
		vel = Vector3(dd.x / t, (dd.y + 0.5 * 9.81 * t * t) / t, dd.z / t)
		from += dd.normalized() * 0.5
	var type: String = _nock_type(w, c)
	# An arrow picked from the bag is loosed in place of the bow's own, one out of the bag a shot, and
	# the bag running out puts plain arrows back.
	var pick: String = c.arrow_pick
	if pick != "":
		var inv: Dictionary = e.get("inventory", {})
		if int(inv.get(pick, 0)) > 0:
			inv[pick] = int(inv[pick]) - 1
			if int(inv[pick]) <= 0:
				c.arrow_pick = ""
				if e.kind == "local":
					m.feed.emit(Loc.t("Out of %s: plain arrows again") % Loc.t(String(Data.shop.throwables.get(pick, {}).get("name", pick))))
		else:
			c.arrow_pick = ""
			type = _nock_type(w, c)
	var it: Dictionary = m.items.spawn(type, from, vel, c)
	it.power = draw * float(bow.power_k)   # (the harm goes with the bow: a stiff, long one strikes harder, a short, light one softer)
	m.sfx("twang", from)
	m.sfx("whoosh", from, 0.6)
	c.stamina = maxf(0.0, c.stamina - 9.0 * float(bow.breath))

## Where a bot's arrow or bolt is aimed: a man's shot, not a machine's. He picks a mark on the man
## (the chest most often, the belly, now and then the head or a thigh), anywhere on it, leads him
## if he is on the move, and the shot scatters as a man's does: more the farther, the shorter the
## draw (`wobble`), the worse the archer, so the arms, the legs and the sand get their share (all
## went to the dead centre of the chest, and a man who stood still was hit there every time: user).
## And he misses: his hand is never quite steady (AIM_HAND, more the poorer he is), his eye is a
## moment behind a man on the move and he does not lead him quite right, and now and then a shot
## is simply bad (AIM_BAD): about half of a good archer's arrows strike a man standing still at
## seven paces, a little fewer one who moves, fewer a poor archer's (it was three in four: they
## never missed, user).
func bot_aim(e: Dictionary, t, from: Vector3, speed: float, wobble: float) -> Vector3:
	var marks := [["torso", 5.0], ["belly", 3.0], ["head", 1.0], ["thighR", 0.5], ["thighL", 0.5]]
	var tot := 0.0
	for mk in marks:
		tot += float(mk[1])
	var r := randf() * tot
	var pick := "torso"
	for mk in marks:
		r -= float(mk[1])
		if r <= 0.0:
			pick = String(mk[0])
			break
	var names: Dictionary = t.by_name if t.get("by_name") is Dictionary else {}
	var part = names.get("torso" if pick == "belly" else pick, t.torso)
	if part == null or not is_instance_valid(part) or part.severed:
		part = t.torso
	# Somewhere on that part, not its middle (the belly: the trunk's lower half).
	var he: Vector3 = part.half_ext
	var y0 := -0.55 if pick == "belly" else 0.0
	var at: Vector3 = part.global_transform * Vector3(randf_range(-0.6, 0.6) * he.x, (y0 + randf_range(-0.45, 0.45)) * he.y, randf_range(-0.6, 0.6) * he.z)
	var dist := at.distance_to(from)
	# Led: where he will be when it arrives. No one leads perfectly, and his eye is a moment behind
	# a man on the move: he sees him where he was a tenth of a second ago at the most.
	var lv: Vector3 = t.torso.linear_velocity
	at += Vector3(lv.x, 0, lv.z) * ((dist / maxf(1.0, speed)) * randf_range(0.6, 1.2) - randf_range(0.0, AIM_LAG))
	# The scatter: an angle off the line, the archer's own wobble, his hand and his skill (the sight
	# of a range is worse than of a side: it goes more up and down).
	var diff := 0.7
	if e.get("bot") != null and e.bot.get("diff") != null:
		diff = float(e.bot.diff)
	var spread := wobble + AIM_HAND[0] + AIM_HAND[1] * (1.0 - diff)
	var dd := (at - from).normalized()
	var sd := Vector3(dd.z, 0, -dd.x).normalized()
	var upv := sd.cross(dd).normalized()
	var k := spread * dist * 0.6
	at += sd * randfn(0.0, k) + upv * randfn(0.0, k) * 1.35
	# A bad shot now and then: the release is early or late, the string catches the sleeve.
	if randf() < AIM_BAD[0] + AIM_BAD[1] * (1.0 - diff):
		var b := randf() * TAU
		at += (sd * cos(b) + upv * sin(b)) * randf_range(0.35, 0.8)
	return at

## Where a shot leaves from: on the crosshair's own line of sight, beside the bow (the nearest
## point of it), not at the bow out on the right shoulder. From there it flies under the
## crosshair the whole way: from the bow it crossed the line of sight only at the mark, and at
## anything nearer or farther (a ray that ran past the man to the far wall) it went to the
## right of where the crosshair sat.
func _on_sight(from: Vector3, inp: Dictionary) -> Vector3:
	var af = inp.get("aimFrom")
	if not (af is Vector3) or not (inp.get("aimAt") is Vector3):
		return from
	var line: Vector3 = (inp.aimAt as Vector3) - (af as Vector3)
	if line.length_squared() < 0.01:
		return from
	var n := line.normalized()
	var t := clampf((from - (af as Vector3)).dot(n), 0.0, line.length() - 0.2)
	var on: Vector3 = (af as Vector3) + n * t
	# Only from beside the archer: a camera thrown far off (a free look) keeps the bow's own.
	return on if on.distance_to(from) < 1.2 else from

## What a bot archer's shot is off by (`bot_aim`): the angle his hand scatters it by, a steady one's and
## what more a poor one's, the second he is behind a man on the move, and the chance of a plain bad
## shot (a good archer's, and what more a poor one's).
const AIM_HAND := [0.05, 0.1]
const AIM_LAG := 0.1
const AIM_BAD := [0.06, 0.2]

## Arrows fly fast and near straight (a dropping lob was the old slow arrow): speed at no draw
## plus what a full draw adds, m/s.
const ARROW_SPEED := Vector2(20.0, 38.0)
const BOLT_SPEED := 58.0

## How far off the mark the arrow may go: a short draw, a full draw held too long (the arm
## shakes from about a second), a tired archer, one on the move or on the ground.
func _bow_wobble(c, draw: float, hold_t: float, steady := 1.0) -> float:
	var tired: float = 1.0 - minf(1.0, c.stamina / 100.0)
	var lv: Vector3 = c.torso.linear_velocity
	var moving := minf(1.0, Vector2(lv.x, lv.z).length() / 3.0)
	return (0.008 + 0.045 * (1.0 - draw) + 0.03 * minf(1.0, maxf(0.0, hold_t - 1.0) / 2.0) + 0.03 * tired + 0.03 * moving) * (1.0 if c.state == "stand" else 2.0) / steady

## The crossbow's string and bolt: `k` 0 just shot (the string slack at the prod, no bolt) to
## 1 cocked and loaded. In between the free off hand works the string back to the latch.
func _show_cock(w: Weapon, c, k: float) -> void:
	var vs: float = w.vs
	var latch_y := 15.0 * vs
	var prod_y := 18.0 * vs
	# Hand to the string at the prod (first fifth), haul it to the latch, lay the bolt (last fifth).
	var pull := clampf((k - 0.2) / 0.6, 0.0, 1.0)
	var sy := lerpf(prod_y, latch_y, pull * pull * (3.0 - 2.0 * pull))
	if k < 1.0 and c.weapons.L == null and c.arm.L.fore.function() > 0.2:
		c.off_goal = w.global_transform * Vector3(0, sy if k > 0.2 else prod_y, 0.0)
	if Fx.current == null or Fx.current.headless:
		return
	var vis: Node3D = w.get_node_or_null("CockVis")
	if vis == null:
		var bolt := Items.visual("pot_bolt")
		vis = _cords_node(w, bolt)
		vis.name = "CockVis"
		bolt.basis = Basis(Vector3(1, 0, 0), -PI / 2.0)   # its nose (+z) up the stock (+y)
	# The voxel string is the cocked one; while cocking it is drawn by the cords instead.
	_set_cords(vis, Vector3(-7.0 * vs, latch_y, 0), Vector3(7.0 * vs, latch_y, 0), Vector3(0, sy, 0))
	(vis.get_child(0) as Node3D).visible = k < 1.0
	(vis.get_child(1) as Node3D).visible = k < 1.0
	var bolt_n: Node3D = vis.get_child(2)
	bolt_n.visible = k >= 0.85
	bolt_n.position = Vector3(0, latch_y + 0.17, 0.04)
	w.set_string_hidden(k < 1.0)

## What a bow's drawing asks of its design's voxels (each step of a bowman: the string's ends and the nock in _show_draw, the length of the pull in _draw_bow), worked out
## once and kept on the bow: [the voxels they were worked out of, how many, the span of their heights, the lowest and the highest height of the leather behind the stave
## (2 and 18 where there is none), how far back it reaches]. A weapon's design is its own copy (Weapon.setup) and its voxels are never changed in it; the same array
## and the same count mean the same answers. (Worked out each step, a bow's hundred voxels were a hundred thousand instructions a step for each bowman.)
## What a bow is by its blocks (BowDesign.stats), kept on the bow as `_bow_geo` is: the very answer again while its design is the same array of as many voxels, worked out anew when a block
## comes off it (a limb chipped in a fight shoots the weaker for it).
func _bow_stats(w: Weapon) -> Dictionary:
	var vx: Array = w.design.voxels
	var g: Array = w.bow_stats
	if not g.is_empty() and is_same(g[0], vx) and g[1] == vx.size():
		return g[2]
	var b := BowDesign.stats(w.design)
	w.bow_stats = [vx, vx.size(), b]
	return b

func _bow_geo(w: Weapon) -> Array:
	var vx: Array = w.design.voxels
	var g: Array = w.bow_geo
	if not g.is_empty() and is_same(g[0], vx) and g[1] == vx.size():
		return g
	var ys := []
	for v in vx:
		ys.append(v[1])
	var span: int = int(ys.max()) - int(ys.min())
	var ys2 := []
	var sx := 0.0
	for v in vx:
		if v[3] == "leather" and v[0] < 0:
			ys2.append(v[1])
			sx = minf(sx, v[0])
	g = [vx, vx.size(), span, (ys2.min() if not ys2.is_empty() else 2), (ys2.max() if not ys2.is_empty() else 18), sx]
	w.bow_geo = g
	return g

func _tip(w: Weapon) -> Array:
	var top := -999
	for v in w.design.voxels:
		top = maxi(top, int(v[1]))
	var q := w.global_transform.basis.get_rotation_quaternion()
	return [w.global_transform * Vector3(0, (top + 1) * w.vs, 0), q * Vector3.UP]

## The drawn bow (weaponFx.js showDraw): the string pulled back to the nock with an arrow laid
## on it, and the off hand there pulling. The stave runs up the bow's y, the string on its -x
## side, the arrow flies out along +x.
func _show_draw(w: Weapon, c, d: float) -> void:
	var vs: float = w.vs
	var geo := _bow_geo(w)
	var sx: float = geo[5]
	var y0: float = geo[3] * vs
	var y1: float = geo[4] * vs
	sx *= vs
	var pull := sx - d * 7.0 * vs
	var ym := (y0 + y1) * 0.5
	var nock := Vector3(pull, ym, 0)
	c.off_goal = w.global_transform * nock
	if Fx.current == null or Fx.current.headless:
		return
	var want := _nock_type(w, c)
	var vis: Node3D = w.get_node_or_null("DrawVis")
	if vis != null and String(vis.get_meta("arrow", "")) != want:
		w.remove_child(vis)   # (another arrow is picked: the one on the string is made anew)
		vis.queue_free()
		vis = null
	if vis == null:
		vis = _cords_node(w, Items.visual(want))
		vis.name = "DrawVis"
		vis.set_meta("arrow", want)
		var ar: Node3D = vis.get_child(2)
		ar.basis = Basis(Vector3.UP, PI / 2.0)   # its nose (+z) along the shot (+x)
	vis.visible = d > 0.0
	if d <= 0.0:
		return
	_set_cords(vis, Vector3(sx, y0, 0), Vector3(sx, y1, 0), nock)
	(vis.get_child(2) as Node3D).position = Vector3(pull + 0.3, ym, 0)

## The arrow a bow looses now: the one picked from the bag (ARROWS) if there is one, else its own
## gem's, else a plain one.
func _nock_type(w: Weapon, c) -> String:
	var pick: String = c.arrow_pick if c != null and c.get("arrow_pick") != null else ""
	if pick != "" and ARROWS.has(pick):
		return String(ARROWS[pick])
	var gem = w.design.get("gem")
	return ("pot_arrow_" + str(gem)) if gem != null and Items.TYPES.has("pot_arrow_" + str(gem)) else "pot_arrow"

## Two cords from the string's ends to the nock, and (third child) what lies on the string.
func _cords_node(w: Weapon, load_vis: Node3D) -> Node3D:
	var vis := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.91, 0.82)
	mat.roughness = 0.9
	for i in 2:
		var cm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.014, 0.014, 1.0)
		bm.material = mat
		cm.mesh = bm
		cm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		vis.add_child(cm)
	load_vis.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vis.add_child(load_vis)
	vis.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	w.add_child(vis)
	return vis

func _set_cords(vis: Node3D, a: Vector3, b: Vector3, nock: Vector3) -> void:
	for i in 2:
		var end: Vector3 = a if i == 0 else b
		var seg := nock - end
		var cord: MeshInstance3D = vis.get_child(i)
		var l := maxf(0.01, seg.length())
		var z := seg / l
		var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
		cord.transform = Transform3D(Basis(x, z.cross(x), z * l), end + seg * 0.5)

## A crossbow (weaponFx.js shoot, extended): after each bolt the string is cocked again, the
## off hand hauling it back from the prod to the latch while the bolt is laid in, and only then
## can it shoot. A player shoots where the crosshair is, allowing for the drop; a bot at its man.
const CROSSBOW_RELOAD := 2.2
func _crossbow(e: Dictionary, w: Weapon, thrust: float, dt: float, inp := {}) -> void:
	var c = e.f
	var reload: float = maxf(0.0, w.get_meta("reload", 0.0) - dt)
	w.set_meta("reload", reload)
	_show_cock(w, c, 1.0 - reload / CROSSBOW_RELOAD if reload > 0.0 else 1.0)
	if thrust < 0.6 or reload > 0.0:
		return
	var td := _tip(w)
	w.set_meta("reload", CROSSBOW_RELOAD)
	var tgt = m.nearest_enemy(e)
	var aim: Vector3 = bot_aim(e, tgt.f, td[0], BOLT_SPEED, 0.012) if tgt else td[0] + td[1] * 8.0
	var start: Vector3 = td[0]
	if (e.kind == "local" or e.kind == "remote") and inp.get("aimAt") is Vector3:
		aim = inp.aimAt
		start = _on_sight(start, inp)
	var bolt: Dictionary = m.items.throw_flat("pot_bolt", start, aim, c, BOLT_SPEED)
	bolt.power = 1.0
	m.sfx("clang", td[0], 0.4)
	c.stamina = maxf(0.0, c.stamina - 8.0)

func _flame(e: Dictionary, w: Weapon, thrust: float, dt: float) -> void:
	var c = e.f
	var reload: float = maxf(0.0, w.get_meta("reload", 0.0) - dt)
	w.set_meta("reload", reload)
	if thrust < 0.6 or reload > 0.0:
		return
	w.set_meta("reload", 0.35)
	var fuel: int = int(w.get_meta("fuel", 12)) - 1
	w.set_meta("fuel", fuel)
	if fuel < 0:
		w.set_meta("reload", 2.0)
		return
	var td := _tip(w)
	var tip: Vector3 = td[0]
	var dir: Vector3 = td[1]
	var zp := tip + dir * 0.9
	add_zone("fire", Vector3(zp.x, 0.05, zp.z), 0.9, 1.6, c)
	for o in m.entities:
		var oc = o.f
		if oc == c or not oc.alive:
			continue
		for part in oc.parts:
			if part.severed:
				continue
			var along := clampf((part.global_position - tip).dot(dir), 0.0, 1.8)
			var at := tip + dir * along
			if at.distance_to(part.global_position) < 0.22 * oc.S:
				m.add_spot(oc, part, "fire", 3.0, c, at)
	burst(tip + dir * 0.4, Color(1.0, 0.6, 0.15), 10, 2.0, 0.4, 0.04, -0.2)
