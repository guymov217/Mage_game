extends RefCounted
## A pinpoint anchored to a real surface, not to the wizard's world position.
## Hot cinders open nearby cells via the same cloth ops as ordinary combat.
const Hand := preload("res://scripts/duel/pairs/searing_lips.gd")
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")


static func make_seed(target: Node3D, at: Vector3, way: Vector3, k: float, t: float) -> Dictionary:
	return {"node": target, "at": at, "local": target.to_local(at), "n": -way, "normal": target.global_basis.inverse() * -way,
		"k": k, "born": t, "next": t, "lit": false, "pause": 0.0, "radius": 0.014, "f": null, "p": null,
		"cloth": null, "anchor": null, "hat": false, "banner": null, "spot": null}


static func pin(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, t: float, hat_cell: int) -> Dictionary:
	var e := make_seed(p, at, way, k, t)
	e.f = f
	e.p = p
	if f is Creature:
		e.anchor = Lodged.new(f, p, at, -way)
		if e.anchor.holds():
			e.pit = p.to_local(e.anchor.at())
	elif ClothLayer.on():
		var hat := hat_cell >= 0
		var surf := ClothLayer.hat_surface(f) if hat else ClothLayer.surface(p)
		if surf != null:
			var centre: Vector3 = surf.lay.pos[hat_cell] if hat else ClothLayer._snap(surf, p.to_local(at))
			var index := hat_cell if hat else surf.lay.nearest(centre, surf.lay.fsz * 1.5)
			if index >= 0 and surf.is_cloth(index):
				e.cloth = surf
				e.cell = index
				e.hat = hat
				var node: Node3D = surf.mi if hat else p
				e.node = node
				e.local = surf.lay.pos[index]
				e.at = node.to_global(e.local)
				e.normal = node.global_basis.inverse() * -way
	return e


static func follow(c: Node, e: Dictionary) -> bool:
	if not is_instance_valid(e.node) or e.node.is_queued_for_deletion():
		return false
	if e.f != null:
		if not c.home.can_hit(e.f) or not is_instance_valid(e.p) or e.p.severed or e.p.missing:
			return false
		if e.cloth != null and (not e.cloth.live() or (e.hat and e.cloth.hat.flown)):
			return false
		if e.anchor != null:
			var a := e.f as Creature
			if e.get("entry_pending", false) and a.last_spell_id == c.trial_id:
				e.entry_pending = false
				# The entry pit itself can remove the pin's first cell. Settle
				# once on its surviving lip. Later damage can knock it off.
				if not e.anchor.holds() and e.has("pit"):
					var pit: Vector3 = e.p.to_global(e.pit)
					var rim := Lodged.new(a, e.p, pit, e.n)
					if rim.holds() and rim.part == e.anchor.part and rim.at().distance_to(pit) <= float(c.cfg.radius_m):
						e.anchor = rim
			if not e.anchor.holds():
				return false
			e.at = e.anchor.at()
			e.n = e.anchor.out()
			return true
	elif e.node is Breakable and e.node.broken:
		return false
	e.at = e.node.to_global(e.local)
	e.n = (e.node.global_basis * e.normal as Vector3).normalized()
	return true


static func wet(c: Node, e: Dictionary) -> bool:
	if e.cloth != null and e.cloth.wet_of(e.cell) >= float(c.cfg.wet_k):
		return true
	if not is_instance_valid(Matter.current):
		return false
	if e.node is Breakable:
		return float(Matter.current.prop_state(e.node).wet) >= float(c.cfg.wet_k)
	return e.p != null and float(Matter.current.read(e.p).wet) >= float(c.cfg.wet_k)


static func slap(c: Node, e: Dictionary, dt: float) -> bool:
	if e.f == null or e.f is Creature or e.lit or e.hat:
		return false
	var f: Fighter = e.f
	var ward := DuelWard.of_fighter(f)
	if ward == null or not ward.up or f.state != "stand" or f.in_air() or f.torso.linear_velocity.slide(Vector3.UP).length() > float(c.cfg.slap_mps):
		e.pause = 0.0
		return false
	# A fresh off-hand Ward held still for a moment smothers a cinder.
	# A flying cast or automatic flinch cannot put one out.
	var hand := Hand.hand(f, e.at)
	if hand == null or hand.global_position.distance_to(e.at) > 1.45 * f.S:
		e.pause = 0.0
		return false
	e.pause = float(e.pause) + dt
	return float(e.pause) >= float(c.cfg.slap_s)


static func open(c: Node, e: Dictionary, elapsed: float) -> void:
	e.radius = minf(float(c.cfg.radius_m), 0.012 + elapsed * float(c.cfg.ring_speed)) * clampf(sqrt(float(e.k)), 0.61, 1.0)
	if e.cloth == null or not ClothLayer.on():
		return
	var surf: ClothSurface = e.cloth
	var local: Vector3 = e.local
	var result := ClothLayer.current._op(e.f, surf, "scorch", {"c": local, "r": snappedf(float(e.radius), 0.0001)})
	var count := int(result.get("_opened", 0))
	if count > 0:
		c.note("hole", int(c.told.get("hole", 0)) + count)


static func catch_edge(c: Node, e: Dictionary) -> void:
	if e.cloth == null or not ClothLayer.on():
		return
	var surf: ClothSurface = e.cloth
	var rim := -1
	var best := INF
	# Ignite the nearest intact cell OUTSIDE the growing hole. The centre is
	# already empty. Fire on underlying flesh is handled once by the cast.
	for i in surf.lay.near(e.local, float(e.radius) + surf.lay.fsz * 3.0):
		if not surf.is_cloth(i) or surf.opened(i) or surf.wet_of(i) >= float(c.cfg.wet_k):
			continue
		var gap := (surf.lay.pos[i] as Vector3).distance_squared_to(e.local)
		if gap < best:
			rim = i
			best = gap
	if rim >= 0:
		ClothLayer.current._op(e.f, surf, "ignite", {"c": surf.lay.pos[rim], "heat": float(c.cfg.heat) * sqrt(float(e.k))})
		c.note("rim", rim)


static func douse(e: Dictionary) -> void:
	if e.node is Breakable and is_instance_valid(Matter.current):
		Matter.current.contact_prop(e.node, e.at, "water")
	elif is_instance_valid(e.p):
		if e.spot != null and not e.spot.is_empty():
			e.spot.t = 0.0
		if e.cloth != null and ClothLayer.on() and e.cloth.live():
			ClothLayer.current._op(e.f, e.cloth, "out", {})
