extends "res://scripts/duel/pairs/rib_weight.gd"
## Fixed gravity warning. The first thin drop carries a casting bone.
## Further knocks need cold chips gathered from the real floor.
var hits_by_body := {}
var spent_air := 0


func warning(q: Dictionary) -> void:
	q["air"] = []
	q["beats"] = 0
	q["fused"] = false
	# Reserve only unclaimed, visible, cold debris. Lodged and still
	# armed bones stay with their owners. Splinters keep their own mass.
	if _denied(q.at):
		return
	for piece: SolidPieces.Piece in court.solid.pieces:
		if q.air.size()+1>=Tuning.i("combo.bone_hail.count") or spent_air>=Tuning.i("combo.bone_hail.count")-1:
			break
		if piece.cls!="bone" or piece.state not in [SolidPieces.REST,SolidPieces.LOOSE] or piece.fade_s>0.0 or piece.heat>0.0 or piece.has_meta(&"catcher_hold"):
			continue
		if piece.pos.distance_to(q.at)>float(cfg.chip_m) or _denied(piece.pos):
			continue
		var apex: Vector3 = q.at+UP*float(cfg.drop_m)
		if not sees(piece.pos+UP*0.05,apex):
			continue
		if Rib.Hands.spend({"piece":piece,"part":null}):
			q.air.append({"from":piece.pos,"mass":piece.mass_kg,"id":piece.id})
			spent_air += 1
			note("lifted_bone",piece.id)


func _fall_chip(q: Dictionary,pos: Vector3,kg: float,n: int) -> void:
	if not is_instance_valid(court) or not is_instance_valid(court.solid):
		return
	var cubes := []
	Rib.bone(cubes,Vector3.LEFT*0.109,Vector3.RIGHT*0.109,0.082)
	var p := court.solid.spawn({"mat":"bone_chunk","cls":"bone","school":"necromancy","form":spec.form,
		"cast":cast_id,"pos":pos,"size_m":0.29,"mass_kg":kg,"vel":Vector3.DOWN*2.83,
		"basis":Basis(UP,n*1.18),"can_sever":false,"cubes":cubes,"kind":"blunt","heat":0.0})
	# The landing already drew from the blow budget. Even a bouncing
	# chip can only become material, never a second armed projectile.
	p.hits = 1
	p.state = SolidPieces.LOOSE
	p.set_meta(&"unique_pair",self)
	q.stock.append(p)


func _restore(q: Dictionary) -> void:
	for i: int in q.air.size():
		var chip: Dictionary = q.air[i]
		_fall_chip(q,chip.from,float(chip.mass),i)
	q.air.clear()


func _open(q: Dictionary) -> void:
	if q.lifted or _denied(q.at):
		_restore(q)
		return
	var floor_ := ground(q.at)
	if not floor_.is_finite() or absf(floor_.y-q.at.y)>0.16 or not sees(q.at+UP*0.08,q.at+UP*float(cfg.drop_m)):
		_restore(q)
		note("roof",q.at)
		return
	q.t = age
	q["snap"] = age+Tuning.f("combo.bone_hail.assemble_s")
	q["end"] = float(q.snap)+(float(cfg.fence_s) if spec.form=="wall" else 0.07)
	fields.append(q)
	_land_one(q)
	if not told.has("landed"):
		cue("impact_floor",q.at)
	note("landed",q.at)


func _landing(q: Dictionary,i: int) -> Vector3:
	var d := Vector3.RIGHT.rotated(UP,2.41*i+0.49)
	return q.at+d*float(cfg.scatter_m)+UP*0.28


