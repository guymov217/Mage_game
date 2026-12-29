extends "res://scripts/duel/pairs/waxing_flight.gd"
## The only permitted second stage is an old injury rechecked after a
## paid, full-size, long-range cut. Floor forms are never finishers.
const Hook := preload("res://scripts/duel/pairs/hook_line.gd")
var _ledger := {}
var _finished := false
var _sounded := false


func start() -> void:
	super()
	court.hits.landed.connect(_confirm)
	_whistle(ev.tip,at_range(0.0))


func _whistle(at: Vector3, k: float) -> void:
	var pitch := lerpf(1.27,0.75,inverse_lerp(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),k))
	note("pitch",pitch)
	var d := VfxDirector.current
	if not is_instance_valid(d) or DisplayServer.get_name() == "headless" or d.cues.muted:
		return
	var info: Dictionary = d.cues.cues.get("stone_whistle",{})
	var path: String = d.cues._take_path(info,1)
	if not path.is_empty():
		d.cues._play(path,at,float(info.get("db",0.0))-2.0,pitch,float(info.get("from_s",0.0)))


func upkeep(_dt: float) -> void:
	if not _sounded:
		for p: SolidPieces.Piece in thrown:
			var distance := p.pos.distance_to(ev.tip)
			if p.in_flight() and _original_body(p) and distance >= Tuning.f("size.grow_range_m") * 0.73:
				_sounded = true
				_whistle(p.pos,at_range(distance))
				return


func _ready_cut(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	return not f is Creature and not p.stone and p.frozen_until <= VoxelPart.clock() and not SpellHits.turned_by_ice(p, "cut", "blades") and Hook.prepared(f, p, at)


func _height_limit(f: Fighter, p: VoxelPart) -> int:
	# Even if all chips were in a single slice of the narrowest
	# section, the ordinary lost-share test must remain negative.
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca") != null else 1
	var layers := maxi(1, p.grid[axis])
	var fraction := float(f.sever_rules.get("stage_lost_share", 0.0))
	return maxi(0, ceili(fraction * float(p.fx.size()) / layers) - 1)


func _impact(f: Fighter, p: VoxelPart, point: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,point,"blades"):
		return false
	if p.stone or p.frozen_until > VoxelPart.clock() or SpellHits.turned_by_ice(p,"cut","blades"):
		note("shattered",p)
		return false
	var at := point if f is Creature else _comes_in(p,point,d)
	var full := live_edge and not reverse and spec.form in ["bolt","burst","beam"] and reached_m >= Tuning.f("size.grow_range_m") and level >= Tuning.f("size.max_scale")
	var prior := full and not _finished and _ready_cut(f,p,at)
	var power := frac * load_k(level)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,d,budget * power * float(cfg.impact),"blades","cut")
	if h == null:
		return false
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"wax_cast",get_instance_id())
	var depth := lerpf(float(cfg.min_depth),float(cfg.deep_k),clampf(power,0.0,1.0))
	h.set_meta(&"depth_k",minf(depth,float(cfg.core_k)) if p in [f.head,f.torso] else depth)
	SpellHits.set_edge(h,side*float(cfg.edge_m)*level)
	SpellHits.set_cast(h,_ledger)
	if not f is Creature:
		var ceiling := _height_limit(f,p)
		if _ready_cut(f,p,at):
			ceiling = maxi(ceiling,p.fx.size() - p.alive_count + Tuning.i("chip.vox_min"))
		h.set_meta(&"drop_limit",ceiling)
	if prior:
		h.set_meta(&"prior_stage",p.get_instance_id())
	var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps) * sqrt(power))
	_watch_section(h,f,p,cells,{"at":at, "d":d, "push":push, "level":level})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section == null:
			continue
		q.h.set_meta(&"wax_receipt",true)
		if q.h.has_meta(&"prior_stage"):
			note("qualified",section)
		_cut_reply(q.f,q.h,q.d,q.at,q.push,q.level)


func _cut_reply(f: Fighter, h: HitEvent, d: Vector3, at: Vector3, push: float, k: float) -> void:
	pay_off(f,d,push / maxf(0.1,Tuning.f("knockback.gain_hit")),DrawGauge.pay("ice"),"blades")
	if pops.size() < 6:
		pops.append({"at":at,"k":k,"born":age})
	cue("impact_blades_body",at)
	note("pressure",f.get_instance_id())
	note("depth",h.get_meta(&"depth_k"))
	note("scale_hit",k)
	if spec.form == "imbue":
		note("returned",f.get_instance_id())


func _confirm(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+blades":
		return
	if retired or _finished or not h.has_meta(&"wax_receipt") or h.get_meta(&"wax_cast", 0) != get_instance_id() or not h.has_meta(&"prior_stage"):
		return
	if not is_instance_valid(p) or p.get_instance_id() != int(h.get_meta(&"prior_stage")) or p.fighter != f or not eligible(f):
		return
	if float(res.get("dmg", 0.0)) <= 0.0 or res.get("blocked", false) or res.get("stopped", false) or not _ready_cut(f, p, h.point) or _ledger.has("severed_part"):
		return
	var kept := PackedInt32Array()
	for i in p.alive.size():
		if p.alive[i]:
			kept.append(i)
	if kept.is_empty():
		return
	var detached := {"severed":[], "removed":[]}
	f.sever(p, detached, kept)
	if p.severed:
		_finished = true
		_ledger["severed_part"] = p.part_name
		h.set_meta(&"severed_part", p.part_name)
		note("finished", p)
		cue("bone_click", h.point)
