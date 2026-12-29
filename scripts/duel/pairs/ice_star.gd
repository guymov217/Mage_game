extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Water: FREEZING, by the ice. A shard goes in, and the water in it bursts out of the wound and sets in the same instant: a star
## of ice stands on him, spikes to every side. A spike that finds something solid nails him to it: a wall, a pillar, a wet floor. In the
## open it only locks the limb it sits on, and whoever he is thrown against gets the points as well. A star that hits stone stays there.
const GLASS := [Color("eafcff"), Color("b6f2ff"), Color("7fe3ff"), Color("4cc7f0")]
const DEEP := [Color("2a93c9"), Color("1f78ad"), Color("4cc7f0")]
var stars: Array = []                # {on: Lodged or null, at, out, spikes: [{d, far, nail}], t, life, k, f, stab: {}}
var mine := {}                       # the raised star on its stalk
var _tick := 0.0
var _grown := {}
var _shard_reply := {}


func release_look() -> Dictionary:
	return {"chunks": [GLASS[0], GLASS[2], DEEP[0]], "sparks": [GLASS[0]], "shape": "shard", "light": GLASS[2], "n": 20}


func busy() -> bool:
	return not _shard_reply.is_empty() or age < 0.4 or not stars.is_empty() or not mine.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	throw_body("ice", budget * float(cfg.shard_k), _stabbed.bind(1.0), _shard.bind(1.0))
	cue("shard_out", ev.tip)


func burst() -> void:
	for s in 3:
		throw_body("ice", budget * float(cfg.shard_k) / 2.2, _stabbed.bind(0.6), _shard.bind(0.6), ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1)))
	cue("shard_out", ev.tip)


func beam() -> void:
	super()
	cue("shard_out", ev.tip)


## A hedge of crossed spikes that leans at the foe. It does not stop a shot: it breaks under it. It stops legs.
func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		_stand(foot, (flat_aim() * 0.75 + UP).normalized(), float(cfg.hedge_k), spec.duration_s, 0.03 * stars.size())
	cue("ice_grow", spot_ahead())


## Spikes shoot out of the floor in a crown round him, leaning outward.
func nova() -> void:
	var c := feet_point()
	for q: int in 2:
		for foot: Vector3 in ring(7 + 5 * q, spec.radius_m * (0.42 + 0.36 * q), Vector3.INF, 0.3 * q):
			_stand(foot, ((foot - c).slide(UP).normalized() * 1.1 + UP).normalized(), 0.85, float(cfg.crown_s), 0.09 * q)
	for w: Array in near(c + UP * 0.5, spec.radius_m):
		var f: Fighter = w[0]
		var way := (f.torso.global_position - c).slide(UP).normalized()
		if not warded(f, way, (w[2] as VoxelPart).global_position, "ice"):
			var limb := leg(f)
			blow(f, limb, limb.global_position - way * limb.half_ext.z, way + UP * 0.4, budget * 0.6, "ice", "stab")
			_star_on(f, limb, limb.global_position - way * limb.half_ext.z, -way, 0.6)
	cue("ice_grow", c)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("ice_grow", spot)


