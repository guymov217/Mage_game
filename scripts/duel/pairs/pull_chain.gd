extends "res://scripts/duel/pairs/plate_arc.gd"
## The first flash does not choose a second target. Conductivity, range,
## cover and allegiance are read afresh at the end of the inward motion.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const INK := Color("311b53")
var wells := []
var claimed := {}
var started := 0
var rubbed := {}
var next_scan := 0.0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	super()


func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func fork(hit: Dictionary,_skip := Vector3.INF) -> void:
	if hit.is_empty() or started>=(3 if spec.form in ["burst","wall"] else 1):
		return
	var centre: Vector3 = hit.at
	if spec.form=="nova":
		centre = feet_point()+UP*0.82
	for old: Dictionary in wells:
		if centre.distance_to(old.mid)<0.69:
			return
	started += 1
	var pivot := ground(centre)
	if not pivot.is_finite():
		pivot = centre-UP*0.89
	var span := Tuning.f("combo.lt_gravity.gather_s")
	wells.append({"born":age,"end":age+span,"mid":centre,"foot":pivot,"root":hit.duplicate(),"pulls":{},"lifted":false})
	note("gather",centre)
	cue("charge_hum_rise",centre)


func _movable(f: Fighter) -> bool:
	if not eligible(f) or f.torso.freeze or f.holding!=null or f.has_meta(&"floor_door_cast") or RuneTrap.has_status(f,"rooted"):
		return false
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return false
	if f is Creature:
		return not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0
	return not f.in_air()


func _catch(q: Dictionary) -> void:
	if Tuning.i("combo.zone_control_hits")<1:
		return
	for f: Fighter in others():
		if not _movable(f) or claimed.has(f.get_instance_id()):
			continue
		if spec.form=="imbue" and q.root.f!=f:
			continue
		var mid := f.torso.global_position
		if mid.distance_to(q.mid)>float(cfg.radius_m) or not sees(q.mid,mid):
			continue
		var id := f.get_instance_id()
		claimed[id] = true
		var span := (float(q.end)-age)*clampf(float(home.room.dazes(f)),0.0,1.0)
		if span>=0.052 and RuneTrap.claim_control(f,span):
			q.pulls[id] = {"f":f,"end":age+span}
			note("caught",id)


func _draw_in(q: Dictionary,dt: float) -> void:
	for id: int in q.pulls.keys():
		var tug: Dictionary = q.pulls[id]
		var f: Fighter = tug.f
		if age>=float(tug.end) or not is_instance_valid(f) or not _movable(f):
			q.pulls.erase(id)
			continue
		var from := f.torso.global_position
		var gap: Vector3 = q.mid-from
		if gap.length()>float(cfg.radius_m) or not sees(q.mid,from):
			q.pulls.erase(id)
			continue
		# Give the wall's first arc time to kick before the pull reverses it.
		if spec.form=="wall" and q.root.f==f and age-float(q.born)<0.06:
			continue
		gap = gap.slide(UP)
		if gap.length()<0.075:
			continue
		var scalar := Tuning.f("combo.payload_share")*clampf(sqrt(spec.power),0.54,1.1)
		if not is_instance_valid(plate(f)):
			scalar *= 0.64
		if Pivot.low(f):
			scalar *= 0.47
		var d := gap.normalized()
		var v := f.torso.linear_velocity.slide(UP)
		var target := minf(gap.length()*3.06,float(cfg.speed_mps))*scalar
		if v.dot(d)<target and carry(f,v.slide(d)+d*target,float(cfg.accel)*scalar,dt):
			note("tug",id)


