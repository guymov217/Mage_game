extends RefCounted
## Both thaws turn ice to real water. Only the fireball melts its surroundings.
## The shard may remove individual links from an ice case without releasing
## the rest of it or wetting anyone nearby.
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")
const Rime := preload("res://scripts/duel/pairs/rime.gd")
const UP := Vector3.UP


static func live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


static func wash(c: Node, f: Fighter, p: VoxelPart, at: Vector3, wet: float) -> float:
	if not live(p) or not is_instance_valid(f) or not f.alive:
		return 0.0
	var ice := p.frozen_until > VoxelPart.clock() or p.spots.any(func(s): return s.kind == "frost")
	for other in c.home._alive():
		if other == c or not other is Forms:
			continue
		var shell: Rime = other.frozen(f)
		if shell != null and p in shell.parts:
			ice = true
			shell.parts.erase(p)
			if shell.parts.is_empty():
				shell.done = true
				other.rimes.erase(shell)
				other.thawed(shell)
	p.frozen_until = 0.0
	p.spots = p.spots.filter(func(s): return s.kind != "frost")
	var added := 0.0
	if is_instance_valid(Matter.current):
		var m := Matter.current
		var before := float(m.read(p).wet)
		m.add_part(p,"cold",-1.5)
		m.add_part(p,"heat",-1.5)
		m.wet_part(p,maxf(0.0,wet-before))
		added = float(m.read(p).wet)-before
	if not f is Creature:
		Matter.douse_part(p)
		ClothLayer.soak(f,p,at,wet)
	if ice:
		# Only release the ordinary Ice slow. A root or a net is separate.
		if is_equal_approx(f.slow_factor,Tuning.f("matter.chill_slow")) and not f.parts.any(func(q): return live(q) and q.frozen_until > VoxelPart.clock()):
			f.slow_timer = 0.0
		c.note("unlocked",p.part_name)
	return added


static func pour(c: Node, at: Vector3, r: float) -> Dictionary:
	var floor_: Vector3 = c.ground(at,4.0)
	if not floor_.is_finite() or not c.sees(at+UP*0.07,floor_+UP*0.07):
		return {}
	var pool: Dictionary = c.home.water_floor.lay(floor_,r,float(c.cfg.pool_s))
	if not pool.is_empty():
		c.note("puddle",floor_)
	return pool


## The shared budget and the room's real damage route. A water burn chips
## the surface, without heat that would ignite clothing or a burning spot.
static func hit(c: Node, f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, kind: String) -> HitEvent:
	if not live(p) or not c.home.can_hit(f) or f == c.source:
		return null
	var dir: Vector3 = way.normalized() if way.length_squared() > 0.001 else c.flat_aim()
	if c.warded(f,dir,at,"ice" if kind == "stab" else "water"):
		return null
	var first: bool = not c.struck.has(f.get_instance_id())
	var h: HitEvent = c.blow(f,p,at,dir,float(c.budget)*k,"ice" if kind == "stab" else "water",kind)
	if h == null:
		return null
	h.set_meta(&"school_trial",true)
	if first:
		var flat := dir.slide(UP)
		if flat.length_squared() < 0.01:
			flat = c.flat_aim()
		c.pay_off(f,flat.normalized(),float(c.cfg.recoil_mps),{"kind":"smoulder","climb_s":0.1,"burn_s":0.12,"linger_s":0.2},"water")
	return h
