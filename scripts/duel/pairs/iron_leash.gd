extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis, then Metal. Only an actual plate can haul a whole
## wizard about. In robes the wand trails the hand instead.
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")
const Hand := preload("res://scripts/duel/pairs/iron_hand.gd")
const Plate := preload("res://scripts/duel/pairs/weld_joint.gd")
const Screen := preload("res://scripts/duel/pairs/iron_intercept.gd")
const Art := preload("res://scripts/duel/pairs/iron_leash_art.gd")
var leads := []
var posts := []
var rips := []
var anchor := {}
var ray := {}
var _pending := false
var _beam_n := 0
var _next := 0.0


func start() -> void:
	lasting = true
	Screen.new().bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.STEEL, Art.VIOLET], "sparks":[Art.BLUE, Art.PEARL], "light":Art.VIOLET, "n":14}


func busy() -> bool:
	return _pending or not leads.is_empty() or not posts.is_empty() or not anchor.is_empty()


func _send(d: Vector3, k: float) -> void:
	var kg := Hand.take(self)
	if kg <= 0.0:
		return
	var p := throw_body("metal", budget * k, _hit.bind(k, kg), Art.jet, ev.tip, d, float(cfg.speed_mps))
	if p == null:
		Hand.release(self, ev.tip, kg, Art.lump())
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.mass_kg = kg
	p.set_meta(&"iron_edge", true)


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("hand_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), 1.0 / 3.0)
	cue("hand_out", ev.tip)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	p.state = SolidPieces.GONE
	note("intercept", at)
	cue("brand_clang", at)


func _hit(p: SolidPieces.Piece, hit: Dictionary, k: float, kg: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null and _touch(hit.fighter, hit.part, hit.at, hit.dir, k, kg):
		return
	Hand.release(self, hit.at + hit.normal * 0.12, kg, Art.lump())
	cue("brand_clang", hit.at)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		posts.append({"foot":foot, "at":foot + UP * 1.04})
	if not posts.is_empty():
		cue("brand_rack", posts[posts.size() >> 1].at)
	_next = float(cfg.arm_s)


func nova() -> void:
	_pending = true
	cue("hand_open", ev.tip)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		anchor = {"at":foot + UP * 1.02, "foot":foot}
		_next = float(cfg.arm_s)
		cue("brand_rack", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("hand_close", ev.tip)


func _shed(_h: HitEvent, _part: VoxelPart) -> void:
	coat = 0.0
	note("shed")


func orbit() -> Vector3:
	return source.torso.global_position + flat_aim().rotated(UP, age * float(cfg.orbit_rad_s)) * float(cfg.orbit_m)


func magnets() -> Array:
	var list := []
	if coat > 0.0 and is_instance_valid(source) and source.alive:
		list.append({"at":source.torso.global_position, "r":float(cfg.ward_r_m), "guard":true})
	for q: Dictionary in leads:
		if q.live:
			list.append({"at":q.at, "r":float(cfg.iron_r_m), "guard":false, "q":q})
	for post: Dictionary in posts:
		list.append({"at":post.at, "r":float(cfg.iron_r_m), "guard":false, "q":post})
	if not anchor.is_empty():
		list.append({"at":anchor.at, "r":float(cfg.iron_r_m) * 1.28, "guard":false, "q":anchor})
	return list


func iron_sites(list: Array, _ignore: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in magnets():
		list.append({"at":orbit() if q.guard else q.at, "magnet":true})


func _trap_target(boot: Vector3) -> Vector3:
	var target := Vector3.INF
	var best := float(cfg.trap_search_m)
	for other in home._alive():
		if other == self or other.retired or not other is Forms or other.trap.is_empty():
			continue
		var at: Vector3 = other.trap.at + UP * 0.34
		var dist := at.distance_to(boot)
		if dist > 0.18 and dist < best and sees(boot, at):
			best = dist
			target = at
	return target if target.is_finite() else boot + flat_aim() * Tuning.f("combo.tk_metal.leash_m")


func _latch(f: Fighter, p: VoxelPart, at: Vector3, kg: float, k: float, seed: Vector3) -> bool:
	if Knockback.guarded(f) or f.torso.freeze or (not f is Creature and f.state != "stand"):
		return false
	# Grip a neighbouring rivet on the face of the worn armour, clear
	# of the crater that this very blow is still about to cut.
	var tile := Plate.worn(f, at + UP * 0.17, 2.3 * f.S)
	var side := ""
	var w: Wizard
	var wand: Weapon
	var arm := false
	var boots := spec.form == "rune"
	if boots:
		tile = {}
	elif not f is Creature:
		var h: Caster = home.room.hand(f.slot)
		if is_instance_valid(h) and is_instance_valid(h.wizard) and h.wizard.f == f:
			w = h.wizard
			side = w.wand_side()
			wand = w.held_wand()
		if not tile.is_empty():
			p = tile.p
		elif is_instance_valid(wand) and not w.hauled.has(side):
			p = f.arm[side].fore
			arm = true
		else:
			return false
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
		return false
	var span := Tuning.f("combo.tk_metal.hold_s")
	if not RuneTrap.claim_control(f, span):
		return false
	var mark := seed if seed.is_finite() else at
	var launch := _trap_target(at) if boots else mark
	var q := {"live":true, "at":mark, "f":f, "p":p, "arm":arm, "tile":tile, "boots":boots,
		"w":w, "wand":wand, "side":side, "last":Vector3.INF, "start":mark, "goal":launch,
		"kg":kg, "k":k, "birth":age, "ends":age + span, "line":p.global_position}
	leads.append(q)
	note("tether", p)
	note("boots" if boots else ("plate" if not tile.is_empty() else ("wand" if arm else "limb")), p)
	cue("hand_close", at)
	return true


func _touch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, kg: float, seed := Vector3.INF) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return false
	# The Ward receives the metal bracket and its ordinary recoil.
	# Passing TK to push_only would give the defender a generic grip.
	if warded(f, dir, at, "metal"):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form not in ["beam", "burst"]:
		return false
	var weight := clampf(kg / float(cfg.iron_kg), 0.63, 1.15)
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k) * k * weight)
	var h := blow(f, p, at, dir, j, "metal")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mark_motion", "metal")
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var kept := first and _latch(f, p, h.point, kg, k, seed)
	if first:
		var dv := float(cfg.recoil_mps) * clampf(sqrt(k * spec.power * weight), 0.73, 1.15)
		pay_off(f, dir + UP * 0.17, dv / Tuning.f("knockback.gain_hit"), Art.print_of(), "metal")
	splash(h.point, UP, 11, 2.55, 0.054, [Art.STEEL, Art.BLUE, Art.VIOLET], 0.58)
	return kept


func _free_arm(q: Dictionary) -> void:
	if is_instance_valid(q.w) and q.w.hauled.get(q.side) == q.last:
		q.w.hauled.erase(q.side)


func drop(q: Dictionary, why: String) -> void:
	if q.has("foot"):
		var point: Vector3 = q.at
		if is_same(q, anchor):
			anchor.clear()
			for linked: Dictionary in leads.duplicate():
				drop(linked, why)
		else:
			posts.erase(q)
		Hand.release(self, point, float(cfg.iron_kg), Art.lump())
		note(why, point)
		return
	if not q.live:
		return
	q.live = false
	_free_arm(q)
	leads.erase(q)
	note(why, q.at)
	if not retired and home.live():
		Hand.release(self, q.at, q.kg, Art.lump())
		splash(q.at, UP, 8, 1.34, 0.054, [Art.BLUE, Art.STEEL], 0.35)
		cue("hand_open", q.at)


func _exit_tree() -> void:
	for q: Dictionary in leads:
		_free_arm(q)
	super()


func _pull(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if age >= q.ends or not home.can_hit(f) or not is_instance_valid(p) or p.freeze or p.severed or p.missing or not source.alive:
		drop(q, "released")
		return
	if DuelDodge.passing(f) or (not q.tile.is_empty() and not Plate.intact(q.tile)):
		drop(q, "shed_plate")
		return
	var hand: bool = is_instance_valid(q.w) and is_instance_valid(q.wand) and q.w.held_wand() == q.wand and q.w.hauled.get(q.side, q.last) == q.last
	if q.arm and not hand:
		drop(q, "slipped")
		return
	var d := flat_aim()
	var guide := (-d.cross(UP) + (Hand.aim(self) - d) * float(cfg.steer_k)).normalized()
	var dist := Tuning.f("combo.tk_metal.leash_m")
	q.line = Plate.point(q.tile) if not q.tile.is_empty() else p.global_position
	var target: Vector3 = f.torso.global_position + guide * dist
	match spec.form:
		"wall": target = q.start + d.cross(UP) * float(cfg.wall_mps) * (age - float(q.birth))
		"raise": target = q.start
		"rune": target = q.goal
	var old: Vector3 = q.at
	q.at = old.move_toward(target, dt * float(cfg.travel_mps))
	if not sees(old, q.at) or not sees(q.line, q.at) or q.line.distance_to(q.at) > float(cfg.break_m):
		q.at = old
		drop(q, "cover")
		return
	var pull: Vector3 = (q.at - q.line) * float(cfg.pull_gain) * Tuning.f("combo.payload_share") * clampf(sqrt(q.k * spec.power), 0.66, 1.15)
	pull = pull.limit_length(Hand.cap(self))
	if q.arm and hand:
		q.w.hauled[q.side] = q.at
		q.last = q.at
	if not q.arm and not f is Creature:
		var scale := float(cfg.boot_k) if q.boots else 1.0
		if not carry(f, pull * scale, float(cfg.tug_mps2), dt):
			drop(q, "cover")
			return
	var dv := (pull - p.linear_velocity).limit_length(float(cfg.tug_mps2) * dt)
	p.apply_central_impulse(dv * p.mass * (float(cfg.arm_only_k) if q.arm else 0.86) * float(home.room.yields(f)))
	told["travel_m"] = maxf(float(told.get("travel_m", 0.0)), q.start.distance_to(q.at))


func _post() -> void:
	if age >= spec.duration_s:
		posts.clear()
		anchor.clear()
		return
	if age < _next:
		return
	_next = age + float(cfg.gate_s)
	for q: Dictionary in posts.duplicate():
		for item: Array in near(q.at, float(cfg.gate_m)):
			var p: VoxelPart = item[2]
			if not struck.has(item[0].get_instance_id()) and _touch(item[0], p, p.global_position, flat_aim(), 0.83, cfg.iron_kg, q.at):
				posts.erase(q)
				break
	if not anchor.is_empty():
		for item: Array in near(anchor.at, float(cfg.rod_m)):
			var p: VoxelPart = item[2]
			if not struck.has(item[0].get_instance_id()):
				_touch(item[0], p, p.global_position, anchor.at.direction_to(p.global_position), 0.82, cfg.iron_kg, anchor.at)


func work(dt: float) -> void:
	if retired or not home.live() or not is_instance_valid(source):
		for q: Dictionary in leads.duplicate():
			drop(q, "released")
		posts.clear()
		anchor.clear()
		coat = 0.0
		held = -1.0
		_pending = false
		return
	if _pending:
		_pending = false
		var left := int(cfg.nova_n)
		var center := source.torso.global_position
		for item: Array in near(center, float(cfg.nova_m)):
			var p: VoxelPart = item[2]
			if not item[0] is Creature and friend(item[0]):
				continue
			var kg := Hand.take(self)
			if kg <= 0.0:
				break
			if not _touch(item[0], p, p.global_position, center.direction_to(p.global_position), 0.74, kg):
				Hand.release(self, p.global_position, kg, Art.lump())
			left -= 1
			if left <= 0:
				break
	ray = stream(dt)
	if not ray.is_empty() and age >= _next and _beam_n < int(cfg.beam_n) and ray.hit.get("fighter") != null:
		_beam_n += 1
		_next = age + float(cfg.beam_step_s)
		_touch(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 1.0 / int(cfg.beam_n), cfg.iron_kg)
	if not posts.is_empty() or not anchor.is_empty():
		_post()
	var f := sprung(true)
	if f != null:
		var foot: Vector3 = trap.at
		trap.clear()
		var p := leg(f)
		if is_instance_valid(p) and sees(foot + UP * 0.056, p.global_position):
			_touch(f, p, p.global_position, UP, 1.0, cfg.iron_kg, foot + UP * 0.12)
	for q: Dictionary in leads.duplicate():
		_pull(q, dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["arcane", "lightning"]:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			caught_magnet(p, p.pos)
			Hand.release(self, p.pos, p.mass_kg, Art.lump())
	for q: Dictionary in leads.duplicate():
		if (at.distance_to(q.at) <= r + float(cfg.iron_r_m) and sees(at, q.at)) or (at.distance_to(q.line) <= r and sees(at, q.line)):
			drop(q, "scrambled" if school == "lightning" else "broken")
	for post: Dictionary in posts.duplicate():
		if at.distance_to(post.at) <= r and sees(at, post.at):
			drop(post, "broken")
	if not anchor.is_empty() and at.distance_to(anchor.at) <= r and sees(at, anchor.at):
		drop(anchor, "broken")
	if coat > 0.0 and at.distance_to(orbit()) <= r:
		coat = 0.0
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	if not anchor.is_empty() and near_flat(at, anchor.foot, float(cfg.rod_m)):
		return anchor.foot
	for post: Dictionary in posts:
		if near_flat(at, post.foot, float(cfg.gate_m)):
			return post.foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not leads.is_empty():
		return [{"at":leads[0].at, "c":Art.BLUE, "e":1.56, "r":2.1}]
	if not anchor.is_empty():
		return [{"at":anchor.at, "c":Art.VIOLET, "e":1.34, "r":2.42}]
	return []
