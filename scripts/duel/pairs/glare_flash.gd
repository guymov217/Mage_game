extends RefCounted
## Facing is sampled on contact. One exposure per body in a drawing,
## even where several lit volumes overlap. No camera or input changes.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const UP := Vector3.UP
const KEY := &"glare_once"


static func looking(c: Node, f: Fighter, at: Vector3, arc_mult := 1.0) -> bool:
	var eye := Sight.point(f)
	if not eye.is_finite() or not c.sees(eye, at) or DuelDodge.passing(f):
		return false
	var toward := (at - eye).slide(UP)
	if toward.length_squared() < 0.118 or toward.length() < f.torso.half_ext.x * 1.31:
		# Contact on your own robe is seen from the incoming direction.
		toward = (c.ev.tip - eye).slide(UP)
	var front := Vector3.ZERO
	if f is Creature and f.brain != null:
		front = f.brain.gaze_axis().slide(UP).normalized()
	else:
		var yaw := f.torso.global_rotation.y
		for w: Wizard in c.court.wizards:
			if is_instance_valid(w) and w.f == f:
				yaw = w.face_yaw
				break
		front = Vector3(sin(yaw), 0.0, cos(yaw))
	var arc := minf(86.0, float(Tuning.value("light.glare").half_deg) * arc_mult)
	return front.dot(toward.normalized()) >= cos(deg_to_rad(arc))


static func flash(c: Node, at: Vector3, radius: float, seconds: float, arc_mult := 1.0, allow_owner := false, single: Fighter = null) -> int:
	if seconds <= 0.0 or not at.is_finite():
		return 0
	if not c.has_meta(KEY):
		c.set_meta(KEY, {})
	var touched: Dictionary = c.get_meta(KEY)
	var cfg: Dictionary = Tuning.value("light.glare")
	var n := 0
	for f: Fighter in c.others() + ([c.source] if allow_owner else []):
		if single != null and f != single:
			continue
		if not is_instance_valid(f) or not c.home.can_hit(f) or (f != c.source and not f is Creature and c.friend(f)):
			continue
		var id := f.get_instance_id()
		if touched.has(id) or c.blocked.has(id) or Sight.point(f).distance_to(at) > radius or not looking(c, f, at, arc_mult):
			continue
		touched[id] = true
		var lens := preload("res://scripts/duel/pairs/lens_sink.gd").nearest(c,at,Sight.point(f),true)
		if not lens.is_empty():
			lens.cast.consume_path(c,lens)
			continue
		var span := minf(seconds, float(cfg.limit_s)) * float(c.home.room.dazes(f))
		if span <= 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
			continue
		c.home.blind(f, span)
		if f is Creature:
			f.stagger = maxf(f.stagger, minf(span, 0.16))
		elif c.home.room.mine(f) and DisplayServer.get_name() != "headless":
			var mask := Veil.over(c.home, c.home.room, f, cfg, span, is_instance_valid(c.court.hud) and c.court.hud.reduce_motion)
			mask.layers = MagisterCam.caster_layer(f.slot)
			(mask.material_override as ShaderMaterial).set_shader_parameter("rime", Color("fff2cf"))
		c.note("flash", f)
		n += 1
	return n