## A great star on a stalk. It swells, and then every spike of it flies.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		mine = {"at": spot + UP * float(cfg.mine_up_m), "foot": spot, "t": 0.0}
		cue("ice_grow", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if get_meta(&"rolled_receipt","")=="ice+chaos" and trial_id>0:
			# Consume this mantle here. The shard flies next step, after
			# the incoming hit queue has left the wizard.
			coat = 0.0
			note("shed",age)
			_shard_reply = coat_hit(h,part.global_position)
			return
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		cue("ice_crack", part.global_position)
		var way := (-h.velocity).normalized()
		for i in 3:
			_spike_shot(part.global_position + way * 0.5, way.rotated(UP, 0.14 * (i - 1)), 0.25))
	cue("ice_grow", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the star

func _stabbed(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var at: Vector3 = hit.at
	var out: Vector3 = hit.get("normal", -p.vel.normalized())
	cue("ice_crack", at)
	splash(at, out, roundi(14 * k), 4.2, 0.1, GLASS, 0.0, 1.0)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null and home.can_hit(f):
		var way := p.vel.normalized() if p.vel.length() > 0.1 else ev.aim_dir
		_star_on(f, hit.part, at, -way, k)
		pay_off(f, way.slide(UP), float(cfg.recoil_mps) * sqrt(k), {"kind": "frost", "climb_s": 0.05, "burn_s": 0.6, "linger_s": 2.0, "top": 0.8}, "ice")
	else:
		_stand(at, out, k, float(cfg.stand_s), 0.0)
		note("stands", at)


## The spikes of one star: spread evenly over the ball, the ones that would go into the body left out.
func _spikes(out: Vector3, k: float, n: int) -> Array:
	var side := out.cross(UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(out)
	var list := [{"d": out, "far": float(cfg.spike_m) * k * 1.15, "nail": Vector3.INF}]
	for i in n - 1:
		var a := i * 2.39996
		var z := lerpf(0.72, -0.12, float(i) / maxi(1, n - 2))
		var r := sqrt(1.0 - z * z)
		list.append({"d": (out * z + side * cos(a) * r + up * sin(a) * r).normalized(), "far": float(cfg.spike_m) * k * (0.72 + 0.4 * rnd(i, cast_id)), "nail": Vector3.INF})
	return list


func _star_on(f: Fighter, part: VoxelPart, at: Vector3, out: Vector3, k: float) -> void:
	var on := Lodged.new(f, part, at, out)
	var secs := float(cfg.lock_s) * lerpf(0.7, 1.0, k)
	var s := {"on": on, "at": at, "out": out, "spikes": _spikes(out, k, int(cfg.spikes_n)), "t": 0.0, "life": float(cfg.star_s) * k, "k": k, "f": f, "stab": {}, "wait": 0.0}
	stars.append(s)
	note("starred", f)
	freeze(f, _limb(f, part), secs, at)
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * k * home.room.dazes(f))
	_nail(s, secs)


## The limb it sits on and the next one out from the trunk.
func _limb(f: Fighter, part: VoxelPart) -> Array:
	if f is Creature:
		return [part]
	var best: VoxelPart = null
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and p != part and not p.severed and p != f.head and p != f.torso:
			if best == null or p.global_position.distance_to(part.global_position) < best.global_position.distance_to(part.global_position):
				best = p
	return [part, best] if best != null else [part]


## Every spike that finds stone within its reach is fast in it, and he with it. On a wet floor the star reaches down to his boots.
func _nail(s: Dictionary, secs: float) -> void:
	var f: Fighter = s.f
	var from: Vector3 = s.on.at()
	var space := get_world_3d().direct_space_state
	for q: Dictionary in s.spikes:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (q.d as Vector3) * float(q.far) * float(cfg.nail_k), VoxelPart.LAYER_WORLD))
		if not hit.is_empty():
			q.nail = hit.position
			q.far = from.distance_to(hit.position)
	var foot := ground(f.torso.global_position)
	if foot.is_finite() and home.soaked(foot):
		s.spikes.append({"d": (foot - from).normalized(), "far": from.distance_to(foot), "nail": foot})
		note("wet_floor", foot)
	var nails: Array = s.spikes.filter(func(q): return (q.nail as Vector3).is_finite())
	if not nails.is_empty() and not s.has("held") and hold(f, foot if foot.is_finite() else f.torso.global_position, secs, {"limbs": [s.on.part], "strands": 0}) != null:
		s["held"] = true
		note("nailed", nails[0].nail)
		cue("ice_grow", nails[0].nail)


## A star with its foot in the floor or in a wall.
func _stand(at: Vector3, out: Vector3, k: float, life: float, wait: float) -> void:
	if stars.size() < int(cfg.stars_max):
		stars.append({"on": null, "at": at, "out": out, "spikes": _spikes(out, k, int(cfg.stand_n)), "t": 0.0, "life": life, "k": k, "f": null, "stab": {}, "wait": wait})
		home.scar.mark(at, 0.5 * k, "frost")


func _return_shard(reply: Dictionary) -> void:
	if not is_instance_valid(source) or not source.alive or reply.beast==0:
		return
	for f: Fighter in others():
		if not coat_from(f,reply) or _allied_summon(f) or not is_instance_valid(f.torso):
			continue
		var origin: Vector3 = reply.at
		var way := origin.direction_to(f.torso.global_position)
		var at := origin+way*0.5
		if way.is_zero_approx() or not sees(origin,at):
			return
		var shard := throw_body("ice",budget*0.25,_answer_contact.bind(reply),_shard.bind(0.55),at,way,float(cfg.spike_mps))
		if shard!=null:
			# The first surface owns the only blow. A crossing bystander
			# can stop the shard but cannot inherit the return.
			shard.hits = 1
		return


