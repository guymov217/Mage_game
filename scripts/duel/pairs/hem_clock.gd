extends "res://scripts/duel/pairs/hour_field.gd"
## BodyStep owns the single control claim. Lease the local clock only
## while this cast's scaled feet or hands still meet its surface.
var rates := {}


func limb_speed(f: Fighter,a: Vector3) -> float:
	if not is_instance_valid(f) or not cast.changes.has(f.get_instance_id()):
		return 1.0
	for shin: VoxelPart in RuneTrap.shins_of(f):
		if not shin.missing and shin.global_position.is_equal_approx(a):
			return _limb_rate(f,a,true)
	return _limb_rate(f,a,false)


func _limb_rate(f: Fighter,a: Vector3,shin: bool) -> float:
	var q: Dictionary = cast.changes[f.get_instance_id()]
	var factor := float(q.k)
	var at := f.torso.global_position.lerp(a,factor)
	# Growing around the torso can push the shin sample through the
	# floor. Grow its height from the fighter's measured support instead.
	# Horizontal reach and the test against actual cover stay unchanged.
	if shin and factor>1.0 and not f is Creature and not f.in_air() and a.y>=f.ground_level:
		at.y = f.ground_level + (a.y-f.ground_level)*factor
	if not cast.sees(a,at):
		return 1.0
	return rate(at)


func step(dt: float) -> void:
	if zones.is_empty() and is_in_group(GROUP):
		remove_from_group(GROUP)
	var active := {}
	rates.clear()
	for id: int in cast.changes:
		var entry: Dictionary = cast.changes[id]
		if not is_instance_valid(entry.f) or not is_instance_valid(entry.f.torso) or not entry.f.alive or cast.retired:
			continue
		var f: Fighter = entry.f
		if (f.has_meta(GRIP) and f.get_meta(GRIP)!=self) or Knockback.guarded(f) or DuelDodge.passing(f):
			continue
		var legs := RuneTrap.shins_of(f)
		var speed_ := 1.0
		var affected := false
		var mid := f.torso.linear_velocity
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.severed or part.missing or part.freeze:
				continue
			var k := _limb_rate(f,part.global_position,part in legs)
			rates[part.get_instance_id()] = k
			if k>=1.0:
				continue
			affected = true
			if part in legs or (legs.is_empty() and part==f.torso):
				speed_ = minf(speed_,k)
			# Internal relative motion only. Preserve falling and external
			# impulses, and never set a body to frozen or globally slow time.
			var rel := (mid-part.linear_velocity).limit_length(2.4)
			part.apply_central_impulse(rel*(1.0-k)*minf(1.0,dt*11.4)*part.mass)
		if not affected:
			continue
		active[id] = true
		if not _inside.has(id):
			f.set_meta(GRIP,self)
			_inside[id] = {"f":f,"carry":Vector3.ZERO}
			cast.note("time_slow",f)
		var prior: Dictionary = _inside[id]
		var remaining: Vector3 = prior.carry
		if not remaining.is_zero_approx() and float(cast.age)-float(prior.get("start",0.0))>0.042:
			var along := maxf(0.0,f.torso.linear_velocity.dot(remaining.normalized()))
			prior.carry = remaining.limit_length(along*(1.0-speed_)/speed_)
		prior.k = speed_
		if speed_>=1.0:
			prior.carry = Vector3.ZERO
	for id: int in _inside.keys():
		if not active.has(id):
			_leave(id,not cast.retired)
