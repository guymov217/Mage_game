extends "res://scripts/duel/pairs/clutter_walker.gd"
## Sight, obstacle and charge checks all use the same physical stool.
## The last run locks once. A gaze can stop the creep but never steers a dash.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const PINK := Color("ff79cb")
const BRASS := Color("fff0a2")
var stalking := false
var frozen := false
var disenchanted := false
var sprint_end := INF
var next_scrape := 0.0
var stripe := 0.0


static func sees_item(c: Node,f: Fighter,at: Vector3,rid: RID) -> bool:
	var eye := Sight.point(f)
	if not eye.is_finite() or not at.is_finite():
		return false
	var look := Garden.direction(c,f)
	if look.dot(eye.direction_to(at))<cos(deg_to_rad(Tuning.f("psychic.sight_cone"))):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye,at,MASK,[rid])
	return c.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func free_piece(item: Dictionary) -> bool:
	var b: Node = item.get("body")
	if not is_instance_valid(b) or b.is_queued_for_deletion():
		return false
	for key: StringName in [&"ord_tk_held",&"ord_grabbed",&"raised_by",&"ord_living_pier",&"ord_wave_debris",&"transmute_locked"]:
		if b.has_meta(key):
			return false
	return true


func bind(c: Node3D,f: Fighter,quiet: bool) -> bool:
	if not Slot.enough(c):
		c.note("full")
		return false
	var test := func(q: Dictionary) -> bool: return free_piece(q) and (quiet or sees_item(c,f,q.at,q.body.get_rid()))
	var item := Stock.nearest(c.court,c.source.torso.global_position,false,false,0.0,test)
	if item.is_empty():
		return false
	var ignore: Array[RID] = [item.body.get_rid()]
	var spot := fit(c,item.at,ignore)
	if not spot.is_finite() or not free_piece(item) or not Stock.take(item):
		return false
	foe = f
	stalking = quiet
	var face := (f.torso.global_position-spot).slide(UP).normalized()
	assemble(c,item,spot,c.flat_aim() if face.is_zero_approx() else face,f.get_instance_id())
	if not stalking:
		hp *= Tuning.f("combo.payload_share")
		_commit()
	return true


func _enemy(f: Fighter) -> bool:
	return super(f) and Garden.still_opposed(pilot,f)


func _commit() -> void:
	launched = true
	frozen = false
	stripe = pair.age
	sprint_end = maxf(ready_at,pair.age)+float(pair.cfg.run_s)
	pair.note("rush",axis)
	pair.cue("hand_close",global_position)


func unmask() -> void:
	if not dead and stalking and not disenchanted:
		disenchanted = true
		frozen = false
		pair.note("unmasked",origin_id)
		pair.splash(global_position,UP,7,1.07,0.048,[PINK,BRASS],0.64)


func seize(who: Fighter) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or not is_instance_valid(who) or not pair.court.is_ancestor_of(who) or not Garden.still_opposed(pilot,who):
		return
	if not stalking:
		pair.note("stilled",origin_id)
		retire()
		return
	var old := pilot
	super(who)
	if dead or old==pilot or not is_instance_valid(old):
		return
	restrict_id = old.get_instance_id()
	launched = false
	frozen = false
	ready_at = pair.age+float(pair.cfg.launch_s)


