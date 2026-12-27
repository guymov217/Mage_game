extends "res://scripts/duel/pairs/relay_light.gd"
## A chimney draws the atmosphere upward. A fighter receives a hop on
## entry and is then free to jump or leave even when several cores overlap.
const Flow := preload("res://scripts/duel/pairs/thermal_flow.gd")
const Art := preload("res://scripts/duel/pairs/thermal_art.gd")
var cores := []
var _lifted := {}
var _scan := 0.0
var _follow := {}
var _quenched := []
var _self := false


func start() -> void:
	super()
	# A wall and a rune already count as zones. Other releases
	# can also leave a column or draw one along a held beam.
	if held >= 0.0 or not cores.is_empty():
		lasting = true


func release_look() -> Dictionary:
	return {"chunks":[Art.MINT, Art.SEA], "sparks":[Art.MINT, Art.GOLD], "light":Art.MINT, "n":11}


func busy() -> bool:
	return super() or not cores.is_empty()


func _height(foot: Vector3) -> float:
	var h := float(cfg.height_m)
	var q := PhysicsRayQueryParameters3D.create(foot + UP * 0.09,foot + UP * h,MASK)
	var roof := get_world_3d().direct_space_state.intersect_ray(q)
	return h if roof.is_empty() else maxf(0.0, float(roof.position.y) - foot.y - 0.13)


func _core(at: Vector3, k: float) -> Dictionary:
	if not at.is_finite() or _quenched.any(func(p): return p.distance_to(at) < 0.7):
		return {}
	if not cores.is_empty():
		for old: Dictionary in cores:
			if old.at.distance_to(at) < 0.31 and float(old.lift) < 0.1:
				return old
	var h := _height(at)
	if h < float(cfg.clear_m):
		return {}
	var life := Tuning.f("combo.thermal.duration_s") * (0.66 if spec.form in ["burst","beam","nova"] else 1.0)
	if spec.form in ["wall","raise","imbue"]:
		life = minf(spec.duration_s,Tuning.f("combo.thermal.duration_s") * 1.49)
	var core := {"at":at,"born":age,"end":age + life,"r":Tuning.f("combo.thermal.radius_m") * clampf(0.58 + k,0.72,1.0),
		"h":h,"lift":0.0,"k":k,"phase":rng.randf() * TAU}
	if cores.size() >= int(cfg.max_columns):
		cores.pop_front()
	cores.append(core)
	if not told.has("chimney"):
		cue("vent_blow",at)
	note("chimney",at)
	return core


func _hop(f: Fighter, core: Dictionary, own := false) -> void:
	if _lifted.has(f) or core.is_empty() or not is_instance_valid(f.torso):
		return
	var above := f.head.global_position if is_instance_valid(f.head) and not f.head.severed else f.torso.global_position
	if not sees(above,above + UP * float(cfg.clear_m)):
		return
	if not own and (Knockback.guarded(f) or not RuneTrap.claim_control(f, 0.27 * float(home.room.dazes(f)))):
		return
	var top := float(cfg.hop_mps) * clampf(sqrt(float(core.k)),0.63,1.0)
	if own:
		top = maxf(float(cfg.self_mps), minf(6.0, f.torso.linear_velocity.y + float(cfg.jump_boost_mps)))
	else:
		top *= float(home.room.yields(f))
	if top <= 0.0:
		return
	_lifted[f] = true
	if not f is Creature:
		f.jump_t = maxf(f.jump_t,2.0 * top / 9.8)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			var dv := clampf(top - part.linear_velocity.y,0.0,top)
			part.apply_central_impulse(UP * dv * part.mass)
	note("soared" if own else "hop", f)


func focus(hit: Dictionary, at: Vector3, dir: Vector3, k: float) -> void:
	var base := ground(at - dir * 0.08)
	if not base.is_finite():
		return
	var core := _core(base,k)
	if hit.get("fighter") != null:
		var f: Fighter = hit.fighter
		if skin_hit(f,hit.part,dir,k * 0.66,Art.MINT) != null:
			_hop(f,core)


