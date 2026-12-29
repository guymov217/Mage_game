extends RefCounted
## Shared floor lighting for shadow orders. Fixture identity comes from
## Snuffer. Ignore camera fill, the FX quality pool and HUD light.
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP
const KEY := &"ord_dark_fixtures"
const FIRE := &"ord_dark_sources"
const SCREENS := &"ord_dark_screens"
const VOLUMES := ["fire+water", "water+fire", "levitation+water", "air+ice", "ice+air",
	"air+earth", "fire+shadow", "air+shadow", "shadow+air", "blades+shadow", "size+shadow",
	"levitation+shadow", "shadow+levitation", "shadow+lightning", "metal+shadow",
	"time+shadow", "gravity+shadow", "sound+shadow", "space+shadow", "illusion+shadow", "alchemy+shadow",
	"nature+shadow", "beasts+shadow"]


static func remains(court: Courtyard, at: Vector3, r: float) -> Array:
	var out := []
	var bodies := Growth.bodies()
	var d := court.get_node_or_null("CreatureDirector") as CreatureDirector
	if is_instance_valid(d):
		for dead: Creature in d.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	for f: Fighter in bodies:
		if not is_instance_valid(f) or not court.is_ancestor_of(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or (not p.severed and (f.alive or p != f.torso)):
				continue
			var q := {"part":p,"piece":null}
			var point := Hands.position(q)
			if point.is_finite() and point.distance_to(at) <= r:
				q["at"] = point
				q["dist"] = point.distance_squared_to(at)
				out.append(q)
	out.sort_custom(func(a,b): return float(a.dist) < float(b.dist))
	return out


static func stock(court: Courtyard, at: Vector3) -> bool:
	return not remains(court, at, float(Tuning.value("lab.wraith").stock_m)).is_empty()


static func _sources(c: Node) -> Array:
	var frame := Engine.get_physics_frames()
	var cache: Dictionary = c.court.get_meta(FIRE,{})
	if cache.get("frame",-1) == frame:
		return cache.rows
	var out := []
	if is_instance_valid(c.court.matter):
		for p: Dictionary in c.court.matter.surface.fires.values():
			if is_instance_valid(p.body) and not p.body.broken and not p.get("lightless",false):
				out.append([p.at,2.5,4.14])
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not is_instance_valid(f.torso) or not c.court.is_ancestor_of(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			for s: Dictionary in p.spots:
				if s.kind == "fire" and float(s.t) > 0.0 and not s.get("lightless",false):
					out.append([Fire.spot_world(p,s),1.52,2.31])
		if f is Creature or not ClothLayer.on():
			continue
		for s: ClothSurface in ClothLayer.surfaces_of(f):
			if not s.live() or s.p.missing or s.p.severed:
				continue
			for front: Dictionary in s.fronts:
				if float(front.t_left) > 0.0 and not front.get("lightless",false):
					var parent: Node3D = s.mi if s.hat != null else s.p
					if is_instance_valid(parent):
						out.append([parent.to_global(front.c),1.64,2.57])
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.in_flight() and p.school == "light":
			out.append([p.pos,2.8,3.13])
	for other: Node in c.home._alive():
		if other.retired or (other.spec.subject != "light" and other.spec.payload != "light") or not other.has_method(&"glows"):
			continue
		for g: Dictionary in other.glows():
			out.append([g.at,float(g.e),float(g.r)])
	c.court.set_meta(FIRE,{"frame":frame,"rows":out})
	return out


# Camera concealment is not an optical obstacle. In particular a moss
# coat asks for this same light sample, including on another wearer.
# Cache the candidate list once, never the result for a moving ray.
static func _screened(c: Node, a: Vector3, b: Vector3) -> bool:
	var lab: Variant = c.home.lab()
	if is_instance_valid(lab):
		var dome: Variant = lab.perception
		if dome!=null and dome.kind == "shadow" and dome._active() and dome._inside(a):
			return true
	var frame := Engine.get_physics_frames()
	var cache: Dictionary = c.court.get_meta(SCREENS,{})
	if int(cache.get("frame",-1)) != frame:
		var screens := []
		for other: Node in c.home._alive():
			if other.retired:
				continue
			var pair: String = other.spec.subject + "+" + other.spec.payload
			var volume := other
			if pair in ["chaos+size","size+chaos","shadow+chaos"]:
				if not is_instance_valid(other.actor):
					continue
				volume = other.actor
				pair = volume.spec.subject + "+" + volume.spec.payload
			# Dusk adds a real puff on top of any smoke from its child.
			if pair in VOLUMES or pair == "chaos+shadow":
				screens.append(volume)
		cache = {"frame":frame,"screens":screens}
		c.court.set_meta(SCREENS,cache)
	for obstacle: Node in cache.screens:
		if not is_instance_valid(obstacle) or obstacle.is_queued_for_deletion() or obstacle.retired:
			continue
		# A viewer can look out of the crown. Light reaching the sampled
		# ground travels the opposite way, from the fixture into the leaves.
		if obstacle.spec.subject=="nature" and obstacle.spec.payload=="shadow":
			if obstacle.obscures(b,a) or obstacle.obscures(a,b):
				return true
		elif obstacle.obscures(a,b):
			return true
	return false


static func _add(c: Node, sample: Dictionary, at: Vector3, pos: Vector3, energy: float, radius: float) -> void:
	var gap := at.distance_to(pos)
	if radius <= 0.0 or energy <= 0.0 or gap >= radius:
		return
	var dim := clampf(1.0 - gap / radius,0.0,1.0)
	var power := minf(1.0,energy * dim * dim)
	if power <= 0.002 or not c.sees(at,pos) or (gap > 0.05 and _screened(c,at,pos)):
		return
	if is_instance_valid(c.court.matter) and c.court.matter.obscures(at,pos):
		return
	if power > float(sample.peak):
		sample.peak = power
		sample.at = pos
	sample.level = minf(1.0,float(sample.level) + power)


static func sample(c: Node, spot: Vector3) -> Dictionary:
	var out := {"level":0.0,"peak":0.0,"at":Vector3.INF}
	if not spot.is_finite() or not is_instance_valid(c.court):
		return out
	var at := spot + UP * 0.085
	var cache: Dictionary = c.court.get_meta(KEY,{})
	var tick := Engine.get_physics_frames()
	if tick >= int(cache.get("until",-1)) or int(cache.get("kids",-1)) != c.court.get_child_count():
		cache = {"until":tick + 32,"kids":c.court.get_child_count(),"lamps":Lamps.fixtures(c.court)}
		c.court.set_meta(KEY,cache)
	for lamp: Light3D in cache.lamps:
		if not is_instance_valid(lamp) or not lamp.is_visible_in_tree() or lamp.light_negative:
			continue
		var loc: Vector3 = lamp.global_position
		if lamp is SpotLight3D:
			if -lamp.global_basis.z.dot(loc.direction_to(at)) < cos(deg_to_rad(lamp.spot_angle)):
				continue
			_add(c,out,at,loc,lamp.light_energy,lamp.spot_range)
		else:
			_add(c,out,at,loc,lamp.light_energy,lamp.omni_range)
	for row: Array in _sources(c):
		_add(c,out,at,row[0],row[1],row[2])
	return out


static func lux(c: Node, at: Vector3) -> float:
	return float(sample(c,at).level)


static func unlit(c: Node, at: Vector3) -> bool:
	return lux(c,at) < Tuning.f("combo.night_vine.max_lux")
