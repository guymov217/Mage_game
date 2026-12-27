extends "res://scripts/duel/pairs/relay_light.gd"
## The line cuts only the point seen now. Dwell requires the same surface,
## the same patch on it, no step by the target and no gap in illumination.
const Art := preload("res://scripts/duel/pairs/surgical_art.gd")
var scores := []
var blocks := []
var tracked := {}
var _axis := Vector3.ZERO
var _strong := false
var _last_spot := Vector3.INF
var _last_fired := -1.0
var _prop_cost := {}
var _lens_at := Vector3.INF
var _beam_serial := 0


func release_look() -> Dictionary:
	return {"chunks":[Art.INK,Art.AMBER],"sparks":[Art.WHITE,Art.PINK],"light":Art.WHITE,"n":9}


func busy() -> bool:
	return super() or not scores.is_empty()


func burst() -> void:
	var d := ev.aim_dir.normalized()
	var e := d.cross(UP).normalized()
	if e.is_zero_approx():
		e = Vector3.RIGHT
	for i in range(-1,2):
		var offset := e.cross(d).normalized() * float(cfg.spacing_m) * i
		if sees(ev.tip,ev.tip+offset):
			shine(ev.tip + offset,d,1.0/3.0)


func _break_contact() -> void:
	if not tracked.is_empty():
		note("broke",tracked.at)
		tracked.clear()
	_strong = false
	_last_spot = Vector3.INF


func _still(item: Node3D, at: Vector3, f: Fighter) -> bool:
	if spec.form != "beam":
		return false
	if not is_instance_valid(item):
		_break_contact()
		return false
	var loc := item.to_local(at)
	var foot := f.torso.global_position if is_instance_valid(f) else item.global_position
	if not tracked.is_empty() and (not is_instance_valid(tracked.item) or tracked.item != item
			or age > float(tracked.last) + float(cfg.beat_s) * 1.71
			or at.distance_to(tracked.at) > float(cfg.step_m)
			or loc.distance_to(tracked.loc) > float(cfg.hold_m)
			or (foot - (tracked.foot as Vector3)).slide(UP).length() > float(cfg.step_m)):
		_break_contact()
	if tracked.is_empty():
		tracked = {"item":item,"loc":loc,"at":at,"foot":foot,"born":age,"last":age}
		note("watch",at)
	tracked.last = age
	return age - float(tracked.born) >= Tuning.f("combo.surgical.dwell_s")


func _dull(at: Vector3) -> bool:
	for dirt: Dictionary in blocks:
		if at.distance_to(dirt.at) <= float(dirt.r):
			return true
	return false


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school != "earth":
		return
	blocks.append({"at":at,"r":r + float(cfg.hold_m),"end":age + float(cfg.earth_s)})
	if not tracked.is_empty() and _dull(tracked.at):
		_break_contact()
		note("dull",at)


func _edge(at: Vector3,d: Vector3) -> Vector3:
	var line := Vector3.ZERO
	if _last_spot.is_finite():
		line = (at - _last_spot).slide(d)
	if line.length() < 0.013:
		line = d.cross(UP)
	if line.length_squared() < 0.0001:
		line = Vector3.RIGHT.slide(d)
	return line.normalized() * float(cfg.span_m)


