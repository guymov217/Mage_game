extends RefCounted
## The map's own fixtures, moving lamp spells and actual burning matter.
## Renderer light pools disappear on low FX and cannot steer these spells.
const Fixtures := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Shade := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const UP := Vector3.UP


static func sources(c: Node) -> Array:
	var found := []
	for lamp: OmniLight3D in c.lamps:
		if is_instance_valid(lamp) and not lamp.is_queued_for_deletion() and c.court.is_ancestor_of(lamp) and lamp.is_visible_in_tree() and not lamp.light_negative and lamp.light_energy>0.0:
			found.append({"kind":"lamp","body":lamp,"at":lamp.global_position,"lux":lamp.light_energy,"index":0})
	if is_instance_valid(Matter.current):
		for fire: Dictionary in Matter.current.surface.fires.values():
			if is_instance_valid(fire.body) and not fire.body.is_queued_for_deletion() and c.court.is_ancestor_of(fire.body) and not fire.body.broken:
				found.append({"kind":"fire","body":fire.body,"at":fire.at+UP*0.11,"lux":float(c.cfg.fire_lux),"index":0})
	for other: Node in c.home._alive():
		if other==c or other.retired or other.spec.subject!="light" or not other.has_method(&"glows"):
			continue
		var i := 0
		for g: Dictionary in other.glows():
			if float(g.e)>0.03:
				found.append({"kind":"spell","body":other,"at":g.at,"lux":g.e,"index":i})
			i += 1
	return found


static func visible(c: Node, row: Dictionary, origin: Vector3, reach: float) -> bool:
	var a: Vector3 = row.at
	if not a.is_finite() or origin.distance_to(a)>reach or Shade._blocked(c,a):
		return false
	return c.sees(origin,a) and not Shade._smoke(c,origin,a)


static func brightest(c: Node, origin: Vector3, reach: float, nearest := false) -> Array:
	var rows := []
	for row: Dictionary in sources(c):
		if visible(c,row,origin,reach):
			row["rank"] = -origin.distance_to(row.at) if nearest else float(row.lux)
			rows.append(row)
	rows.sort_custom(func(a,b): return float(a.rank)>float(b.rank))
	return rows


## A pipe follows one real source. Losing it never retargets another lamp.
static func current(c: Node, start: Dictionary, origin: Vector3, reach: float) -> Dictionary:
	if not start.is_empty() and is_instance_valid(start.body):
		for row: Dictionary in sources(c):
			if row.body==start.body and row.index==start.index and row.kind==start.kind and visible(c,row,origin,reach):
				return row
	return {}