func _answer_contact(p: SolidPieces.Piece,hit: Dictionary,reply: Dictionary) -> void:
	if retired or not hit.get("first",false) or p.cast!=cast_id or p.caster!=source or p.get_meta(&"unique_pair")!=self:
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false) or hit.get("curtain",false):
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not coat_from(f,reply) or not home.can_hit(f) or _allied_summon(f) or not is_instance_valid(part) or part.fighter!=f:
		return
	if warded(f,hit.dir,hit.at,"ice") or blow(f,part,hit.at,hit.dir,budget*0.25,"ice","stab")==null:
		return
	_stabbed(p,hit,0.5)


func work(dt: float) -> void:
	if not _shard_reply.is_empty():
		var reply := _shard_reply
		_shard_reply = {}
		_return_shard(reply)
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_feed(jet)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_stand(at, UP, 1.25, float(cfg.stand_s), 0.0)
		var limb := leg(f)
		blow(f, limb, limb.global_position - UP * limb.half_ext.y * 0.7, UP + flat_aim() * 0.3, budget * 0.8, "ice", "stab")
		_star_on(f, limb, limb.global_position, UP, 1.0)
		pay_off(f, UP * 0.5 + flat_aim(), float(cfg.recoil_mps), {"kind": "frost", "climb_s": 0.05, "burn_s": 0.6, "linger_s": 2.0, "top": 0.5}, "ice")
		cue("ice_grow", at)
	if not mine.is_empty():
		_mine(dt)
	for s: Dictionary in stars.duplicate():
		_live_star(s, dt)


func _live_star(s: Dictionary, dt: float) -> void:
	if float(s.wait) > 0.0:
		s.wait = float(s.wait) - dt
		return
	s.t = float(s.t) + dt
	if float(s.t) > float(s.life) or retired:
		_shatter(s, "time")
		return
	if s.on != null:
		if not s.on.holds() or not s.f.alive:
			_shatter(s, "gone")
			return
		# Thrown against something, or against somebody: the points go in.
		if float(s.t) > 0.12 and fposmod(float(s.t), 0.05) < dt:
			var v: Vector3 = s.f.torso.linear_velocity.slide(UP)
			if v.length() > float(cfg.thrown_mps) and not s.has("held"):
				var at: Vector3 = s.on.at()
				if not sees(at, at + v.normalized() * float(cfg.spike_m) * 1.2):
					note("pinned", at)
					blow(s.f, s.on.part, at, v.normalized(), budget * float(cfg.pin_k), "ice", "stab")
					_nail(s, float(cfg.lock_s))
		return
	for who: Fighter in others():
		var id := who.get_instance_id()
		if s.stab.has(id) or DuelDodge.passing(who):
			continue
		for q: Dictionary in s.spikes:
			var tip: Vector3 = (s.at as Vector3) + (q.d as Vector3) * float(q.far) * 0.75
			var part := brushes(who, tip, float(cfg.prick_m))
			if part != null:
				s.stab[id] = true
				var way := (who.torso.global_position - (s.at as Vector3)).slide(UP).normalized()
				if not warded(who, way, tip, "ice"):
					note("ran_on_it", who)
					blow(who, part, tip, way, budget * float(cfg.prick_k), "ice", "stab")
					freeze(who, _limb(who, part), float(cfg.lock_s) * 0.5, tip)
					pay_off(who, way, float(cfg.recoil_mps) * 0.7, {"kind": "frost", "climb_s": 0.05, "burn_s": 0.4, "linger_s": 1.4, "top": 0.6}, "ice")
					cue("ice_crack", tip)
				break


func _shatter(s: Dictionary, why: String) -> void:
	stars.erase(s)
	var at: Vector3 = s.at if s.on == null else (s.on.at() if s.on.holds() else s.at)
	for q: Dictionary in s.spikes:
		for j in 2:
			fling(at + (q.d as Vector3) * float(q.far) * (0.35 + 0.4 * j), (q.d as Vector3) * 2.0 + UP * 1.2, 0.12, GLASS[j], 0.0, 1.2, 1.0)
	if why != "gone" or s.on == null:
		home.play("ice_crack", at, cast_id + stars.size())