func _debris(q: Dictionary,dt: float) -> void:
	for p: SolidPieces.Piece in court.solid.pieces:
		if rubbed.size()>=int(cfg.rubble_n):
			break
		if p.ward_hit or p.has_meta(&"catcher_hold") or float(p.get_meta(&"catcher_return",-1.0))>RuneTrap.clock() or p.fade_s>0.0:
			continue
		if p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or p.hits<1 or p.energy or p.mass_kg>8.0 or rubbed.has(p.id):
			continue
		var gap: Vector3 = q.mid-p.pos
		if gap.length()>float(cfg.radius_m) or gap.length()<0.11 or not sees(p.pos,q.mid):
			continue
		rubbed[p.id] = true
		p.vel = p.vel.move_toward(gap.normalized()*3.52,dt*17.2)
		p.state = SolidPieces.LOOSE
		note("debris",p.id)
	for rock: Variant in Breakable.pieces:
		if rubbed.size()>=int(cfg.rubble_n):
			break
		if not is_instance_valid(rock) or not rock is Breakable.Piece or rock.freeze or rock.is_queued_for_deletion():
			continue
		if rock.get_parent()!=court or rock.collision_layer==0 or rubbed.has(rock.get_instance_id()):
			continue
		if preload("res://scripts/duel/pairs/prop_stock.gd")._busy_piece(rock) or rock.has_meta(&"ord_tk_held") or rock.has_meta(&"ord_fuse") or rock.has_meta(&"raised_by"):
			continue
		var offset: Vector3 = q.mid-rock.global_position
		if offset.length()>float(cfg.radius_m) or offset.length()<0.22:
			continue
		var ray := PhysicsRayQueryParameters3D.create(rock.global_position,q.mid,MASK,[rock.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			rubbed[rock.get_instance_id()] = true
			rock.apply_central_impulse(offset.normalized()*minf(rock.mass*16.5,44.0)*dt)
			note("rubble",rock.get_instance_id())


func _discharge(q: Dictionary) -> void:
	var root: Dictionary = q.root
	# A fixed well does not follow its first victim, and cannot retain a
	# deleted RID or skip a body that has moved back across the line.
	root.at = q.mid
	if not is_instance_valid(root.f) or not eligible(root.f) or root.f.torso.global_position.distance_to(q.mid)>0.96:
		root.f = null
	if not is_instance_valid(root.prop) or root.prop.broken:
		root.prop = null
		root.collider = null
	note("discharge",age)
	cue("fuse_spit",q.mid)
	splash(q.mid,UP,14,2.57,0.065,[GOLD,WHITE,VIOLET],0.54)
	if spec.form!="imbue":
		super.fork(root)


func tick_images(dt: float) -> void:
	var scan := age>=next_scan
	if scan:
		next_scan = age+0.051
	rubbed.clear()
	for q: Dictionary in wells.duplicate():
		if age>=float(q.end):
			wells.erase(q)
			_discharge(q)
		elif not q.lifted:
			if scan:
				_catch(q)
			_draw_in(q,dt)
			_debris(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["earth","levitation"]:
		return
	for q: Dictionary in wells.duplicate():
		if near_line(q.foot,q.mid,at,r+0.38):
			if school=="earth":
				wells.erase(q)
				note("grounded",at)
			else:
				q.lifted = true
				q.pulls.clear()
				note("freed",at)


func lingering() -> bool:
	return not wells.is_empty()


func end_images() -> void:
	wells.clear()
	claimed.clear()
	rubbed.clear()


func paint(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("8766ef"),Color("fff9bc"),0)
	super(out)
	for q: Dictionary in wells:
		var u := clampf((age-float(q.born))/Tuning.f("combo.lt_gravity.gather_s"),0.0,1.0)
		var phase := 0.0 if quiet else 3.06*u
		var centre: Vector3 = q.mid
		for i in 4:
			var last: Vector3 = q.foot+UP*0.08
			for j in 14:
				var t := j/13.0
				var a := flat_aim().rotated(UP,i*PI*0.5+phase+2.73*t)
				var size := (1.94-0.65*u)*(1.0-t)+0.09
				var p: Vector3 = q.foot.lerp(centre,t*t)+a*size+UP*(0.044+0.13*t)
				if j>0:
					Ink.line(out,last,p,(1.0-t*0.55)*0.133,SKY if q.lifted else INK,0.22)
				if j%3==1:
					out.append(VoxelShape.cube(p+UP*0.076,0.066+j*0.004,GOLD if j%2 else VIOLET,1.01))
				last = p
			if not q.lifted:
				flash(out,last,centre+UP*0.42,GOLD,1.04,i)