# Only the first obstacle in the stool's actual motion can be struck.
# A sleeve near the hull or an opponent behind a different body is safe.
func _caught(collision: KinematicCollision3D) -> bool:
	if not _enemy(foe) or collision.get_collision_count()==0:
		return false
	var p := SolidPieces.contact_host(collision.get_collider(),collision.get_collider_shape_index()) as VoxelPart
	var at := collision.get_position()
	if not is_instance_valid(p) or p.fighter!=foe or p.severed or p.missing or not at.is_finite() or not _clear(at):
		return false
	if pair.warded(foe,axis,at,"animation"):
		retire()
		return true
	if not pair.smash(self,foe,p,at):
		return false
	pulses += 1
	if not stalking or pair.spec.form!="raise" or pair.left_for(foe)<=0.09:
		retire()
	else:
		launched = false
		next_at = pair.age+float(Tuning.value("combo.animation").charge_interval)
	return true


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at or not is_instance_valid(foe) or not Garden.still_opposed(pilot,foe) or not is_instance_valid(foe.torso) or get_meta(&"raised_by",-1)!=pilot.get_instance_id():
		retire()
		return
	if pair.age<ready_at or pair.age<next_at:
		return
	var gap := (foe.torso.global_position-global_position).slide(UP)
	if not launched:
		if foe.has_meta(&"ord_clear_mind"):
			unmask()
		if not disenchanted and sees_item(pair,foe,global_position,get_rid()):
			if not frozen:
				pair.note("caught",origin_id)
				pair.splash(global_position,UP,5,0.88,0.041,[PINK],0.72)
			frozen = true
			return
		frozen = false
		if not gap.is_zero_approx():
			axis = gap.normalized()
			side = axis.cross(UP)
		if disenchanted or gap.length()<=Tuning.f("combo.unwatched.lunge_m"):
			_commit()
		elif pair.age>=next_scrape:
			next_scrape = pair.age+float(pair.cfg.scrape_s)
			pair.note("crept",origin_id)
			pair.cue("rock_knock",global_position)
	if launched and pair.age>=sprint_end:
		retire()
		return
	var pace := float(pair.cfg.run_mps) if launched else Tuning.f("combo.unwatched.speed")
	var next := global_position+axis*dt*pace
	var floor_ray := PhysicsRayQueryParameters3D.create(next+UP*0.32,next-UP*1.43,MASK,[get_rid()])
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(floor_ray)
	if floor_hit.is_empty() or floor_hit.normal.y<0.61:
		retire()
		return
	next.y = move_toward(global_position.y,float(floor_hit.position.y)+0.42+0.036*absf(sin(stride)),dt*4.0)
	var before := global_position
	var collision := move_and_collide(next-before)
	var dist := before.distance_to(global_position)
	stride += dist*6.36
	if launched and collision!=null and _caught(collision):
		return
	jammed = jammed+dt if dist<0.005 else 0.0
	if (launched and collision!=null) or jammed>0.52:
		pair.note("blocked_path",origin_id)
		retire()


func paint(out: Array,t: float) -> void:
	super(out,0.0 if frozen or (is_instance_valid(pair.court.hud) and pair.court.hud.reduce_motion) else t)
	if dead:
		return
	var quiet: bool = is_instance_valid(pair.court.hud) and pair.court.hud.reduce_motion
	# The feet point where the stool has committed. Staring catches it
	# with one slipper in the air. Only the final charge has brass rails.
	for sign_: float in [-1.0,1.0]:
		var lift := 0.0 if quiet else (0.17 if frozen and sign_>0.0 else 0.072*maxf(0.0,sin(stride)*sign_))
		var heel := global_position+side*sign_*0.19-UP*(0.28-lift)
		var toe := heel+axis*(0.17 if frozen else 0.26)
		Ink.line(out,heel,toe,0.113,COPPER if stalking else OAK,0.38)
		out.append(VoxelShape.cube(toe,0.133,BRASS,0.76))
		if launched:
			Ink.line(out,heel,heel-axis*(0.34 if quiet else 0.71),0.049,BRASS,0.71)
		elif frozen:
			Ink.line(out,heel,heel+UP*0.18,0.085,PINK,0.55)
	var at := global_position+UP*0.34
	for s: float in [1.0,-1.0]:
		var brow := at+side*s*0.19
		var elbow := brow-side*s*0.17+axis*0.09
		if frozen:
			elbow -= UP*0.053
			Ink.line(out,brow,brow+UP*0.15+side*s*0.063,0.079,PINK,0.78)
		else:
			elbow += UP*0.088
		Ink.line(out,brow,elbow,0.063,BRASS if disenchanted else PINK,0.73)
		if launched:
			var tail := at-axis*(0.23+0.52*smoothstep(0.0,0.16,pair.age-stripe))
			Ink.line(out,brow,tail+side*s*0.17,0.073,COPPER,0.67)
	if frozen:
		out.append(VoxelShape.cube(at+axis*0.19,0.098,PINK,0.74))
