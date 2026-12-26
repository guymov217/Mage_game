extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice + Metal. Frost grows on actual iron. Its owner can shake the
## flagged plates free. Only their splinters are drawn to a second iron.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Art := preload("res://scripts/duel/pairs/cold_short_art.gd")
const Bank := preload("res://scripts/duel/pairs/icicle_bank.gd")
const Splinters := preload("res://scripts/duel/pairs/cold_shards.gd")
var frosts: Array = []
var tips: Array = []
var bank := Bank.new()
var slivers: Splinters
var beam_path := {}
var _next := 0.0
var _answer := {}
var _scrambled := false
var _released := false


func start() -> void:
	slivers = Splinters.new(self)
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.METAL, "sparks": [Art.FERN,Art.WHITE], "light": Art.FERN, "n": 16}


func bolt() -> void:
	var p := throw_body("ice", budget * float(cfg.hit_k), _arrive, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
		p.set_meta(&"iron_edge", true)
		cue("shard_out", ev.tip)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if p not in thrown or not p.in_flight():
		return
	p.state = SolidPieces.GONE
	shards(at)
	note("intercept", at)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		_stab(hit.fighter, hit.part, hit.at, hit.dir, 1.0, 1.0)
	else:
		shards(hit.at)
		note("cover", hit.at)
		if Splinters.loose(self, hit.get("collider")):
			_bury(hit.collider)


func burst() -> void:
	# Iron-frost spray is wider than the dart but stays low. On a
	# runner each exposed greave can carry several independent flakes.
	var from := feet_point() + UP * 0.41
	for row_: Array in near(from, float(cfg.burst_m)):
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2] if f is Creature else leg(f)
		if p == null:
			continue
		var way := from.direction_to(p.global_position)
		if flat_aim().angle_to(way.slide(UP)) < deg_to_rad(float(cfg.fan_deg)) and sees(from, p.global_position):
			_stab(f, p, p.global_position, way, 1.0, 1.0)
	for i in range(-5, 6):
		var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i / 5.0)
		_tip(from, from + d * float(cfg.burst_m))


func beam() -> void:
	super()
	cue("ice_grow", ev.tip)


func _drill(dt: float) -> void:
	var prev := not beam_path.is_empty()
	beam_path = stream(dt)
	if beam_path.is_empty():
		if prev and not _released:
			_released = true
			for e: Dictionary in frosts.duplicate():
				if e.kind == "plate" and float(e.chilled) >= float(cfg.beam_break_s) and _valid(e):
					_snap(e)
		return
	if age < _next:
		return
	_next = age + float(cfg.beat_s)
	var hit: Dictionary = beam_path.hit
	if hit.get("fighter") != null:
		for e: Dictionary in frosts:
			if e.kind == "plate" and e.part == hit.part and _valid(e) and _point(e).distance_to(beam_path.to) < float(cfg.hit_m):
				e.chilled += float(cfg.beat_s)
		_stab(hit.fighter, hit.part, beam_path.to, beam_path.dir, 1.0, float(cfg.beam_k) / float(cfg.hit_k))


func wall() -> void:
	lasting = true
	bank.line(self)
	court.solid.contacted.connect(_hammer)


func raise() -> void:
	lasting = true
	bank.spire(self)
	court.solid.contacted.connect(_hammer)


func scale_at(m: float) -> float:
	return lerpf(0.7, 2.0, clampf(m / float(cfg.grow_range_m), 0.0, 1.0))


func _hammer(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false) or p.ward_hit:
		return
	for pane: Dictionary in bank.panels.duplicate():
		if hit.get("collider") != pane.body:
			continue
		if p.school == "fire":
			bank.melt(self, hit.at, 0.34)
		elif pane.post and float(hit.get("J", 0.0)) >= float(Tuning.value("lab.frostbite").medium_J):
			bank._remove(pane)
			_spike(pane.at)
		elif p.school == "metal" or ClashSound.is_metal(p.mat):
			bank._remove(pane)
			slivers.burst(hit.at, -p.vel.normalized(), null, not _scrambled)
			note("brittle_iron", hit.at)
		return


func _spike(at: Vector3) -> void:
	slivers.burst(at, UP, null, not _scrambled)
	for who: Array in near(at, float(cfg.pulse_m)):
		var p: VoxelPart = who[2]
		_stab(who[0], p, p.global_position, at.direction_to(p.global_position), 1.0, 1.0)
	note("burst_spire", at)


