extends "res://scripts/duel/pairs/bone_crawler.gd"
## This severed part can hunt only its original owner. A nearer rival
## cannot spend the one ankle bite or redirect it into a teammate.
var victim: Fighter


func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age>float(cfg.life_s):
		retire()
		return
	if not is_instance_valid(victim) or not victim.alive or not part.severed or part.fighter!=victim or Hands.buried(c,part.global_position):
		retire()
		return
	if not c._light_target(victim):
		return
	var toe: VoxelPart = c.leg(victim)
	if not is_instance_valid(toe) or toe.severed or toe.missing or not c.sees(part.global_position,toe.global_position):
		return
	var delta := toe.global_position-part.global_position
	var normal := delta.slide(UP).normalized()
	if not normal.is_zero_approx():
		dir = normal
	if delta.length()<=float(cfg.reach_m):
		if not c.warded(victim,dir,toe.global_position,"necromancy"):
			var h: HitEvent = c.blow(victim,toe,toe.global_position,dir,float(c.budget)*float(cfg.bite_k)*Tuning.f("combo.payload_share"),"necromancy")
			if h!=null:
				h.set_meta(&"bone_safe",true)
				h.set_meta(&"school_trial",true)
				h.set_meta(&"crush",float(cfg.pit_m))
				c.pay_off(victim,dir,float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),{"kind":"plaster","colors":[Hands.BONE,Hands.IVORY],"fill":0.08,"climb_s":0.16,"burn_s":0.22,"linger_s":0.42},"necromancy")
				c.note("ankle",toe)
		retire()
		return
	var pace := float(cfg.step_mps)*(0.77+sin(age*13.1)*0.23)
	var change := (dir*pace-part.linear_velocity.slide(UP)).limit_length(float(cfg.step_mps2)*dt)
	part.apply_central_impulse(change*part.mass)