func _land_one(q: Dictionary) -> void:
	var i := int(q.beats)
	q.beats += 1
	var kg := 0.37
	if i>0:
		var chip: Dictionary = q.air.pop_front()
		kg = float(chip.mass)
	var landing := _landing(q,i)
	if not _clear(q,landing):
		landing = q.at+UP*0.21
	if not _clear(q,landing):
		_fall_chip(q,landing,kg,i)
		note("roof",q.at)
		return
	for f: Fighter in others():
		if not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r):
			continue
		var id := f.get_instance_id()
		if int(hits_by_body.get(id,0))>=Tuning.i("combo.bone_hail.count"):
			continue
		if not q.seen.has(id) and hits_by_body.has(id):
			continue
		# A later falling chip checks the original footprint afresh.
		# No follow-up can track a player who stepped behind cover.
		var above := f.torso.global_position+UP*0.27+flat_aim().cross(UP)*(0.31 if i%2==0 else -0.31)
		var part := brushes(f,q.at+UP*2.11,float(q.r)+1.83) if f is Creature else brushes(f,above,0.47)
		if not f is Creature and (not is_instance_valid(part) or part==f.head):
			part = f.torso
		if not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed:
			continue
		var at := part.to_global(part.to_local(q.at+UP*2.12).clamp(-part.half_ext,part.half_ext))
		if not _clear(q,at):
			continue
		var share_k := float(cfg.hit_k)*(1.0 if i==0 else 0.117)
		var h := blow(f,part,at,Vector3.DOWN,budget*float(q.k)*share_k,"gravity")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*(1.0 if i==0 else 0.37))
		if not hits_by_body.has(id):
			var speed := float(cfg.push_mps)*clampf(sqrt(float(q.k)*spec.power),0.68,1.0)
			pay_off(f,flat_aim(),speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"gravity")
			note("pressure",id)
			if spec.form=="imbue":
				note("returned",id)
		hits_by_body[id] = int(hits_by_body.get(id,0))+1
		q.seen[id] = true
		note("knocks",hits_by_body[id])
		splash(at,UP,5,1.3,0.058,Rib.BONE)
	_fall_chip(q,landing,kg,i)
	cue("bone_click",landing)


func _material(q: Dictionary) -> Dictionary:
	for p: SolidPieces.Piece in q.stock:
		# An evicted piece may still be referenced by the pending mark.
		# Only a spent bone still in this yard can pay the assembly.
		if p not in court.solid.pieces:
			continue
		var stock := {"piece":p,"part":null}
		var here := Rib.Hands.position(stock)
		if not here.is_finite() or p.fade_s>0.0 or _denied(here) or here.distance_to(q.at)>float(q.r)+0.23:
			continue
		if absf(here.y-q.at.y)<0.51 and sees(q.at+UP*0.19,here+UP*0.04):
			return stock
	return {}


