extends RefCounted
## A charged route belongs to mist, never to a wet boot. Every link
## checks both ends, every intervening sample and the solid sightline.
const Mix := preload("res://scripts/spells/spell_mix.gd")
const UP := Vector3.UP


static func _inside(c: Node, banks: Array, mixes: Array, p: Vector3) -> bool:
	for v: Dictionary in c.court.matter.clouds:
		if p.distance_to(v.centre) < float(v.radius) * float(v.density):
			return true
	for n: Node in banks:
		if n.retired:
			continue
		match n.spec.subject + "+" + n.spec.payload:
			"fire+water":
				if n.cloud != null and n.cloud.at_point(p) > 0.0:
					return true
			"water+fire":
				if n.mist != null and n.mist.at_point(p) > 0.0:
					return true
				for v: Dictionary in n.vents:
					if n._live(v) and p.distance_to(Geometry3D.get_closest_point_to_segment(p, v.at, v.at + UP * n._high(v))) < float(n.cfg.column_m):
						return true
			"air+earth":
				var wall: Dictionary = n.curtain
				if not wall.is_empty() and p.y >= float(wall.at.y):
					if n.obscures(p - wall.dir * 0.53, p + wall.dir * 0.53):
						return true
			"fire+shadow":
				for e: Dictionary in n.banks:
					if not e.drowned and n.age > e.lit and n._in_bank(e,p,0.0):
						return true
			"air+shadow":
				for e: Dictionary in n.banks:
					if n._inside(e,p):
						return true
			# Night Flue is actual smoke. The airborne moon and a room
			# with its lamps snuffed out only block vision. The named
			# Eclipse dome is checked independently below.
			"shadow+lightning", "shadow+levitation", "size+shadow", "time+shadow", "gravity+shadow", "sound+shadow", "space+shadow", "illusion+shadow":
				if n.obscures(p, p + UP * 0.001):
					return true
			"metal+shadow":
				# It is the black dust, not the underlying iron.
				for q: Dictionary in n.shrouds.values():
					if n.age<float(q.end) and q.at.distance_to(p)<float(q.r) and n.sees(q.at,p):
						return true
	for n: Node in mixes:
		for v: Dictionary in n.active:
			var t := float(n.age) - float(v.born)
			if t >= 0.0 and float(v["until"]) > n.age and Mix.field_obscures(n.kind, v, t, n.cfg, p, p+UP*0.001):
				return true
	var party := c.court.get_node_or_null("PartyMagic") as Node
	if is_instance_valid(party) and is_instance_valid(party.lab):
		var dome = party.lab.perception
		return dome != null and dome.kind == "shadow" and dome._active() and dome._inside(p)
	return false


static func volumes(c: Node) -> Array:
	var mixes := []
	var spells := c.court.get_node_or_null("DuelSpells") as Node
	if is_instance_valid(spells):
		for n: Node in spells.get_children():
			if n is Mix and n.kind in ["steam_cloud", "steam_lane"]:
				mixes.append(n)
	return [c.home._alive(), mixes]


static func linked(c: Node, pool: Array, a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	if d > float(c.cfg.range_m) or not c.sees(a, b):
		return false
	var n := maxi(1, ceili(d / 0.11))
	for i: int in n + 1:
		if not _inside(c, pool[0], pool[1], a.lerp(b, i / float(n))):
			return false
	return true
