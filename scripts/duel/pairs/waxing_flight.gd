extends "res://scripts/duel/pairs/pressure_gauge.gd"
## The carrier, contact and damage read the same distance. A reverse
## Size touch contracts the live shot, not another cast by this player.
const Gauge := preload("res://scripts/duel/pairs/waxing_marks.gd")
var reached_m := 0.0
var live_edge := false
var arcs := []
var beam_due := 0.0


func release_look() -> Dictionary:
	return Gauge.release(spec.subject, spec.payload)


func _send(dir: Vector3, part: float) -> void:
	var lens := {"k":at_range(0.0)}
	var p := throw_body("size", budget * part, _arrive, _picture.bind(lens), ev.tip, dir, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.kind = "blunt"
	p.g = 0.0
	p.g_after = 0.0
	p.set_meta(&"waxing_share", part)
	p.set_meta(&"waxing_lens", lens)
	_size(p)
	note("launched", p.id)


func _size(p: SolidPieces.Piece) -> void:
	var k := at_range(ev.tip.distance_to(p.pos))
	p.set_meta(&"lens_native", k)
	if p.has_meta(&"lens_factor"):
		k = clampf(k * float(p.get_meta(&"lens_factor")), Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	if p.has_meta(&"ord_pinched"):
		k = Tuning.f("size.min_scale")
	var lens: Dictionary = p.get_meta(&"waxing_lens")
	lens.k = k
	var amount := budget * float(p.get_meta(&"waxing_share"))
	p.mass_kg = amount * load_k(k) / float(cfg.speed_mps)
	p.radius = float(cfg.radius_m) * k
	p.clash_r = p.radius + 0.018
	p.size_m = p.radius * 2.0
	p.half = Vector3.ZERO


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return Gauge.flight(lens.k, 0.0 if quiet else t, spec.payload == "blades")


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not _original_body(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if p.caster != source or stopped_front(p,hit.at):
		return
	reached_m = ev.tip.distance_to(hit.at)
	level = Tuning.f("size.min_scale") if p.has_meta(&"ord_pinched") else at_range(reached_m)
	if p.has_meta(&"lens_factor") and not p.has_meta(&"ord_pinched"):
		level = clampf(level * float(p.get_meta(&"lens_factor")), Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	live_edge = true
	if is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter,hit.part,hit.at,hit.dir,0.57 if spec.form == "burst" else 1.0,false)
	else:
		on_surface(hit,level)
		flare(hit.at,level)
	live_edge = false


func stopped_front(_p: SolidPieces.Piece, _to: Vector3) -> bool: return false
func on_surface(_hit: Dictionary, _k: float) -> void: pass


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var from: Vector3 = jet.from
	var way: Vector3 = jet.dir
	var far: float = from.distance_to(jet.to)
	live_edge = true
	if is_instance_valid(jet.hit.get("fighter")):
		reached_m = far
		level = at_range(far)
		_impact(jet.hit.fighter,jet.hit.part,jet.to,way,0.86,false)
	if age >= beam_due:
		beam_due = age + float(cfg.read_s)
		for f: Fighter in others():
			if not eligible(f) or struck.has(f.get_instance_id()):
				continue
			for a: Vector3 in meets_at(f,from,way,far):
				var m := (a-from).dot(way)
				if m < 0.05 or m > far or not sees(from,a):
					continue
				var k := at_range(m)
				if a.distance_to(from+way*m) > float(cfg.beam_width)*k:
					continue
				var limb := brushes(f,a,0.57) if f is Creature else f.torso
				level = k
				reached_m = m
				_impact(f,limb,a,way,0.70,false)
				break
	live_edge = false


func imbue() -> void:
	set_coat(_shed)
	mantle_start = age
	mantle_k = ratio(0.0) if distance_body else 1.0
	cue("palm_runes_seal",ev.tip)


func reverse_at(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p) and at.distance_to(p.pos) <= r + p.radius:
			p.set_meta(&"ord_pinched",true)
			_size(p)
			note("contracted")


func felt(school: String, at: Vector3, r: float, energy: float, start_: Vector3) -> void:
	super(school,at,r,energy,start_)
	if school == "earth" and not retired:
		disperse(at,r)
		note("grounded",at)


func after(dt: float) -> void:
	super(dt)
	while not arcs.is_empty() and age - float(arcs[0].born) > 0.24:
		arcs.pop_front()


func busy() -> bool:
	return super() or not arcs.is_empty()


func paint(out: Array) -> void:
	Gauge.show(self,out)
	details(out)