func wall() -> void:
	super()
	for p: Vector3 in posts:
		_core(p,0.8)


func crossing(f: Fighter, foot: Vector3) -> void:
	for core: Dictionary in cores:
		if core.at.distance_to(foot) < 0.14:
			_enter(f,core)
			return


func nova() -> void:
	super()
	for foot: Vector3 in ring(8,spec.radius_m * 0.77):
		_core(foot,0.47)


func halo_light(f: Fighter) -> void:
	relay(f,halo,true,0.66)


func raise() -> void:
	super()
	if lamp.is_finite():
		_follow = _core(lamp - UP * float(cfg.rise_m),1.0)


func lamp_light(f: Fighter, dt: float) -> void:
	if _follow.is_empty():
		return
	var d: Vector3 = (skin_at(f,lamp) - lamp).slide(UP)
	var foot := ground(_follow.at + d.limit_length(float(cfg.roll_mps) * dt))
	if foot.is_finite() and absf(foot.y - float(_follow.at.y)) < 0.31 and sees(lamp,foot + UP*float(cfg.rise_m)):
		_follow.at = foot
		_follow.h = _height(foot)
		lamp = foot + UP * float(cfg.rise_m)


func imbue() -> void:
	super()
	_follow = _core(feet_point(),1.0)


func _enter(f: Fighter, core: Dictionary) -> void:
	if _lifted.has(f) or struck.has(f.get_instance_id()) or not home.can_hit(f):
		return
	var foot: Vector3 = core.at
	var at := foot + UP * clampf(f.torso.global_position.y - foot.y,0.15,float(core.h))
	var p := brushes(f,at,float(core.r) + 0.1)
	if p == null or not sees(at,p.global_position):
		return
	var d := flat_aim()
	if skin_hit(f,p,d,float(core.k) * 0.53,Art.MINT,"blunt") != null:
		_hop(f,core)


func _remove(core: Dictionary) -> void:
	cores.erase(core)
	if core == _follow:
		_follow = {}
		lamp = Vector3.INF


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school != "earth":
		return
	for core: Dictionary in cores.duplicate():
		var base: Vector3 = core.at
		if base.distance_to(at) <= r + float(core.r) and sees(base + UP * 0.11, at + UP * 0.04):
			splash(base,UP,12,1.7,0.061,[Art.GOLD,Art.SEA],0.5)
			_quenched.append(base)
			_remove(core)
			note("weighed",base)


func work(dt: float) -> void:
	super(dt)
	if retired:
		cores.clear()
		return
	for core: Dictionary in cores.duplicate():
		var left := float(core.end) - age
		if left <= 0.0:
			_remove(core)
			continue
		core.lift = float(core.h) * (1.0 - smoothstep(0.0,float(cfg.falloff_s),left))
		if float(core.lift) > 0.23:
			continue
		if spec.form == "imbue":
			if not _self and coat > 0.0 and (source.jump_t > 0.0 or age >= 0.42) and flat_gap(source,core.at) < float(core.r):
				_self = true
				_hop(source,core,true)
			continue
		for f: Fighter in others():
			if not _lifted.has(f) and flat_gap(f,core.at) <= float(core.r) + 0.13:
				_enter(f,core)
	if spec.form == "wall" and cores.is_empty():
		posts.clear()
	if not cores.is_empty() and age >= _scan:
		var span := float(cfg.scan_s)
		_scan = age + span
		Flow.draw(self,span)
		for core: Dictionary in cores:
			Flow.toss(self,core,span)


func paint(out: Array) -> void:
	paint_light(out,Art.MINT)
	Art.paint(self,out)


func glows() -> Array:
	if not cores.is_empty():
		return [{"at":cores[0].at + UP * (0.4 + float(cores[0].lift)),"c":Art.MINT,"e":0.61,"r":1.63}]
	return []
