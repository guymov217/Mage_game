extends "res://scripts/duel/pairs/prop_drive.gd"
## Animation, Fire. The splinters stay on the struck side of a limb.
## A roll cannot dislodge a spike. Each free-hand press can pick one out.
const Art := preload("res://scripts/duel/pairs/firewood_art.gd")
var burns := []
var doused := false


func release_look() -> Dictionary:
	return {"chunks": Art.WOOD, "sparks": Art.FLAME, "light": Art.EMBER}


func iron() -> bool:
	return prop.get("kind", "") in ["iron", "bronze"]


func _flight() -> Callable:
	return Art.flying.bind(self)


func _flash() -> Dictionary:
	return {"kind": "smoulder", "climb_s": 0.08, "burn_s": 0.12, "linger_s": 0.24, "top": 0.37}


func _break(at: Vector3, way: Vector3) -> void:
	splash(at, way, 16, 2.9, 0.064, Art.WOOD if doused else Art.FLAME, 0.25 if doused else 0.9)
	if not doused:
		cue("wildfire_catch", at)


func _busy_payload() -> bool:
	return not burns.is_empty()


func _wet(p: VoxelPart) -> bool:
	return is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet")


func _payload(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if doused or _wet(p) or burns.any(func(b): return b.f == f):
		return
	var iron_hit := iron()
	var total := 1 if iron_hit else int(cfg.pieces)
	var out := -d.normalized()
	var side := out.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var seed := at
	if not f is Creature:
		var inside := p.to_local(at)
		seed = p.to_global(inside.clamp(-p.half_ext, p.half_ext))
	var chips := []
	# Spiral the individual points on the entry face. A creature uses
	# the nearest actual living cell. A severed piece cannot keep ticking.
	for i in total:
		var offset := side.rotated(out, 2.4 * i) * (0.044 * sqrt(float(i)))
		var place := seed + offset
		if not f is Creature:
			place = p.to_global(p.to_local(place).clamp(-p.half_ext, p.half_ext))
		var chip := Lodged.new(f, p, place, (out + offset * 2.9).normalized())
		if chip.holds():
			chips.append(chip)
	if chips.is_empty():
		return
	burns.append({"f": f, "chips": chips, "brand": iron_hit, "turn": 0, "next": age + float(cfg.tick_s),
		"end": age + float(cfg.burn_s), "hand": 0.0, "k": k})
	if not iron_hit and not f is Creature and duel != null and f.slot in [0, 1]:
		var hand: CasterInput = duel.inputs[f.slot]
		if is_instance_valid(hand) and not hand.ward_button.is_connected(_pluck.bind(f)):
			hand.ward_button.connect(_pluck.bind(f))
	note("brand" if iron_hit else "kindling", chips.size())


func _pluck(down: bool, f: Fighter) -> void:
	if not down:
		return
	for b: Dictionary in burns:
		if b.f == f and not b.brand and age >= float(b.hand) and not b.chips.is_empty():
			b.hand = age + float(cfg.pluck_s)
			var chip: Lodged = b.chips.pop_back()
			if chip.holds():
				splash(chip.at(), chip.out(), 3, 1.8, 0.036, Art.WOOD)
			note("plucked", b.chips.size())
			return


func _advance(_dt: float) -> void:
	for b: Dictionary in burns.duplicate():
		if not is_instance_valid(b.f):
			burns.erase(b)
			continue
		var f: Fighter = b.f
		if age >= float(b.end) or not home.can_hit(f):
			burns.erase(b)
			continue
		b.chips = b.chips.filter(func(chip): return chip.holds() and not _wet(chip.part))
		if b.chips.is_empty():
			burns.erase(b)
			continue
		if age < float(b.next):
			continue
		b.next += float(cfg.tick_s)
		var chip: Lodged = b.chips[b.turn % b.chips.size()]
		b.turn += 1
		var heat := float(cfg.heat) * float(share.get("fire", 0.0))
		var scale := 1.0 if b.brand else float(b.chips.size()) / float(cfg.pieces)
		var h := blow(f, chip.part, chip.at(), -chip.out(), budget * float(cfg.tick_k) * b.k * scale, "fire", "burn", heat * scale)
		if h == null:
			continue
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, 0.023 * sqrt(scale))
		note("cooked", b.turn)


func water(at: Vector3, r: float) -> void:
	for b: Dictionary in burns.duplicate():
		if b.chips.any(func(chip): return chip.holds() and chip.at().distance_to(at) <= r + 0.12):
			burns.erase(b)
			cue("steam_hiss", at)
			note("washed")
	for point: Vector3 in _points():
		if not doused and point.distance_to(at) <= r + 0.34:
			doused = true
			cue("steam_hiss", point)
			note("quenched")
			return


func _drop_payload() -> void:
	burns.clear()


func paint(out: Array) -> void:
	if not prop.is_empty():
		Art.paint(self, out)


func glows() -> Array:
	if doused or burns.is_empty() or not is_instance_valid(burns[0].f):
		return []
	var f: Fighter = burns[0].f
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return []
	return [{"at": f.torso.global_position, "c": Art.EMBER, "e": 0.31, "r": 1.4}]