## The Beam feeds one star: slivers run into it, and it grows as long as it is fed.
func _feed(jet: Dictionary) -> void:
	var f: Fighter = jet.hit.get("fighter")
	var k := float(cfg.beam_every_s) / spec.duration_s
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false):
		blow(f, jet.hit.part, jet.to, jet.dir, budget * float(cfg.beam_k) * k, "ice", "stab")
		var mine_: Array = stars.filter(func(s): return s.f == f)
		if mine_.is_empty():
			_star_on(f, jet.hit.part, jet.to, -jet.dir, 0.4)
			pay_off(f, (jet.dir as Vector3).slide(UP), float(cfg.recoil_mps) * 0.7, {"kind": "frost", "climb_s": 0.05, "burn_s": 0.4, "linger_s": 1.4, "top": 0.8}, "ice")
		else:
			_swell(mine_[0], k)
	elif not jet.hit.is_empty() and not jet.hit.get("ward", false):
		var here: Array = stars.filter(func(s): return s.f == null and (s.at as Vector3).distance_to(jet.to) < 0.7)
		if here.is_empty():
			_stand(jet.to, jet.hit.get("normal", -jet.dir), 0.4, float(cfg.stand_s), 0.0)
		else:
			_swell(here[0], k)
	if fposmod(held, 0.45) < float(cfg.beam_every_s):
		cue("shard_out", jet.to)


func _swell(s: Dictionary, k: float) -> void:
	if float(s.k) < float(cfg.star_max_k):
		s.k = float(s.k) + k * 1.4
		s.life = float(s.life) + k
		for q: Dictionary in s.spikes:
			if not (q.nail as Vector3).is_finite():
				q.far = float(q.far) + float(cfg.spike_m) * k * 1.4


func _mine(dt: float) -> void:
	mine.t = float(mine.t) + dt
	if float(mine.t) < float(cfg.mine_s) and not retired:
		return
	var at: Vector3 = mine.at
	mine = {}
	note("burst")
	cue("ice_crack", at)
	splash(at, UP, 30, 5.0, 0.16, GLASS, 0.0, 1.0)
	var f := foe()
	var way := at.direction_to(f.torso.global_position) if f != null else flat_aim()
	for i in int(cfg.mine_n):
		var a := i * 2.39996
		var d := Vector3(cos(a), lerpf(0.35, -0.35, float(i) / int(cfg.mine_n)), sin(a)).normalized()
		_spike_shot(at + d * 0.35, d, 0.3)
	for i in 3:       # (its longest spikes point at whoever stood nearest while it grew)
		_spike_shot(at + way * 0.35, way.rotated(UP, 0.1 * (i - 1)), 0.4)


func _spike_shot(from: Vector3, dir: Vector3, k: float) -> void:
	throw_body("ice", budget * k, _stabbed.bind(k + 0.25), _shard.bind(0.55), from, dir, float(cfg.spike_mps))


func thawed(m: Rime) -> void:
	for s: Dictionary in stars.duplicate():
		if s.f == m.f and s.has("held"):
			for g: Node in get_children():
				if g is Grip and g.f == m.f:
					g.release("broken")


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for s: Dictionary in stars.duplicate():
		var c: Vector3 = s.at if s.on == null else s.on.at()
		if c.distance_to(at) < r + 0.3:
			stars.erase(s)
			note("melted", at)
			splash(c, UP, 12, 2.0, 0.12, [Color("5fc0e6"), Color("9fdcf2")], 0.0, 1.0)
	if not mine.is_empty() and at.distance_to(mine.at) < r + 0.4:
		mine = {}
		note("melted", at)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school in ["ice", "water", "fire"] or energy < 2.0:
		return
	for s: Dictionary in stars.duplicate():
		if s.on == null and (s.at as Vector3).distance_to(at) < r:
			note("broken", at)
			_shatter(s, "blow")
			return
	if not mine.is_empty() and at.distance_to(mine.at) < r:
		mine.t = float(cfg.mine_s)          # (struck, it goes off at once)


func ice_points() -> Array:
	return stars.map(func(s): return s.at if s.on == null else s.on.at())


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for s: Dictionary in stars:
		if s.on == null and near_flat(s.at, at, float(cfg.spike_m) * float(s.k)):
			return s.at
	return mine.foot if not mine.is_empty() and near_flat(mine.foot, at, 1.0) else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A long three-cornered shard with water shut up in its heart.
