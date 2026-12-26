extends "res://scripts/duel/pairs/pair_forms.gd"
## Lantern. A drifting glass orb and its falling fire belong to one zone.
## Contacts, coals and hot patches debit the same budget on each victim.
const Drift := preload("res://scripts/duel/pairs/lantern_drift.gd")
const Art := preload("res://scripts/duel/pairs/lantern_art.gd")
var motes := []
var coals := []
var patches := []
var ray := {}
var _heat := {}
var _hit_coal := {}
var _wood := {}
var _light := 0.0
var _floor_due := 0.0
var _air_from := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks": [Art.SILK, Art.GLASS], "sparks": [Art.HONEY, Art.FIRE], "light": Art.SILK, "n": 13}


func busy() -> bool:
	return not motes.is_empty() or not coals.is_empty() or not patches.is_empty()


func _hang(at: Vector3, mode := "park", velocity := Vector3.ZERO) -> void:
	if not at.is_finite():
		return
	var seconds := Tuning.f("levitation.hang_s")
	if mode == "sail":
		seconds += float(cfg.range_m) / float(cfg.travel_mps)
	elif mode == "shoulder":
		seconds = minf(seconds, coat)
	motes.append({"at": at, "start": at, "mode": mode, "held": false, "vel": velocity, "ends": age + seconds,
		"check": age, "next": age + Tuning.f("combo.lantern.drip_s") * 0.43, "turned": false,
		"seek": age, "goal": at, "seed": motes.size()})
	lasting = true


func bolt() -> void:
	_hang(ev.tip, "sail", ev.aim_dir * float(cfg.travel_mps))
	cue("fuse_light", ev.tip)


func burst() -> void:
	var d := flat_aim()
	var base := feet_point() + d * float(cfg.burst_m) + UP * float(cfg.low_m)
	for i in range(-1, 2):
		var at := base + d.cross(UP) * i * float(cfg.spread_m)
		if sees(ev.tip, at):
			_hang(ev.tip, "fan")
			motes.back().goal = at
	cue("fire_wave", ev.tip)


func beam() -> void:
	super()
	_hang(ev.tip, "tow")
	cue("charge_hum_rise", ev.tip)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		var top := foot + UP * float(cfg.high_m)
		if sees(foot + UP * 0.09, top):
			_hang(top)
	if not motes.is_empty():
		cue("fuse_light", motes[motes.size() >> 1].at)


func nova() -> void:
	for foot: Vector3 in ring(int(cfg.nova_n), float(cfg.nova_m)):
		var top := foot + UP * float(cfg.high_m)
		if sees(foot + UP * 0.09, top):
			_hang(source.torso.global_position, "fan")
			motes.back().goal = top
	cue("charge_hum_rise", source.torso.global_position)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and sees(foot + UP * 0.09, foot + UP * float(cfg.high_m)):
		_hang(foot + UP * float(cfg.high_m), "chase")
		cue("fuse_light", foot)