func nova() -> void:
	var from := feet_point() + UP * 0.4
	for p: Variant in Breakable.pieces:
		if not Splinters.loose(self, p) or from.distance_to(p.global_position) > float(cfg.nova_m):
			continue
		var ray := PhysicsRayQueryParameters3D.create(from, p.global_position, MASK)
		ray.exclude = [p.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_bury(p)
	for who: Array in near(from, float(cfg.nova_m)):
		var p: VoxelPart = who[2]
		_stab(who[0], p, p.global_position, from.direction_to(p.global_position), 1.0, 1.0)
	for foot: Vector3 in ring(13, float(cfg.nova_m)):
		_tip(from, foot + UP * 0.25)
	cue("prism_split", from)


func _bury(p: Breakable.Piece) -> void:
	if frosts.size() >= int(cfg.limit_n):
		return
	frosts.append({"kind":"floor", "part":p, "born":age, "f":null})
	note("chilled_iron", p)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("snow_glint", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	if h.school != "fire":
		_answer = {"id":h.caster_id, "at":p.global_position}
	note("shed", p)


func _reply() -> void:
	var at: Vector3 = _answer.at
	for who: Array in near(at, float(cfg.coat_m)):
		var f: Fighter = who[0]
		if not f is Creature and f.slot != int(_answer.id):
			continue
		var p: VoxelPart = who[2]
		if not f is Creature:
			var hand: Caster = home.room.hand(f.slot)
			if is_instance_valid(hand):
				var wand: VoxelPart = f.arm[hand.wizard.wand_side()].fore
				if is_instance_valid(wand) and not wand.severed and not wand.missing:
					p = wand
		if sees(at, p.global_position):
			_stab(f, p, p.global_position, at.direction_to(p.global_position), 1.0, 1.0)
			_tip(at, p.global_position)
		break
	_answer.clear()


func _tip(a: Vector3, b: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(a, b, MASK)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	tips.append({"a":a,"b":h.get("position",b),"born":age})


func shards(at: Vector3) -> void:
	splash(at, UP, 13, 2.5, 0.061, [Art.FERN, Art.WHITE, Art.METAL[2]], 0.39, 0.72)
	cue("prism_split", at)


## The bank's real panel or spire and an aimed shard share one stab.
func _stab(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, _size: float, k: float, _floor_pin := false) -> void:
	if not home.can_hit(f) or f == source or not is_instance_valid(p) or p.missing or p.severed:
		return
	if DuelDodge.passing(f) and spec.form in ["bolt","beam"]:
		return
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	var first := not struck.has(f.get_instance_id())
	if (not first and spec.form != "beam") or warded(f, way, at, "ice"):
		return
	var h := blow(f, p, at, way, budget * float(cfg.hit_k) * k, "ice", "stab", -0.18)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"wsz", 0.57)
	h.set_meta(&"short_owner", get_instance_id())
	eats(h, float(cfg.pit_m) * (1.0 if first else 0.42))
	if not first:
		return
	h.set_meta(&"short_first", true)
	var away := way.slide(UP).normalized()
	var speed := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.8, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if away.is_zero_approx() else away, speed, Art.dust(), "ice")
	shards(h.point)
	note("stab", p)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or res.get("clot", false) or res.get("blocked", false) or f == source or not home.can_hit(f) or f is Creature:
		return
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	if h.get_meta(&"short_owner", 0) == get_instance_id():
		if h.has_meta(&"short_first"):
			_chill(f, p, h.point)
		return
	if h.kind != "blunt" or h.momentum() < float(Tuning.value("lab.frostbite").medium_J):
		return
	for e: Dictionary in frosts.duplicate():
		if e.kind in ["plate","pin"] and e.f == f and e.part == p and _valid(e) and age - float(e.born) > 0.0:
			if _point(e).distance_to(h.point) <= float(cfg.hit_m):
				_snap(e)


func _chill(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var before := frosts.size()
	for tile: Array in f._armor_near(p, p.to_local(at), float(cfg.metal_m) * f.S):
		var ad: Dictionary = tile[0]
		if not ClashSound.is_metal(ad.mat) or Fighter._cosmetic(ad.id):
			continue
		frosts.append({"f": f, "part": p, "kind": "plate", "ad": ad, "ci":tile[1], "local":ad.pts[tile[1]],
			"born":age, "chilled":0.0})
		if spec.form != "burst" or frosts.size() - before >= int(cfg.plate_n):
			break
	if frosts.size() > before:
		note("brittle", frosts.size() - before)
		cue("ice_grow", at)
		return
	if spec.form in ["wall","imbue"] and Iron.iron(self, f):
		var hand: Caster = home.room.hand(f.slot)
		var side := hand.wizard.wand_side()
		var w: Weapon = f.weapons.get(side)
		var fore: VoxelPart = f.arm[side].fore
		if is_instance_valid(w) and is_instance_valid(fore) and not fore.missing and not fore.severed:
			frosts.append({"f":f,"part":fore,"kind":"pin","local":fore.to_local(w.global_position).clamp(-fore.half_ext,fore.half_ext),
				"wand":w,"born":age})
			note("ferrule", fore)
			return
	# Bare cloth has no plate to break. A magnetised puncture can
	# guide a later iron shot until it is thawed or scrambled.
	frosts.append({"f":f, "part":p, "kind":"prick", "local":p.to_local(at), "born":age})
	note("bare", p)


func iron_sites(list: Array, ignore: Fighter) -> void:
	if _scrambled:
		return
	for e: Dictionary in frosts:
		if e.kind != "floor" and e.f != ignore and _valid(e) and not DuelDodge.passing(e.f):
			list.append({"at": _point(e), "f": e.f})


func _valid(e: Dictionary) -> bool:
	if e.kind == "floor":
		return Splinters.loose(self, e.part)
	if not home.can_hit(e.f) or not is_instance_valid(e.part) or e.part.severed or e.part.missing:
		return false
	if e.kind == "prick":
		return true
	if e.kind == "pin":
		return is_instance_valid(e.wand) and e.wand.holder == e.f
	return is_instance_valid(e.ad.node) and not e.ad.node.is_queued_for_deletion() and e.ad.on[e.ci] != 0


func _point(e: Dictionary) -> Vector3:
	return e.part.global_position if e.kind == "floor" else e.part.to_global(e.local)


func _snap(e: Dictionary) -> void:
	var point := _point(e)
	var out := UP
	if e.kind == "floor":
		e.part.queue_free()
		note("snapped_floor", point)
	else:
		out = (e.part.global_basis * (e.local as Vector3)).normalized()
		if e.kind == "plate" and e.ad.on[e.ci] != 0:
			e.f._knock_plate(e.part, e.ad, e.ci, out, 42.0, false)
			e.f.armor_changed()
		elif e.kind == "pin" and is_instance_valid(e.wand):
			var w: Weapon = e.wand
			for i in w.vox.size():
				if w.alive[i] and ClashSound.is_metal(str(w.vox[i][3])):
					w.knock(i, float(cfg.wear))
					break
		note("snapped", point)
	frosts.erase(e)
	slivers.burst(point, out, e.f, not _scrambled)


func _check_iron() -> void:
	for e: Dictionary in frosts.duplicate():
		if not _valid(e):
			frosts.erase(e)
			note("lost")
			continue
		var at := _point(e)
		if age - float(e.born) >= Tuning.f("combo.cold_short.s"):
			frosts.erase(e)
			note("thawed", at)
			continue
		if e.kind == "floor":
			for f: Fighter in others():
				if f.in_air() or flat_gap(f, at) > float(cfg.step_m):
					continue
				var p := leg(f)
				if p != null and sees(at + UP * 0.16, p.global_position):
					e.f = f
					_snap(e)
					_stab(f, p, p.global_position, flat_aim(), 1.0, 1.0)
					break
		elif e.kind == "plate" and DuelDodge.passing(e.f):
			e.f._knock_plate(e.part, e.ad, e.ci, (e.part.global_basis * (e.local as Vector3)).normalized(), 34.0)
			e.f.armor_changed()
			frosts.erase(e)
			note("shed_plate", at)


func flame(at: Vector3, r: float) -> void:
	bank.melt(self, at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("melted", p.pos)
			cue("steam_hiss", p.pos)
	for e: Dictionary in frosts.duplicate():
		if _valid(e) and at.distance_to(_point(e)) <= r and sees(at, _point(e)):
			frosts.erase(e)
			note("thawed", at)
	if not trap.is_empty() and at.distance_to(trap.at) < r:
		trap.clear()
		note("thawed", at)


func spark(at: Vector3, r: float) -> void:
	if frosts.any(func(e): return _valid(e) and _point(e).distance_to(at) <= r and sees(at, _point(e))) or thrown.any(func(p): return p.in_flight() and p.pos.distance_to(at) <= r):
		_scrambled = true
		note("scrambled", at)
	slivers.scramble(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for e: Dictionary in frosts:
		if e.kind == "floor" and _valid(e) and near_flat(_point(e), at, float(cfg.step_m)):
			return _point(e)
	for panel: Dictionary in bank.panels:
		if near_flat(panel.base, at, float(cfg.spire_m if panel.post else cfg.wall_touch_m)):
			return panel.base
	return Vector3.INF


func work(dt: float) -> void:
	tips = tips.filter(func(q): return age - float(q.born) < float(cfg.fern_s))
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if not _answer.is_empty():
		_reply()
	if not bank.panels.is_empty():
		bank.step(self, dt)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var p := leg(f)
			if p != null and sees(trap.at + UP * 0.125, p.global_position):
				_stab(f, p, p.global_position, (flat_aim() + UP * 0.35).normalized(), 1.0, 1.0)
				_tip(trap.at + UP * 0.05, p.global_position)
			trap.clear()
	_drill(dt)
	_check_iron()
	slivers.step(dt)


func busy() -> bool:
	return not bank.panels.is_empty() or not frosts.is_empty() or not tips.is_empty() or not slivers.flying.is_empty() or not slivers.waiting.is_empty() or not _answer.is_empty()


func retire() -> void:
	super()
	bank.clear()
	frosts.clear()
	beam_path.clear()
	_answer.clear()
	slivers.flying.clear()
	slivers.waiting.clear()
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	Art.paint(self, out)
