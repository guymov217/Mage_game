extends "res://scripts/duel/pairs/pair_forms.gd"
## A real rock, a small cloud, and a crust on the actual wand.
## No mana or input samples are spent by its effect or by its removal.
const Art := preload("res://scripts/duel/pairs/soot_wand_art.gd")
const Gate := preload("res://scripts/duel/pairs/dust_gate.gd")
const MARK := &"soot_ink"
var stains := []
var puffs := []
var posts := []
var chimney := Vector3.INF
var ray := {}
var _next := 0.0
var _answer := {}
var _given_ash := {}
var _wave := false
var _beam_n := 0


func release_look() -> Dictionary:
	return {"chunks":Art.SHALE, "sparks":[Art.ASH, Art.PEARL], "light":Art.ASH, "n":11}


func busy() -> bool:
	return not stains.is_empty() or not posts.is_empty() or chimney.is_finite() or not puffs.is_empty() or _wave or not _answer.is_empty()


func bolt() -> void:
	var p := throw_body("earth", budget, _arrive, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		cue("rock_roll", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		var k := clampf(p.mass_kg * float(hit.speed) / maxf(budget, 0.01), 0.27, 1.0)
		_hit(f, hit.part, hit.at, hit.dir, k)
	else:
		_puff(hit.at, -hit.dir)
		note("crumble", hit.at)


func _puff(at: Vector3, way: Vector3) -> void:
	puffs.append({"at":at, "born":age})
	splash(at, (way + UP * 0.54).normalized(), 14, 2.4, 0.067, Art.SHALE)
	cue("impact_stone", at)


func burst() -> void:
	_wave = true
	set_coat(_shed)
	coat = float(cfg.burst_s)
	cue("stone_burst", ev.tip)


func nova() -> void:
	_wave = true
	cue("stone_burst", ev.tip)


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not posts.is_empty():
		lasting = true
		Gate.new().bind(self)
		cue("chunk_rise", posts[posts.size() >> 1])
		_next = float(cfg.arm_s)


## The explosion splashes back up an open shooting lane. Never let
## crossing a dirt curtain duplicate, interrupt, or steer the projectile.
func crossed(p: SolidPieces.Piece, at: Vector3) -> bool:
	var f := p.caster
	if p.school == "light":
		_wash(at, float(cfg.gate_m))
		return false
	if not home.can_hit(f) or _given_ash.has(f) or DuelDodge.passing(f):
		return false
	var end := skin_at(f, at)
	if at.distance_to(end) <= float(cfg.reply_m) and sees(at, end):
		_puff(at, -p.vel.normalized())
		_coat_tip(f, at)
		note("through", f)
	return false


## Beams do not own a flying piece. Clip the live aim to the first
## collider or Ward, and only dirty a crystal if its stream got across.
func _streams() -> void:
	for cs: Caster in home.room.hands():
		if not is_instance_valid(cs) or not cs.beam_held() or not is_instance_valid(cs.wizard):
			continue
		var f := cs.wizard.f
		if not home.can_hit(f) or friend(f) or _given_ash.has(f) or DuelDodge.passing(f):
			continue
		var beam_ev: CastEvent = cs.beam_state().ev
		if beam_ev.spec.subject == "light":
			continue
		var a := cs.wizard.tip()
		var d := a.direction_to(cs.beam_aim())
		var b := a + d * float(cfg.reply_m)
		var hit := SpellPhysics.beam_contact(a, b, f)
		if not hit.is_empty() and a.distance_to(hit.at) < float(cfg.reply_m):
			b = hit.at
		for foot: Vector3 in posts:
			var axis := Geometry3D.get_closest_points_between_segments(a, b, foot, foot + UP * float(cfg.gate_h))
			if axis[0].distance_to(axis[1]) > float(cfg.wall_half_m) / (int(cfg.wall_n) - 1) + 0.043 or not sees(a, axis[0]):
				continue
			_puff(axis[0], -d)
			_coat_tip(f, axis[0])
			note("stream", f)
			break


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	chimney = spot_ahead()
	if chimney.is_finite():
		lasting = true
		_next = float(cfg.arm_s)
		cue("chunk_rise", chimney)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	if h.school != "light":
		_answer = coat_hit(h, p.global_position)


func _reply() -> void:
	var q := _answer
	_answer = {}
	_puff(q.at, UP)
	for f: Fighter in others():
		if not coat_from(f, q) or (not f is Creature and friend(f)):
			continue
		var p := brushes(f, q.at, float(cfg.reply_m))
		if p != null and sees(q.at, p.global_position):
			var d: Vector3 = q.at.direction_to(p.global_position)
			if struck.has(f.get_instance_id()):
				_coat_tip(f, q.at)
			else:
				_hit(f, p, p.global_position, d, 0.51)
			break


func _hit(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f, dir, at, "earth"):
		return
	var h := blow(f, p, at, dir, budget * k, "earth")
	if h == null:
		return
	if spec.form != "bolt" or p == f.head or p == f.torso:
		h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	_puff(h.point, -dir)
	if first:
		_coat_tip(f, h.point)
		var speed := float(cfg.shove_mps) * clampf(sqrt(k * spec.power), 0.8, 1.19)
		pay_off(f, (dir + UP * 0.17).normalized(), speed / maxf(Tuning.f("knockback.gain_hit"), 0.1), Art.print_of(), "earth")


func _coat_tip(f: Fighter, at: Vector3) -> void:
	if _given_ash.has(f):
		return
	_given_ash[f] = true
	var share_k := Tuning.f("combo.payload_share") * clampf(spec.power, 0.64, 1.0)
	if f is Creature:
		# No resource bar to hide. Heavy grit clings to the struck
		# body part and drags that part down for one short beat.
		var limb := brushes(f, at, float(cfg.reply_m))
		if is_instance_valid(limb) and not limb.freeze:
			var sec := float(cfg.grit_s) * float(home.room.dazes(f)) * share_k
			stains.append({"f":f,"limb":limb,"ends":age + sec,"tip":limb.global_position})
			note("grit", limb)
		return
	var cs: Caster = home.room.hand(f.slot)
	if not is_instance_valid(cs) or not is_instance_valid(cs.wizard) or cs.wizard.f != f or cs.pool.has_meta(MARK):
		return
	var w := cs.wizard
	var wand := w.held_wand()
	if not is_instance_valid(wand) or w.has_meta(MARK):
		return
	var id := get_instance_id()
	w.set_meta(MARK, id)
	cs.pool.set_meta(MARK, id)
	var sec := float(cfg.ink_s) * share_k
	stains.append({"f":f, "w":w, "wand":wand, "pool":cs.pool, "ci":cs.input, "ends":age + sec, "tip":w.tip(), "path":[]})
	note("coated", w)
	cue("steam_hiss", w.tip())


func _unstick(q: Dictionary) -> void:
	if q.has("limb"):
		return
	for obj: Variant in [q.w, q.pool]:
		if is_instance_valid(obj) and obj.get_meta(MARK, -1) == get_instance_id():
			obj.remove_meta(MARK)


func _clean(q: Dictionary, reason: String) -> void:
	_unstick(q)
	stains.erase(q)
	note(reason, q.tip)
	if reason in ["wiped","lit"]:
		splash(q.tip, UP, 10, 1.84, 0.047, [Art.ASH,Art.SOOT,Art.PEARL])
		cue("snow_glint", q.tip)


func _exit_tree() -> void:
	for q: Dictionary in stains:
		_unstick(q)
	super()


func retire() -> void:
	super()
	for q: Dictionary in stains:
		_unstick(q)
	stains.clear()
	posts.clear()
	coat = 0.0
	chimney = Vector3.INF
	held = -1.0
	_answer.clear()
	_wave = false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _wipe(q: Dictionary) -> bool:
	var ci: CasterInput = q.ci
	if not is_instance_valid(ci) or not is_instance_valid(ci.cam) or ci.state() != "idle" or ci.fire_held:
		q.path.clear()
		return false
	var facing := Vector2(ci.cam.yaw, ci.cam.pitch)
	var span := Tuning.f("combo.soot_wand.wipe_s")
	var mindeg := deg_to_rad(float(cfg.wipe_deg))
	while not q.path.is_empty() and age - q.path[0].t > span:
		q.path.pop_front()
	for sample: Dictionary in q.path:
		var change := Vector2(angle_difference(sample.at.x, facing.x), facing.y - float(sample.at.y))
		if change.length() >= mindeg:
			return true
	q.path.append({"at":facing, "t":age})
	return false


func _rest(q: Dictionary, dt: float) -> void:
	if not home.can_hit(q.f) or age >= q.ends:
		_clean(q, "clear")
		return
	if q.has("limb"):
		var p: VoxelPart = q.limb
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			_clean(q, "clear")
			return
		q.tip = p.global_position
		var kg := p.mass * float(home.room.yields(q.f))
		p.apply_central_impulse(Vector3.DOWN * kg * dt * float(cfg.grit_mps2))
		return
	var w: Wizard = q.w
	if not is_instance_valid(w) or w.f != q.f or not is_instance_valid(q.wand) or w.held_wand() != q.wand:
		_clean(q, "dropped")
		return
	q.tip = w.tip()
	if _wipe(q):
		_clean(q, "wiped")


func _send_wave() -> void:
	_wave = false
	var shell := spec.form == "burst"
	var at := source.torso.global_position
	var radius := float(cfg.burst_m) if shell else float(cfg.nova_m)
	for item: Array in near(at, radius):
		var f: Fighter = item[0]
		var p: VoxelPart = item[2] if f is Creature or shell else leg(f)
		if is_instance_valid(p) and sees(at, p.global_position):
			_hit(f, p, p.global_position, at.direction_to(p.global_position), 0.62 if shell else 0.78)


func _vents() -> void:
	if age >= spec.duration_s:
		posts.clear()
		chimney = Vector3.INF
		return
	if age < _next:
		return
	_next = age + float(cfg.gate_s)
	var spots := posts if not chimney.is_finite() else [chimney]
	for foot: Vector3 in spots:
		var at := foot + UP
		var r := float(cfg.rod_m) if chimney.is_finite() else float(cfg.gate_m)
		for item: Array in near(at, r):
			var p: VoxelPart = item[2]
			var way := at.direction_to(p.global_position) if chimney.is_finite() else flat_aim()
			_hit(item[0], p, p.global_position, way, 0.67)


func work(dt: float) -> void:
	puffs = puffs.filter(func(q): return age - float(q.born) < float(cfg.puff_s))
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	if _wave:
		_send_wave()
	if not _answer.is_empty():
		_reply()
	if not posts.is_empty() or chimney.is_finite():
		_vents()
	if not posts.is_empty():
		_streams()
	if not trap.is_empty() and age >= float(trap.arm):
		for f: Fighter in others():
			if (not f is Creature and friend(f)) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or DuelDodge.passing(f):
				continue
			var p := leg(f)
			if not is_instance_valid(p) or not sees(trap.at + UP * 0.089, p.global_position):
				continue
			note("sprung", f)
			trap.clear()
			_hit(f, p, p.global_position, UP, 0.83)
			break
	ray = stream(dt)
	if not ray.is_empty() and age >= _next and _beam_n < int(cfg.beam_n) and ray.hit.get("fighter") != null:
		_next = age + float(cfg.beam_s)
		_beam_n += 1
		_hit(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 1.0 / int(cfg.beam_n))
	for q: Dictionary in stains.duplicate():
		_rest(q, dt)


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"crosswind") and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.air_rad) if (at - p.pos).cross(p.vel).y >= 0.0 else -float(cfg.air_rad))
			p.set_meta(&"crosswind", true)
			note("deflected", p.pos)


func _wash(at: Vector3, r: float) -> void:
	for q: Dictionary in stains.duplicate():
		if at.distance_to(q.tip) <= r + float(cfg.tip_m) and sees(at, q.tip):
			_clean(q, "lit")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light" and not retired:
		_wash(at, r)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	for q: Dictionary in stains.duplicate():
		var point := Geometry3D.get_closest_point_to_segment(q.tip, a, b)
		if skin == q.f or point.distance_to(q.tip) <= width + float(cfg.tip_m):
			_clean(q, "lit")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.gate_m)):
			return foot
	if chimney.is_finite() and near_flat(chimney, at, float(cfg.rod_m)):
		return chimney
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