func _etch(p: Node3D,at: Vector3,d: Vector3) -> void:
	if not is_instance_valid(p):
		return
	if scores.size() >= 13:
		scores.pop_front()
	scores.append({"item":p,"at":p.to_local(at),"edge":p.global_basis.inverse()*_axis,
		"n":p.global_basis.inverse()*-d,"born":age,"strong":_strong})
	splash(at,-d,4,1.22,0.031,[Art.AMBER,Art.PINK],1.4)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	_beam_serial += 1
	if hit.is_empty():
		_break_contact()
		return
	var f: Fighter = hit.get("fighter")
	var item := hit.get("collider") as Node3D
	var d := dir.normalized()
	var dull := _dull(at)
	if dull:
		_break_contact()
		note("dull",at)
	_strong = not dull and _still(item,at,f)
	_axis = _edge(at,d)
	_last_spot = at
	_last_fired = age
	if f != null:
		var p := hit.get("part") as VoxelPart
		if not is_instance_valid(p) or p.severed or p.missing or f == source or not home.can_hit(f) or DuelDodge.passing(f) or warded(f,d,at,"light"):
			_break_contact()
			return
		var first := not struck.has(f.get_instance_id())
		var take := k * (float(cfg.dull_k) if dull else 1.0)
		var h := blow(f,p,at,d,budget * take,"light","cut")
		if h == null:
			return
		if first:
			var away := d.slide(UP)
			pay_off(f,away.normalized() if away.length()>0.06 else flat_aim(),float(cfg.recoil_mps),Art.flash(),"light")
			cue("impact_blades_body",h.point)
		_etch(p,h.point,d)
		note("score",h)
	else:
		var block := SolidPieces.breakable_of(item)
		if block != null and not block.broken and block.kind not in ["glass","ice"]:
			var used := float(_prop_cost.get(block,0.0))
			var cost := minf(float(cfg.prop_J)*(1.39 if _strong else 1.0),budget - used)
			if not dull and cost >= Breakable.J_MIN and (used == 0.0 or _strong):
				_prop_cost[block] = used + cost
				block.struck(at,cost,d)
		_etch(item,at,d)
		note("line",at)
	if _strong:
		note("deeper",at)


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", _heat := 0.0) -> HitEvent:
	if J <= 0.0 or not is_instance_valid(HitQueue.current):
		return null
	var h := HitEvent.new()
	h.caster_id = source.slot
	h.school = school
	h.spell_name = spec.name
	h.kind = kind
	h.point = at if f is Creature else _comes_in(part,at,way)
	h.normal = -way
	h.velocity = way * float(cfg.strike_mps)
	h.mass_kg = J / float(cfg.strike_mps)
	h.can_sever = false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"no_auto_ignite",true)
	h.set_meta(&"pair","light+blades")
	h.set_meta(&"school_trial",true)
	h.set_meta(&"depth_k", float(cfg.deep_k) if _strong else float(cfg.shallow_k))
	h.set_meta(&"wsz",float(cfg.width_k))
	SpellHits.set_edge(h,_axis)
	if not home.room.strike(self,f,h,J):
		HitQueue.current.push(h,f,part,J,h.point,cast_id,way)
	struck[f.get_instance_id()] = true
	return h


func crossing(f: Fighter,foot: Vector3) -> void:
	if not struck.has(f.get_instance_id()):
		relay(f,foot + UP*0.42,true,0.78)


func lamp_light(f: Fighter, _dt: float) -> void:
	if age < _optic_next:
		return
	if not _lens_at.is_finite():
		_lens_at = skin_at(f,lamp)
	_optic_next = age + float(cfg.beat_s)*1.84
	var gap := lamp.distance_to(_lens_at)
	if gap > 0.04:
		shine(lamp,lamp.direction_to(_lens_at),0.18,minf(float(cfg.hunt_m),gap+0.49))
	else:
		relay(f,lamp,false,0.18)


func raise() -> void:
	super()
	if lamp.is_finite():
		var offset := lamp - flat_aim()*0.67
		if sees(lamp,offset):
			lamp = offset


func palm(_dt: float,last: Vector3,tip: Vector3) -> void:
	if age < _optic_next or not last.is_finite() or not is_instance_valid(source.torso):
		return
	var step := last.distance_to(tip)
	if step < float(cfg.palm_step_m) or step > 0.68:
		return
	_optic_next = age + 0.072
	_last_spot = last
	shine(last,last.direction_to(tip),0.32,step+0.09)
	var hand := casting_arm()
	if is_instance_valid(hand):
		shine(tip,hand.global_position.direction_to(tip),0.32,float(cfg.sheet_m))


func work(dt: float) -> void:
	var prior := _beam_serial
	var fired := held >= 0.0 and age >= _pulse
	super(dt)
	blocks = blocks.filter(func(b): return age < float(b.end))
	scores = scores.filter(func(s): return is_instance_valid(s.item) and age < float(s.born)+float(cfg.seam_s))
	if spec.form == "beam" and (held < 0.0 or (fired and prior == _beam_serial)):
		_break_contact()


func paint(out: Array) -> void:
	paint_light(out,Art.PINK)
	Art.paint(self,out)


func glows() -> Array:
	if not tracked.is_empty():
		return [{"at":tracked.at,"c":Art.PINK if _strong else Art.AMBER,"e":0.48,"r":0.84}]
	if lamp.is_finite():
		return [{"at":lamp,"c":Art.WHITE,"e":0.61,"r":1.18}]
	return []
