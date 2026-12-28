extends "res://scripts/duel/pairs/razor.gd"
## Grey tissue follows the moving limb. It changes real joint function, never
## the player's input. A jolt only threatens the grip it actually numbed.
const Grey := preload("res://scripts/duel/pairs/dead_cut_art.gd")
const Crawl := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
var crawlers := []
var _jolted := {}
var _slips := []
var _pending := 0.0
var _bare := false
var _hunted := {}
var _nest := Vector3.INF


func busy() -> bool:
	return super() or age < _pending or not _slips.is_empty() or not crawlers.is_empty() or _nest.is_finite()


func imbue() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Grey.BONE, Grey.ASH], "sparks":[Grey.MINT, Grey.BONE], "light":Grey.MINT, "n":13}


func _flash() -> Dictionary:
	return {"kind":"plaster", "colors":[Grey.ASH,Grey.BONE], "emit":0.38, "fill":0.09, "climb_s":0.1, "burn_s":0.19, "linger_s":0.41}


func _impact_colors() -> Array: return [Grey.MINT, Grey.ASH]
func _drawing() -> Callable: return Grey.flying


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_bare = p.has_meta(&"blunted")
	super(p, hit, k, turn)
	_bare = false


func _prepare(h: HitEvent) -> void:
	if h.kind != "cut" or spec.form in ["wall", "rune", "raise", "imbue"]:
		h.can_sever = false
	if h.kind != "cut" or _bare:
		return
	h.set_meta(&"necrotic_cut", true)
	_pending = age + 0.16


func _edge_reached(p: SolidPieces.Piece, at: Vector3) -> void:
	if not p.ward_hit and not _bare:
		_wake(Crawl.nearest(self, at, float(cfg.wake_m)))


func _wake(p: VoxelPart) -> bool:
	if not Crawl.cold(p) or not Crawl.enough(self):
		return false
	var thing := Crawl.new()
	if not thing.wake(self, p):
		thing.free()
		return false
	crawlers.append(thing)
	return true


func _hunt() -> void:
	var point := hunt + UP * float(cfg.rise_m)
	var p := Crawl.nearest(self, point, float(cfg.hunt_m))
	if not is_instance_valid(p) or not Crawl.enough(self) or _hunted.has(p):
		if _hunted.is_empty():
			super()
		else:
			hunt = Vector3.INF
		return
	# A real point-first flight can be intercepted before it reaches the limb.
	var target := p.global_position
	_send(point, point.direction_to(target), 0.5, 0.0, float(cfg.hunt_mps))
	cue("stone_whistle", point)
	note("cold_hunt", p)
	_hunted[p] = true
	if _hunted.size() < 2:
		_nest = hunt
	_next = age + point.distance_to(target) / float(cfg.hunt_mps) + 0.18
	hunt = Vector3.INF


