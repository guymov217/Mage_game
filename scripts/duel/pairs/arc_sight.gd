extends RefCounted
## A flash samples sight once. Recovery and control immunity must
## still be checked when a delayed image finally closes the eye.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")


static func can_close(c: Node,f: Fighter,own_flash := false) -> bool:
	if not is_instance_valid(f):
		return false
	if own_flash:
		if c.retired or f!=c.source or not f.alive or not c.home.can_hit(f) or DuelDodge.passing(f):
			return false
	elif not c.eligible(f):
		return false
	if not Sight.point(f).is_finite() or Knockback.guarded(f) or c.home.blinded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and c.home.room.yields(f)>0.0)


static func close(c: Node,f: Fighter,duration: float,own_flash := false) -> bool:
	if Tuning.i("combo.zone_control_hits")<=0 or not can_close(c,f,own_flash):
		return false
	var cfg: Dictionary = Tuning.value("light.glare")
	var span := minf(float(cfg.limit_s),duration)*clampf(float(c.home.room.dazes(f)),0.0,1.0)
	if span<=0.0 or not RuneTrap.claim_control(f,span):
		return false
	c.home.blind(f,span)
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(span,0.16))
	elif c.home.room.mine(f) and DisplayServer.get_name()!="headless":
		var mask := Veil.over(c.home,c.home.room,f,cfg,span,is_instance_valid(c.court.hud) and c.court.hud.reduce_motion)
		mask.layers = MagisterCam.caster_layer(f.slot)
		(mask.material_override as ShaderMaterial).set_shader_parameter("rime",Color("e0f6ff"))
	c.note("flash",f)
	return true
