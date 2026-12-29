extends "res://scripts/duel/pairs/waxing_flight.gd"
## One finite branch per discharge. A branch can end at wet ground, a
## metal prop or a body. Never pay a Ward beyond a blocked segment.
const PathArc := preload("res://scripts/duel/pairs/arc_path.gd")
const EarthPin := preload("res://scripts/duel/pairs/ground_arc.gd")
var link_slots := 0
var tick_due := {}
var _paths := []


func start() -> void:
	link_slots = Tuning.i("lightning.chain_links")
	super()


func _line(a: Vector3, b: Vector3, secondary: bool, k: float) -> void:
	if arcs.size() < 11:
		arcs.append({"a":a,"b":b,"link":secondary,"k":clampf(k,0.76,1.42),"born":age})


func radius_of(k: float) -> float:
	return minf(Tuning.f("lightning.chain_range_m"),float(cfg.jump_m)*k) if distance_body else Tuning.f("lightning.chain_range_m")


func _fork(root: Dictionary, k: float, visited := []) -> void:
	if link_slots <= 0 or spec.form == "imbue":
		return
	var r := radius_of(k)
	note("hop_m",r)
	var choices := PathArc.conductors(self,root.at)
	var current := root
	while link_slots > 0:
		var available := []
		for q: Dictionary in choices:
			if q.has("f") and (not eligible(q.f) or struck.has(q.f.get_instance_id())):
				continue
			if q.get("prop") != null and (q.prop == current.get("prop") or q.prop in visited):
				continue
			if q.at.distance_squared_to(current.at) > 0.01:
				available.append(q)
		var pick := PathArc.nearest(self,available,current.at,r,Vector3.ZERO,current)
		if pick.is_empty():
			break
		choices.erase(pick)
		link_slots -= 1
		var hit := PathArc.segment(self,current.at,pick.at,current,pick,true)
		_line(current.at,hit.at,true,0.89)
		if hit.kind not in ["body","wet","pool","metal"]:
			return
		if current.get("prop") != null:
			visited.append(current.prop)
		if is_instance_valid(hit.f):
			# A body cannot conduct unless this precise hop was delivered.
			_shock(hit.f,hit.part,hit.at,(current.at as Vector3).direction_to(hit.at),Tuning.f("combo.chain_link_share"),true,k,visited)
			return
		current = hit
		note("links",Tuning.i("lightning.chain_links") - link_slots)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if live_edge and distance_body and spec.form == "beam" and EarthPin.stop(court,jet.from,at).is_finite():
		note("grounded",at)
		return false
	if struck.has(f.get_instance_id()):
		if spec.form == "beam" and age >= float(tick_due.get(f.get_instance_id(),INF)) and not warded(f,d,at,"lightning"):
			tick_due[f.get_instance_id()] = age + float(cfg.beam_tick)
			var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
			var h := blow(f,p,at,d,budget*0.085,"lightning","burn")
			if h != null:
				h.set_meta(&"school_trial",true)
				h.set_meta(&"bone_safe",true)
				eats(h,float(cfg.pit_m)*0.46)
				_watch_section(h,f,p,cells,{"pulse":true,"charge":float(cfg.charge)*0.22})
		return false
	if warded(f,d,at,"lightning"):
		return false
	var k := level if distance_body else 1.0
	return _shock(f,p,at,d,frac,false,k)


func _shock(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, power: float, linked: bool, k: float, visited := []) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var weight := power * (load_k(k) if distance_body else 1.0)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,d,budget * float(cfg.impact) * weight,"lightning","burn")
	if h == null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"current_link",linked)
	var charge := float(cfg.charge) * weight * (Tuning.f("combo.payload_share") if distance_body else 1.0)
	eats(h,float(cfg.pit_m)*maxf(0.52,sqrt(weight)))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var kick := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(weight))
	_watch_section(h,f,p,cells,{"at":h.point,"flat":flat,"charge":charge,"linked":linked,"kick":kick,"level":k,"visited":visited})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var p := _accepted_section(q)
		if p == null:
			continue
		var f: Fighter = q.f
		if q.get("crash",false):
			pay_off(f,q.axis,1.36,DrawGauge.pay("air"),"earth")
			note("bystander",f.get_instance_id())
			continue
		# The director already applied the physical burn, without charge.
		# Deliver the charge exactly once, to its surviving receiver.
		q.h.charge_e = q.charge
		var spot: Vector3 = q.get("at", q.h.point)
		SpellHits.element_side(q.h,f,p,spot)
		if q.get("pulse",false):
			note("sustain",f.get_instance_id())
			continue
		_accepted_arc(f,p,spot,q.flat,q.linked,q.level,q.kick,q.visited)


func _accepted_arc(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, linked: bool, k: float, kick: float, visited: Array) -> void:
	if linked:
		note("linked_body",f.get_instance_id())
		note("links",Tuning.i("lightning.chain_links") - link_slots)
	else:
		tick_due[f.get_instance_id()] = age + float(cfg.beam_tick)
	if distance_body or not linked:
		react_to_arc(f,p,flat,linked,k)
	pay_off_at(f,flat,kick/maxf(0.1,Tuning.f("knockback.gain_hit")),DrawGauge.pay("ice"),"lightning",p,at)
	if not linked:
		note("pressure",f.get_instance_id())
		note("scale_hit",k if distance_body else float(told.get("measured",1.0)))
		if spec.form == "imbue":
			note("returned",f.get_instance_id())
	if pops.size() < 7:
		pops.append({"at":at,"k":k,"born":age})
	cue("fuse_spit",at)
	if not retired and link_slots > 0 and spec.form != "imbue":
		note("hop_m",radius_of(k))
		_paths.append({"f":f,"part":p,"at":at,"lp":p.to_local(at),"k":k,"visited":visited})


# HitQueue is iterating during landed. Continue in the next simulation
# step, never append to the queue that is about to be replaced.
func after(dt: float) -> void:
	super(dt)
	for q: Dictionary in _paths.duplicate():
		_paths.erase(q)
		if retired or link_slots <= 0 or not eligible(q.f):
			continue
		var p: VoxelPart = q.part
		if not is_instance_valid(p) or p.fighter != q.f or p.severed or p.missing or p.stone or p.freeze:
			continue
		var at := p.to_global(q.lp)
		if q.at.distance_to(at) > 0.58 or not sees(q.at,at):
			continue
		_fork({"at":at,"f":q.f,"part":p,"prop":null,"collider":p},q.k,q.visited)


func busy() -> bool:
	return not _paths.is_empty() or super()


func retire() -> void:
	_paths.clear()
	super()


func react_to_arc(_f: Fighter, _p: VoxelPart, _flat: Vector3, _linked: bool, _k: float) -> void: pass


func on_surface(hit: Dictionary, k: float) -> void:
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if (b != null and b.kind in PathArc.Pulse.METALS) or home.soaked(hit.at):
		_fork({"at":hit.at,"f":null,"prop":b,"collider":hit.get("collider")},k)
