extends "res://scripts/duel/pairs/floor_zone.gd"
## A jet wets a connected ribbon of real floor. Empty space, stairs too
## high to slide up, carpets and a closed partition all end the ribbon.
## Fire and ice interrupt the same cells that the hand reads and we draw.
var blocked := {}


func step(dt: float) -> void:
	for k: Vector2i in cells.keys():
		var c: Dictionary = cells[k]
		c.t += dt
		if float(c.t) >= float(c.life):
			cells.erase(k)
	for k: Vector2i in blocked.keys():
		if float(blocked[k]) <= float(cast.age):
			blocked.erase(k)


func _surface(p: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(p+UP*0.32,p-UP*0.36,cast.MASK)
	var h := cast.get_world_3d().direct_space_state.intersect_ray(ray)
	if h.is_empty() or h.normal.y < 0.62 or h.collider.get_meta("tag","") in ["rug","carpet"]:
		return Vector3.INF
	return h.position


## Draw a rounded strip, checking the centre line first, then the wet width.
## Repeated passes of the beam refresh existing cells without extra raycasts.
func stroke(a: Vector3, b: Vector3, r: float, life: float) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	if not first.is_finite():
		first = a
	var way := (b-a).slide(UP)
	var count := maxi(1,ceili(way.length()/CELL))
	var at := a
	var span := ceili(r/CELL)
	var seen := {}
	for i in count+1:
		var q := a+way*float(i)/count
		q.y = at.y
		var mid := key_of(q)
		var foot := place(mid) if cells.has(mid) else _surface(q)
		if not foot.is_finite() or absf(at.y-foot.y) > 0.28:
			break
		if i > 0 and not cast.sees(at+UP*0.16,foot+UP*0.16):
			break
		at = foot
		for x in range(-span,span+1):
			for z in range(-span,span+1):
				if x*x+z*z > (r/CELL+0.15)*(r/CELL+0.15):
					continue
				var k := mid+Vector2i(x,z)
				if seen.has(k) or blocked.has(k):
					continue
				seen[k] = true
				if cells.has(k):
					cells[k].t = 0.0
					continue
				if cells.size() >= cap:
					return
				var p := _surface(Vector3((k.x+0.5)*CELL,at.y,(k.y+0.5)*CELL))
				if p.is_finite() and absf(p.y-at.y) <= 0.26 and cast.sees(at+UP*0.15,p+UP*0.15):
					cells[k] = {"y":p.y,"t":0.0,"life":life,"s":1.0,"n":hash(k)&0xffff}


func interrupt(at: Vector3, r: float, secs: float, frost = null) -> int:
	var n := 0
	for k: Vector2i in around(at,r):
		if frost != null:
			var cell: Dictionary = cells[k].duplicate()
			cell.t = 0.0
			frost.cells[k] = cell
		blocked[k] = float(cast.age)+secs
		cells.erase(k)
		n += 1
	return n
