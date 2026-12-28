extends RefCounted
## Fan windows sample spheres. A Jetstream instead tests each parcel's
## projection on a finite segment. Nothing farther along or behind the
## pillar is moved, and the centreline does not widen with distance.
const UP := Vector3.UP
const Steam := preload("res://scripts/duel/pairs/steam.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")


static func shift(c: Node3D, w: Dictionary, at: Vector3, r: float, seed_: int) -> Vector3:
	var d: Vector3 = w.dir
	var along := (at - (w.from as Vector3)).dot(d)
	if along < float(w.tail) or along > float(w.head):
		return Vector3.ZERO
	var mid: Vector3 = w.from + d * along
	var off := at - mid
	if off.length_squared() >= float(w.r) * float(w.r) or not c.sees(mid, at):
		return Vector3.ZERO
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	if off.dot(side) < 0.0 or (is_zero_approx(off.dot(side)) and seed_ % 2 == 0):
		side = -side
	for scale: float in [1.0, -1.0]:
		var dest := mid + side * scale * (float(w.r) + r + 0.074)
		if c.sees(at, dest):
			return dest - at
	return Vector3.ZERO


static func carve(c: Node3D, w: Dictionary) -> int:
	var n := 0
	if is_instance_valid(c.court.matter):
		for v: Dictionary in c.court.matter.clouds:
			var offset := shift(c, w, v.centre, v.radius, int(v.get("id", 0)))
			if offset.is_zero_approx():
				continue
			v.centre += offset
			if v.has("origin"):
				v.origin += offset
			n += 1
	if is_instance_valid(c.home.scar):
		for p: Dictionary in c.home.scar.plumes:
			var at: Vector3 = p.at + UP * clampf(float(w.from.y) - float(p.at.y), 0.0, 1.93)
			var offset := shift(c, w, at, p.r, p.seed)
			if not offset.is_zero_approx():
				p.at += offset.slide(UP)
				n += 1
	for other: Variant in c.home._alive():
		if other.has_method(&"clear_air_window"):
			var dist := float(w.tail)
			while dist <= float(w.head):
				var origin: Vector3 = w.from + w.dir * dist
				var key := str(c.cast_id) + "/" + str(w.serial) + "/" + str(roundi(dist * 2.0))
				if other.clear_air_window(key, origin, float(w.r), float(c.cfg.haze_s)):
					n += 1
				dist += float(w.r)
		for child in other.get_children():
			if not child is Steam:
				continue
			for p: Dictionary in child.parcels:
				var offset := shift(c, w, p.at, p.r, p.n)
				if offset.is_zero_approx():
					continue
				p.at += offset
				p.vel = UP * float(p.vel.y) + offset.normalized() * 0.52
				n += 1
		if other.get_script().resource_path.get_file() == "rolling_smoke.gd":
			for b: Dictionary in other.banks:
				var p: Vector3 = b.at + UP * 0.87
				if not shift(c, w, p, 0.5, 0).is_zero_approx():
					other.gust(b.at, float(w.r))
					n += 1
	var spells: Node = c.court.get_node_or_null("DuelSpells")
	if spells != null:
		for s in spells.get_children():
			if not s is Mix or s.kind not in ["steam_cloud", "grit", "blizzard"]:
				continue
			for q: Dictionary in s.active:
				if q.shape not in ["cloud", "vortex"] or float(q["until"]) <= s.age:
					continue
				var amount: float = Mix.Look.steam_lift(s.age - float(q.born), s.cfg) if s.kind == "steam_cloud" else 0.0
				var offset := shift(c, w, q.at + UP * amount, float(q.radius), 0)
				if not offset.is_zero_approx():
					q.at += offset
					n += 1
	return n
