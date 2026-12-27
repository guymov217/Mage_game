extends "res://scripts/duel/pairs/optical_field.gd"
## A live flame, not a timed outline. A robe can keep shining when the
## original contact was on skin and vice versa. Water clears both.
const Fringe := preload("res://scripts/duel/pairs/flare_fringe.gd")
var burners := {}


func _burns(f: Fighter) -> bool:
	return Fire.is_burning(f) or (not f is Creature and ClothLayer.on() and ClothLayer.burning(f))


func _kindle(f: Fighter) -> void:
	burners[f.get_instance_id()] = {"f":f}
	_white(f)


func _white(f: Fighter) -> void:
	keep(f, float(cfg.scan_s) * 2.3)
	var e: Dictionary = lit[f.get_instance_id()]
	if home.room.mine(f) and not f is Creature and DisplayServer.get_name() != "headless" and not is_instance_valid(e.view):
		var view := Fringe.new()
		view.setup(f.slot, is_instance_valid(court.hud) and court.hud.reduce_motion)
		add_child(view)
		e.view = view
	if is_instance_valid(e.view):
		e.view.level((0.21 if in_shade(f.torso.global_position) else 1.0) * smoothstep(0.0, 0.21, age - float(e.born)))


func on_body(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		cue("steam_hiss", at)
		return
	var heat := float(cfg.cloth_heat) * clampf(spec.power, 0.62, 1.25)
	var cloth := not f is Creature and ClothLayer.ignite(f, p, at, heat)
	if not cloth:
		Fire.add_spot(p, "fire", float(cfg.skin_s) * minf(1.0, heat * 1.74), at)
	if _burns(f):
		_kindle(f)
		note("white", f)
		cue("wildfire_catch", at)


func burst() -> void:
	super()
	for f: Fighter in others():
		var d := f.torso.global_position - ev.tip
		if d.length() < float(cfg.burst_m) + 0.43 and d.normalized().dot(ev.aim_dir) > cos(deg_to_rad(float(cfg.burst_deg))) \
				and eligible(f) and _burns(f) and sees(ev.tip, f.torso.global_position):
			_kindle(f)


func imbue() -> void:
	super()
	# The coat burns above its owner, consuming the imbue rather than
	# their skin. The cost is being visible for as long as it shines.
	_white(source)


func _screen_light() -> void:
	for e: Dictionary in screens:
		if not e.fired:
			continue
		for f: Fighter in others():
			if not eligible(f):
				continue
			var p := f.torso.global_position
			var a: Vector3 = e.a if e.a == e.b else Geometry3D.get_closest_point_to_segment(p, e.a, e.b)
			var reach := 3.48 if e.kind == "wall" else 4.7
			if a.distance_to(p) <= reach and sees(a, p) and not in_shade(a):
				keep(f, float(cfg.scan_s) * 1.9)


func scan() -> void:
	if coat > 0.0:
		_white(source)
	for id: int in burners.keys():
		var b: Dictionary = burners[id]
		if not is_instance_valid(b.f) or not home.can_hit(b.f) or not _burns(b.f):
			burners.erase(id)
			hide_mark(id)
		else:
			_white(b.f)
	_screen_light()


func water(at: Vector3, r: float) -> void:
	deflect(at, r)
	for id: int in lit.keys():
		var f: Fighter = lit[id].f
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		if brushes(f, at, r + 0.28) == null:
			continue
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and p.global_position.distance_to(at) <= r + p.half_ext.length():
				if is_instance_valid(Matter.current):
					Matter.current.wet_part(p, Tuning.f("matter.douse_wet"))
				if not f is Creature:
					ClothLayer.douse(p)
		if f == source:
			coat = 0.0
		if not _burns(f) or f == source:
			burners.erase(id)
			hide_mark(id)
			note("quenched")
	screens = screens.filter(func(s): return not near_flat((s.a + s.b) * 0.5, at, r))


func glows() -> Array:
	var list := []
	for e: Dictionary in lit.values():
		if not is_instance_valid(e.f) or not is_instance_valid(e.f.torso):
			continue
		var at: Vector3 = e.f.torso.global_position + UP * 0.32
		list.append({"at":at, "r":4.23, "e":0.38 if in_shade(at) else 2.34, "c":Art.WHITE})
	for q: Dictionary in screens:
		var p: Vector3 = (q.a + q.b) * 0.5
		list.append({"at":p + UP * 0.74, "r":5.1, "e":0.43 if in_shade(p) else 2.18, "c":Art.SUN})
	return list


func paint(out: Array) -> void:
	super(out)
	for e: Dictionary in lit.values():
		if is_instance_valid(e.f) and is_instance_valid(e.f.torso):
			var at: Vector3 = e.f.torso.global_position
			Art.crown(out, at, age, 0.39 if in_shade(at) else 1.0, burners.has(e.f.get_instance_id()) or e.f == source)
