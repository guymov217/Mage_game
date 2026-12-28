extends "res://scripts/duel/pairs/clear_cast.gd"
## Shard first. No floor effect. A glass course retains its physics
## and lets sight through only the actual chipped shapes.
var used_props := {}
var _shards := 0


func _send(goal: Vector3, fraction: float) -> void:
	var d := ev.tip.direction_to(goal)
	if spec.form == "bolt":
		d = ev.aim_dir
	var p := throw_body("ice", budget * fraction, _arrive, Etch.ice_needle.bind(quiet), ev.tip, d, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.mass_kg = 0.4 * fraction
	p.kind = "stab"
	p.heat = -1.0
	p.g = 0.0
	p.g_after = 0.0
	p.can_sever = false
	p.set_meta(&"ord_clear_needle", true)
	if spec.form == "bolt" and ev.slot == 0:
		var lab: Node = home.lab()
		if is_instance_valid(lab):
			lab.last_body = p
	note("needle", p.id)


func imbue() -> void:
	super()
	var p := casting_arm()
	if is_instance_valid(p):
		_shell(source, p, {}, true)


func obstacle(b: Breakable, a: Vector3, n: Vector3, d: Vector3) -> void:
	if not is_instance_valid(b) or absf(n.y) > 0.61 or b.has_meta(Light.CLEAR) or used_props.has(b.get_instance_id()):
		return
	var strip := spec.form == "beam"
	var scale_ := 0.62 if spec.form == "burst" else 1.0
	var r := float(cfg.slit_m if strip else cfg.patch_m) * scale_ * Tuning.f("combo.payload_share") * clampf(sqrt(spec.power), 0.65, 1.0)
	var cells := Cut.take(self, Cut.cut(b, a, d, r, int(cfg.chip_n) - _shards, strip))
	if cells.is_empty():
		return
	for q: Dictionary in cells:
		q.shape.set_meta(Light.CLEAR, get_instance_id())
		q["opacity"] = 0.0
		if q.mesh is GeometryInstance3D:
			q.opacity = q.mesh.transparency
			q.mesh.transparency = 0.91
		elif is_instance_valid(q.mesh):
			q["was_visible"] = q.mesh.visible
			q.mesh.visible = false
	used_props[b.get_instance_id()] = true
	_shards += cells.size()
	var pane := {"b":b, "at":a, "d":d, "born":age, "side":d.cross(UP).normalized(), "cells":cells, "own":false, "range":r * (2.11 if strip else 1.34)}
	_watch(pane)


func present(q: Dictionary) -> void:
	super(q)
	if spec.form == "rune":
		glint(q.at + UP * 0.18, UP)
		finish(q)
	elif spec.form == "nova":
		var origin: Vector3 = q.at + UP * 0.78
		for i in 16:
			var dir := flat_aim().rotated(UP, TAU * i / 16.0)
			var h := SpellPhysics.beam_contact(origin, origin + dir * float(q.r), source)
			if not h.is_empty() and origin.distance_to(h.at) <= float(q.r) and not is_instance_valid(h.get("fighter")):
				obstacle(SolidPieces.breakable_of(h.get("collider")), h.at, h.get("n", -dir), dir)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("melted", p.id)
			splash(p.pos, UP, 9, 0.98, 0.057, Etch.ICE)
	_near_glass(at, r, false)


func details(out: Array) -> void:
	super(out)
	for q: Dictionary in fields:
		if spec.form == "nova":
			var t := 0.0 if quiet else clampf((age - float(q.t)) * 1.64, 0.0, 1.0)
			if age - float(q.t) < 0.61:
				for i in 13:
					var d := flat_aim().rotated(UP, TAU * i / 13.0)
					var a: Vector3 = q.at + UP * 0.66 + d * float(q.r) * (0.37 + t * 0.61)
					Etch.shard(out, a, d, UP, 0.381)