func _assemble(q: Dictionary) -> void:
	q.fused = true
	var stock := _material(q)
	if stock.is_empty() or _denied(q.at):
		note("empty",q.at)
		return
	if spec.form=="wall":
		_fence(q)
		if is_instance_valid(q.get("rail")):
			Rib.Hands.spend(stock)
			cue("bone_click",q.at)
		return
	if frame_used:
		return
	var f := _nearest_body(q.at,q.single,q.r)
	# On a ring, assemble at the occupied patch first. If every patch
	# is empty the first intact one supplies a sentry instead.
	if f==null:
		for sister: Dictionary in fields:
			if not sister.fused and float(sister.snap)<=age and not _material(sister).is_empty() and _nearest_body(sister.at,sister.single,sister.r)!=null:
				return
	if not _rise(q,stock):
		return
	if f==null or not mobile(f) or f.in_air() or used.has(f.get_instance_id()) or Tuning.i("combo.summon_control_hits")<=0:
		note("sentry",runner.get_instance_id())
		return
	var p := leg(f)
	if not is_instance_valid(p) or p.severed or p.missing or not runner.clear_to(p.global_position):
		return
	var foot := runner.floor_at(Vector3(p.global_position.x,q.at.y,p.global_position.z))
	if not foot.is_finite() or absf(foot.y-q.at.y)>0.24 or foot.distance_to(q.at)>float(q.r)+0.46:
		return
	var span := float(cfg.grip_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.06:
		return
	used[f.get_instance_id()] = true
	var grip := hold(f,foot,span,{"limbs":[p],"colors":[JADE,Rib.Hands.IVORY,INK],"turns":2.41,"width_m":0.064})
	if grip!=null:
		runner.chain = grip
		runner.grip_part = p
		runner.face = (p.global_position-runner.global_position).slide(UP).normalized()
		if runner.face.is_zero_approx():
			runner.face = flat_aim()
		runner.curl = 1.0
		note("gripped",p)
		cue("bone_click",foot)


func refresh(q: Dictionary,_dt: float,_read: bool) -> void:
	if q.fused:
		return
	if not q.air.is_empty() and age>=float(q.t)+float(cfg.beat_s)*int(q.beats):
		_land_one(q)
	if age>=float(q.snap) and q.air.is_empty():
		_assemble(q)


func after(dt: float) -> void:
	if is_instance_valid(runner) and runner.curl>0.0:
		if is_instance_valid(runner.chain) and not runner.chain.done:
			var p := runner.grip_part
			if not is_instance_valid(p) or p.missing or p.severed or not runner.clear_to(p.global_position):
				runner.chain.release("broken")
		else:
			runner.curl = 0.0
	super(dt)


func closed(q: Dictionary) -> void:
	if not q.air.is_empty() and is_inside_tree() and is_instance_valid(court) and court.is_inside_tree():
		_restore(q)
	super(q)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life":
		return
	for q: Dictionary in fields.duplicate():
		if q.fused:
			continue
		for p: SolidPieces.Piece in q.stock:
			if p.state in [SolidPieces.REST,SolidPieces.LOOSE] and p.pos.distance_to(at)<=r+p.radius:
				p.state = SolidPieces.GONE
				note("dust",p.id)
		if q.at.distance_to(at)<=r+0.29:
			q.air.clear()
			q.fused = true
			finish(q)
			note("cleansed",q.at)


func retire() -> void:
	if not retired and is_inside_tree() and is_instance_valid(court) and court.is_inside_tree():
		for q: Dictionary in marks:
			_restore(q)
	super()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in fields:
		if not q.fused and near_flat(q.at,at,q.r):
			return q.at
	return super(at)


func paint(out: Array) -> void:
	super(out)
	var clock := 0.0 if quiet else age
	for q: Dictionary in marks+fields:
		if q.fused:
			continue
		var mid: Vector3 = q.at+UP*0.056
		var warning_left := maxf(0.0,float(q.due)-age)
		var opening := clampf(1.0-warning_left/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
		var armed := q.has("snap")
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/12.0)
			var edge := mid+d*float(q.r)
			var end := mid+d*float(q.r)*(0.55+0.14*opening)
			Rib.bone(out,end,edge,0.077,INK if not armed else Rib.Hands.IVORY)
			out.append(VoxelShape.cube(edge,0.099,JADE,0.73))
			out.append(VoxelShape.cube(edge-d*0.22+d.cross(UP)*0.132,0.083,INK,0.04))
		if not armed:
			Rib.Skull.draw(out,mid+UP*0.17,q.axis,0.74,0.48,opening*0.8,JADE)
		var count := int(q.air.size())+(0 if armed else 1)
		for i: int in count:
			var index := int(q.beats)+i
			var time := float(q.due)+index*float(cfg.beat_s)-age
			var u := clampf(1.0-time/0.32,0.0,1.0)
			var pt := _landing(q,index)+UP*(float(cfg.drop_m)-0.28)*(1.0-u*u)
			if index>0 and time>0.32:
				var chip: Dictionary = q.air[i if armed else i-1]
				pt = chip.from.lerp(pt,clampf((age-float(q.born))/0.26,0.0,1.0))
			var spin := 0.3 if quiet else clock*8.71+index*1.73
			var d := UP.rotated(q.axis,spin)*0.237
			Rib.bone(out,pt-d,pt+d,0.091)
		if armed:
			var k := clampf(1.0-(float(q.snap)-age)/Tuning.f("combo.bone_hail.assemble_s"),0.0,1.0)
			for s: float in [-1.0,1.0]:
				var dir: Vector3 = q.axis.cross(UP)*s
				Rib.Hands.hand(out,mid+dir*0.46+UP*k*0.27,UP,-dir,0.71,1.0-k)
	if is_instance_valid(runner) and runner.curl>0.0 and is_instance_valid(runner.grip_part):
		var claw := runner.grip_part.global_position
		for s: float in [-1.0,1.0]:
			var side := runner.face.cross(UP)*s
			var wrist := claw+side*0.14
			var elbow := runner.global_position+side*0.32+UP*runner.growth*0.62
			Rib.bone(out,elbow,wrist,0.076)
			Rib.Hands.hand(out,wrist,UP,-side,0.45,0.79,s)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in marks+fields:
		lamps.append({"at":q.at+UP*0.59,"e":1.12,"r":1.79,"c":JADE})
		if lamps.size()>=2:
			break
	return lamps