func imbue() -> void:
	set_coat(_shed)
	_hang(Drift.shoulder(self), "shoulder")
	cue("fuse_light", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if is_instance_valid(p) and not motes.is_empty():
		note("shed")
		motes.front().next = age


func ignite_prop(collider: Object, at: Vector3) -> void:
	var b := SolidPieces.breakable_of(collider)
	if b == null or b.broken or b.kind != "wood" or _wood.has(b) or not is_instance_valid(Matter.current):
		return
	_wood[b] = true
	Matter.current.contact_prop(b, at, "fire", null, float(share.fire))
	note("kindled", at)


func burn(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, touch: bool) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if (touch and struck.has(id)) or (not touch and _hit_coal.has(id)):
		return false
	if d.is_zero_approx():
		d = flat_aim()
	if warded(f, d, at, "levitation"):
		return false
	var first := not struck.has(id)
	var heat := float(share.fire) - float(_heat.get(id, 0.0))
	if touch:
		heat *= 0.76
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		heat = 0.0
	var j := budget * float(cfg.contact_k if touch else cfg.ember_k)
	var h := blow(f, p, at, d, maxf(Tuning.f("combo.min_body_impact"), j), "levitation" if touch else "fire", "burn", heat)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	_heat[id] = float(_heat.get(id, 0.0)) + heat
	if not touch:
		_hit_coal[id] = true
	if first:
		eats(h, float(cfg.pit_m))
		var away := d.slide(UP).normalized()
		if away.is_zero_approx():
			away = flat_aim()
		pay_off(f, away, float(cfg.recoil_mps), {"kind": "smoulder", "burn_s": 0.37, "linger_s": 0.68}, "levitation")
		cue("fire_in" if heat > 0.0 else "steam_hiss", at)
	note("touched" if touch else "scalded", p.part_name)
	return true


func drop_coal(at: Vector3, turned: bool) -> void:
	coals.append({"at": at, "born": age, "speed": float(cfg.drop_mps), "turned": turned})
	note("dripped", at)


func _coal(s: Dictionary, dt: float) -> bool:
	var a: Vector3 = s.at
	s.speed += dt * float(cfg.fall_mps2)
	var b := a - UP * float(s.speed) * dt
	var skip: Array[RID] = []
	if not s.turned and is_instance_valid(source):
		skip.assign(home.room.own_rids(ev.slot))
	var q := PhysicsRayQueryParameters3D.create(a, b, SolidPieces.mask(), skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		s.at = b
		return age - float(s.born) < 1.4
	var at: Vector3 = hit.position
	var p := hit.collider as VoxelPart
	if p != null and p.fighter is Fighter:
		burn(p.fighter, p.host_part(int(hit.get("shape", -1))), at, Vector3.DOWN, false)
	else:
		ignite_prop(hit.collider, at)
		if (hit.normal as Vector3).y >= 0.55 and not home.soaked(at):
			_patch(at, s.turned)
	splash(at, UP, 5, 1.82, 0.035, [Art.FIRE, Art.HONEY], 1.03)
	return false


func _patch(at: Vector3, turned: bool) -> void:
	for hot: Dictionary in patches:
		if at.distance_to(hot.at) < 0.23:
			hot.ends = age + float(cfg.patch_s)
			hot.turned = hot.turned or turned
			return
	patches.append({"at": at, "ends": age + float(cfg.patch_s), "turned": turned})
	note("patch", at)


func _floor_fire() -> void:
	for hot: Dictionary in patches:
		for f: Fighter in others() + ([source] if hot.turned else []):
			if not home.can_hit(f) or _hit_coal.has(f.get_instance_id()):
				continue
			var reach := Tuning.f("combo.lantern.patch_m")
			var limb := brushes(f, hot.at + UP * 0.12, reach)
			if limb != null and sees(hot.at + UP * 0.12, limb.global_position):
				burn(f, limb, limb.global_position, UP, false)


func _trigger(f: Fighter) -> void:
	var floor_: Vector3 = trap.at
	trap.clear()
	var at := skin_at(f, floor_)
	var crown := at + UP * 1.04
	if not sees(floor_ + UP * 0.12, crown):
		return
	_hang(crown)
	drop_coal(crown, false)
	motes.back().next = age + Tuning.f("combo.lantern.drip_s")
	cue("fuse_spit", crown)


func work(dt: float) -> void:
	if retired:
		motes.clear()
		coals.clear()
		patches.clear()
		coat = 0.0
		held = -1.0
		return
	ray = stream(dt)
	var f := sprung()
	if f != null:
		_trigger(f)
	for mote: Dictionary in motes.duplicate():
		if not Drift.advance(self, mote, dt):
			if mote.mode == "shoulder":
				coat = 0.0
			motes.erase(mote)
		elif age >= _light:
			Drift.reveal(self, mote)
	if age >= _light:
		_light = age + float(cfg.light_s)
	for s: Dictionary in coals.duplicate():
		if not _coal(s, dt):
			coals.erase(s)
	patches = patches.filter(func(e): return age < float(e.ends) and not home.soaked(e.at))
	if age >= _floor_due:
		_floor_due = age + float(cfg.check_s)
		_floor_fire()


func _unhook(mote: Dictionary) -> void:
	if mote.mode == "shoulder":
		coat = 0.0
	elif mote.mode == "tow":
		held = -1.0
		ray.clear()


func water(at: Vector3, r: float) -> void:
	var prior := motes.size() + patches.size() + coals.size()
	for mote: Dictionary in motes.duplicate():
		if at.distance_to(mote.at) <= r + float(cfg.douse_m) and sees(at, mote.at):
			_unhook(mote)
			motes.erase(mote)
	patches = patches.filter(func(e): return at.distance_to(e.at) > r + Tuning.f("combo.lantern.patch_m"))
	coals = coals.filter(func(e): return at.distance_to(e.at) > r)
	if not trap.is_empty() and at.distance_to(trap.at) < r + float(trap.r):
		trap.clear()
		prior += 1
	if motes.size() + patches.size() + coals.size() < prior:
		cue("steam_hiss", at)
		splash(at, UP, 13, 1.9, 0.069, [Art.SILK, Color("cccbd4")])
		note("doused", at)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "air":
		_air_from = from
	if school != "gravity":
		return
	for mote: Dictionary in motes.duplicate():
		if at.distance_to(mote.at) <= r + float(cfg.orb_m):
			_unhook(mote)
			motes.erase(mote)
			drop_coal(mote.at, mote.turned)
			note("fell", mote.at)


func gust(at: Vector3, r: float) -> void:
	for mote: Dictionary in motes:
		if at.distance_to(mote.at) > r + float(cfg.orb_m) or not sees(at, mote.at):
			continue
		var d := (_air_from.direction_to(at) if _air_from.is_finite() else at.direction_to(mote.at)).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		_unhook(mote)
		mote.mode = "wind"
		mote.turned = true
		mote.vel = d * float(cfg.gust_mps)
		mote.ends = minf(float(mote.ends), age + Tuning.f("levitation.hang_s"))
		note("wind", d)
	_air_from = Vector3.INF


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for mote: Dictionary in motes:
		if near_flat(mote.at, at, float(cfg.orb_m)):
			return mote.at
	for hot: Dictionary in patches:
		if near_flat(hot.at, at, Tuning.f("combo.lantern.patch_m")):
			return hot.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