func _shard(_t: float, _v: float, k: float) -> Array:
	var out := []
	var s := by_size("shard_m") * k
	for i in 15:
		var u := i / 14.0
		var w := s * 0.16 * (1.0 - absf(u - 0.55) * 1.7)
		out.append(VoxelShape.cube(Vector3(0, 0, (u - 0.4) * s), maxf(0.05, w * 1.5), DEEP[i % 3], 0.0, 1.0, 1.0))
		for c in 3:
			var a := TAU * c / 3.0 + 0.5
			out.append(VoxelShape.cube(Vector3(cos(a) * w, sin(a) * w, (u - 0.4) * s), maxf(0.05, w * 1.2), GLASS[(i + c) % 3], 0.0, 1.0, 1.0))
	return out


func _needle(out: Array, at: Vector3, d: Vector3, far: float, grow: float, id: int) -> void:
	var n := maxi(3, int(far / 0.075))
	for i in n:
		var u := float(i) / (n - 1)
		if u > grow:
			break
		var w := lerpf(0.15, 0.035, u)
		out.append(VoxelShape.cube(at + d * far * u, w, GLASS[(i / 2 + id) % 4] if i > 1 else DEEP[id % 3], 0.0, 1.0, 1.0))


func paint(out: Array) -> void:
	for s: Dictionary in stars:
		if float(s.wait) > 0.0:
			continue
		var at: Vector3 = s.at if s.on == null else s.on.at()
		# (in the limb's frame: the star turns with the arm it sits on, but a spike that is fast in the wall stays where it is)
		var turn := Basis.IDENTITY
		if s.on != null:
			turn = Basis(Quaternion((s.out as Vector3).normalized(), s.on.out()))
		var grow := clampf(float(s.t) / 0.09, 0.0, 1.0)
		var id := 0
		for q: Dictionary in s.spikes:
			id += 1
			if (q.nail as Vector3).is_finite():
				_needle(out, at, at.direction_to(q.nail), at.distance_to(q.nail), grow, id)
				for j in 5:
					var a := TAU * j / 5.0
					out.append(VoxelShape.cube((q.nail as Vector3) + (Basis(Quaternion(UP, at.direction_to(q.nail))) * Vector3(cos(a), 0, sin(a))) * 0.11, 0.1, GLASS[j % 3], 0.0, 1.0, 1.0))
			else:
				_needle(out, at, turn * (q.d as Vector3), float(q.far), grow, id)
	if not trap.is_empty():
		for i in 8:
			var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
			_needle(out, trap.at + UP * 0.01, (d + UP * 0.05).normalized(), float(trap.r) * (0.55 + 0.4 * (i % 2)), 1.0, i)
	if not mine.is_empty():
		var u := clampf(float(mine.t) / float(cfg.mine_s), 0.0, 1.0)
		_needle(out, mine.foot, UP, float(cfg.mine_up_m), clampf(u * 4.0, 0.0, 1.0), 1)
		var shake := Vector3(sin(age * 60.0), 0, cos(age * 47.0)) * 0.02 * maxf(0.0, u * 3.0 - 2.0)
		for i in 22:
			var a := i * 2.39996
			var y := 1.0 - 2.0 * (i + 0.5) / 22.0
			var r := sqrt(1.0 - y * y)
			_needle(out, (mine.at as Vector3) + shake, Vector3(cos(a) * r, y, sin(a) * r), lerpf(0.15, float(cfg.spike_m) * 1.15, u), 1.0, i)
	if coat > 0.0:
		var n := 0
		for p: VoxelPart in source.parts:
			n += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var tr := p.global_transform.orthonormalized()
				for i in 3:
					var a := TAU * rnd(n * 3 + i, 1)
					var d := Vector3(cos(a), 0.35, sin(a)).normalized()
					_needle(out, tr * Vector3(d.x * p.half_ext.x, lerpf(-0.6, 0.6, i / 2.0) * p.half_ext.y, d.z * p.half_ext.z), tr.basis * d, 0.24, clampf(age * 5.0, 0.0, 1.0), n + i)
	if held >= 0.0:
		var hand := ev.caster.tip()
		var to: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		var hit := SpellPhysics.beam_contact(hand, to, source)
		if not hit.is_empty():
			to = hit.at
		var way := hand.direction_to(to)
		var far := hand.distance_to(to)
		for i in 9:
			var u := fposmod(i / 9.0 + age * 3.2, 1.0)
			var off := Vector3(sin(i * 2.4), cos(i * 3.1), sin(i * 1.3)) * 0.07
			_needle(out, hand + way * far * u + off, way, minf(0.5, far * (1.0 - u)), 1.0, i)