# A sleeve can reach the moving teeth before the body steps through.
# Choose a real entry face on a surviving arm within a live post. Nothing
# seeks the wand, and a protected crossing cannot spend a second torso cut.
func _curtain() -> void:
	# A body already in the curtain takes precedence. Catch an arm only if
	# it actually enters ahead of the torso, without shopping for a wrist.
	super()
	var limit := float(cfg.wall_half_m)
	var height := float(cfg.wall_high_m)
	var axis := flat_aim()
	for f: Fighter in others():
		var id := f.get_instance_id()
		if f is Creature or not f.alive or friend(f) or struck.has(id) or blocked.has(id) or DuelDodge.passing(f):
			continue
		var best := limit * limit
		var sleeve: VoxelPart
		var at := Vector3.INF
		var way := Vector3.ZERO
		for side: String in ["L", "R"]:
			var arm: Dictionary = f.arm.get(side, {})
			for joint: String in ["fore", "upper"]:
				var p := arm.get(joint) as VoxelPart
				if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze or p.hp <= 0.0:
					continue
				var reach := limit + p.half_ext.length()
				for foot: Vector3 in posts:
					if (p.global_position - foot).slide(UP).length_squared() > reach * reach:
						continue
					var d := axis if axis.dot(p.global_position - foot) >= 0.0 else -axis
					var entry := _comes_in(p, p.global_position, d)
					if entry.y < foot.y or entry.y > foot.y + height:
						continue
					var blade := Vector3(foot.x, entry.y, foot.z)
					var gap := blade.distance_squared_to(entry)
					if gap > best or not sees(blade, entry) or not sees(foot + UP * 0.06, blade):
						continue
					sleeve = p
					at = entry
					way = d
					best = gap
		if sleeve != null:
			_slice(f, sleeve, at, way, 1.0)
			if struck.has(id):
				note("sleeve", at)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(f) or not f.alive:
		return
	if spec.form == "wall" and (DuelDodge.passing(f) or (_allied_summon(f) if f is Creature else friend(f))):
		return
	if not f is Creature and spec.form in ["rune", "nova"]:
		var legs := RuneTrap.shins_of(f)
		if not legs.is_empty():
			legs.sort_custom(func(a: VoxelPart,b: VoxelPart): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
			var n := legs.size() if spec.form == "rune" else 1
			for i in n:
				var shin: VoxelPart = legs[i]
				if sees(trap.at + UP * 0.18 if spec.form == "rune" else fan, shin.global_position):
					super(f, shin, shin.global_position, way, k / n, turn)
			return
	super(f,p,at,way,k,turn)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not is_instance_valid(p) or not is_instance_valid(f) or result.is_empty() or result.get("blocked", false) or result.get("clot", false):
		return
	if h.get_meta(&"razor", -1) == cast_id:
		if h.has_meta(&"necrotic_cut") and result.has("dmg"):
			super(h,f,p,result)
	elif h.caster_id != f.slot and h.momentum() >= float(cfg.jolt_J) and not _jolted.has(f):
		_jolt(f)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	if h.has_meta(&"necrotic_cut"):
		_on_body(h,p)


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	var f := p.fighter as Fighter
	if not is_instance_valid(f) or not f.alive or p.stone or p.severed or p.missing or Knockback.guarded(f):
		return
	if p.has_meta(&"dead_cut_owner"):
		if spec.form == "burst" and p.get_meta(&"dead_cut_owner") == cast_id and not p.has_meta(&"dead_cut_deep"):
			p.set_meta(&"dead_cut_k", float(p.get_meta(&"dead_cut_k")) * float(cfg.deep_k))
			p.set_meta(&"dead_cut_deep", true)
			f.fn_ver += 1
			note("deep", p)
		return
	var seconds := Tuning.f("combo.necrotic.numb_s") * clampf(float(share.get("necromancy", 0.0)) + 0.48, 0.45, 1.0) * float(home.room.dazes(f))
	if seconds <= 0.0:
		return
	var s := Lips.open(p,h,cfg,true)
	s["end"] = age + seconds
	s["f"] = f
	s["side"] = ""
	s["leg"] = p in RuneTrap.shins_of(f) or p.part_name.begins_with("thigh")
	s["spread"] = null
	if f is Creature:
		if RuneTrap.claim_control(f, seconds * float(cfg.beast_k)):
			f.stagger = maxf(f.stagger, seconds * float(cfg.beast_k))
	else:
		for side: String in ["L","R"]:
			if p in [f.arm[side].fore, f.arm[side].upper]:
				s.side = side
				s["wand"] = f.weapons.get(side)
				if spec.form == "beam" and p == f.arm[side].fore:
					s.spread = f.arm[side].upper
				break
	p.set_meta(&"dead_cut_owner", cast_id)
	p.set_meta(&"dead_cut_k", Tuning.f("combo.necrotic.strength_mult"))
	f.fn_ver += 1
	seams.append(s)
	note("numb", p)
	cue("bone_click", h.point)


func _jolt(f: Fighter) -> void:
	for s: Dictionary in seams:
		if s.f != f or s.side == "" or not is_instance_valid(s.wand) or not is_instance_valid(s.p):
			continue
		_jolted[f] = true
		note("jolt", s.side)
		var w := s.wand as Weapon
		if f.weapons.get(s.side) != w or w.holder != f or f.fixed_hand[s.side] or w.freeze:
			note("swapped")
			return
		if rng.randf() >= float(cfg.slip_p) or Knockback.guarded(f) or not RuneTrap.claim_control(f, float(cfg.return_s)):
			note("grip")
			return
		var saved := {"layer":w.collision_layer, "mask":w.collision_mask}
		if f.release(s.side) != w:
			return
		_slips.append({"f":f, "side":s.side, "w":w, "saved":saved, "start":w.global_position, "born":age})
		w.freeze = true
		w.collision_layer = 0
		w.collision_mask = 0
		w.linear_velocity = Vector3.ZERO
		w.angular_velocity = Vector3.ZERO
		note("slip", w)
		return


func _restore(s: Dictionary) -> void:
	if is_instance_valid(s.p) and s.p.get_meta(&"dead_cut_owner", -1) == cast_id:
		s.p.remove_meta(&"dead_cut_owner")
		s.p.remove_meta(&"dead_cut_k")
		if s.p.has_meta(&"dead_cut_deep"):
			s.p.remove_meta(&"dead_cut_deep")
		if is_instance_valid(s.f):
			s.f.fn_ver += 1
	seams.erase(s)


func _clean() -> void:
	for s: Dictionary in seams.duplicate():
		_restore(s)
	for slip: Dictionary in _slips:
		Recall.retrieve(slip)
	_slips.clear()
	for child: Crawl in crawlers:
		if is_instance_valid(child):
			child.retire()
	crawlers.clear()


func retire() -> void:
	coat = 0.0
	super()
	_clean()


func _exit_tree() -> void:
	_clean()
	super()


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	super(school,at,r,energy,away)
	if school == "life":
		for s: Dictionary in seams.duplicate():
			if is_instance_valid(s.p) and s.p.global_position.distance_to(at) <= r + s.p.half_ext.length() and sees(at,s.p.global_position):
				_restore(s)
				note("feeling", at)
	if school in ["life","fire"]:
		for child: Crawl in crawlers:
			if is_instance_valid(child) and child.alive() and child.part.global_position.distance_to(at) <= r and sees(at,child.part.global_position):
				child.retire()
				note("dust", at)


func work(dt: float) -> void:
	if retired:
		held = -1.0
		hunt = Vector3.INF
		posts.clear()
		stuck.clear()
		return
	super(dt)
	if _nest.is_finite() and age >= _next:
		if age < spec.duration_s:
			hunt = _nest
		_nest = Vector3.INF
	for child: Crawl in crawlers.duplicate():
		if is_instance_valid(child):
			child.step(dt)
		if not is_instance_valid(child) or not child.alive():
			crawlers.erase(child)
	for s: Dictionary in seams.duplicate():
		var p := s.p as VoxelPart
		if not is_instance_valid(p) or p.severed or p.missing or not is_instance_valid(s.f) or not s.f.alive or age >= float(s.end):
			_restore(s)
			continue
		s.t += dt
		if s.leg:
			s.f.slow(dt * 2.0, float(cfg.leg_k))
		if is_instance_valid(s.spread) and float(s.t) >= float(cfg.spread_s) and held >= 0.0:
			var shoulder := s.spread as VoxelPart
			s.spread = null
			if not shoulder.missing and not shoulder.severed and not shoulder.has_meta(&"dead_cut_owner"):
				var next := s.duplicate()
				next.p = shoulder
				next.a = Vector3.ZERO
				next.t = 0.0
				next.wand = null
				shoulder.set_meta(&"dead_cut_owner", cast_id)
				shoulder.set_meta(&"dead_cut_k", Tuning.f("combo.necrotic.strength_mult"))
				s.f.fn_ver += 1
				seams.append(next)
				note("shoulder", shoulder)
	for slip: Dictionary in _slips.duplicate():
		var u := clampf((age - float(slip.born)) / float(cfg.return_s), 0.0, 1.0)
		if u >= 1.0 or not is_instance_valid(slip.w) or not is_instance_valid(slip.f) or not slip.f.alive or is_instance_valid(slip.w.holder):
			Recall.retrieve(slip)
			_slips.erase(slip)
		else:
			var start: Vector3 = slip.start
			slip.w.global_position = start.lerp(slip.f.hand_world(slip.side), u) - UP * sin(PI * u) * 0.36


func paint(out: Array) -> void:
	Grey.paint(self, out)
	for child: Crawl in crawlers:
		if is_instance_valid(child):
			child.paint(out)


func glows() -> Array:
	if not seams.is_empty() and is_instance_valid(seams[0].p):
		return [{"at":seams[0].p.global_position, "c":Grey.MINT, "e":0.11, "r":0.62}]
	return []
