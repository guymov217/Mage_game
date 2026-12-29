extends "res://scripts/duel/pairs/red_shutter.gd"
## The needle leaves a stationary witness to a real wound. The witness
## has no body or movement collision. Sweep tests use its frozen pose.
const Twin := preload("res://scripts/duel/pairs/cast_echo.gd")
var echoes := {}
var screen: SolidPieces
var spent_shots := {}


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	# The first blood jet contact buys the picture. Reserve the balance
	# for a follow-up shot, never for a standing tick under the beam.
	if is_instance_valid(f) and not struck.has(f.get_instance_id()):
		super(f,p,at,dir)


func _shut(f: Fighter,_part: VoxelPart,_at: Vector3) -> void:
	# Called only by the blood path's tissue confirmation, including
	# the separate cell-count witness for creatures.
	if retired or not is_instance_valid(f) or not is_instance_valid(f.torso) or not eligible(f):
		return
	var id := f.get_instance_id()
	if checked.has(id):
		return
	checked[id] = true
	var image := Twin.new()
	var span := Tuning.f("combo.poppet.s")*Tuning.f("combo.payload_share")
	if not Twin.offer(self,f,f.torso.global_position,span,image,true):
		image.free()
		return
	var pieces := []
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed:
			pieces.append({"p":p,"pose":p.global_transform,"half":p.half_ext})
	echoes[id].pieces = pieces
	if not is_instance_valid(screen):
		screen = court.solid
		screen.blade_walls.append(self)
	cue("prism_split",f.torso.global_position)


func reflection(_f: Fighter,_origin: Vector3) -> Vector3:
	# An aim assist never volunteers the other player's easier target.
	return Vector3.INF


func _available(q: Dictionary) -> bool:
	return Twin.live(self,q) and eligible(q.f) and left_for(q.f)>0.05 and not Suture.friendly(self,q.f)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or not home.live() or not is_instance_valid(source) or not source.alive or motion.is_zero_approx():
		return {}
	if p.state!=SolidPieces.FLY or p.ward_hit or p.contacts>0 or p.cast==0 or p.caster!=source or p.cast==cast_id or spent_shots.has(p.cast):
		return {}
	var best := {}
	for q: Dictionary in echoes.values():
		if not _available(q):
			continue
		var f: Fighter = q.f
		# The real fighter gets first refusal if still in the pose.
		if f.torso.global_position.distance_to(q.at)<0.43:
			continue
		for piece: Dictionary in q.pieces:
			var part: VoxelPart = piece.p
			if not is_instance_valid(part) or part.missing or part.severed or part.fighter!=f:
				continue
			var pose: Transform3D = piece.pose
			var inv := pose.affine_inverse()
			var ext: Vector3 = piece.half+Vector3.ONE*minf(p.radius,0.11)
			var box := AABB(-ext,ext*2.0)
			var hit: Variant = box.intersects_segment(inv*p.pos,inv*(p.pos+motion))
			if hit==null:
				continue
			var a: Vector3 = pose*hit
			var fraction := p.pos.distance_to(a)/motion.length()
			if fraction<float(best.get("fraction",INF)) and sees(p.pos,a):
				best = {"curtain":self,"fraction":fraction,"at":a,"id":q.id,"part":part,
					"local":(hit as Vector3).clamp(-part.half_ext,part.half_ext),"way":pose.basis.inverse()*motion.normalized()}
	return best


func _allow(f: Fighter,p: VoxelPart) -> int:
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca")!=null else 1
	var threshold := float(f.sever_rules.get("stage_lost_share",0.0))
	return maxi(0,ceili(threshold*p.fx.size()/maxi(1,p.grid[axis]))-1)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	var q: Dictionary = echoes.get(cut.id,{})
	if retired or q.is_empty() or not _available(q) or p.state!=SolidPieces.FLY or spent_shots.has(p.cast):
		return false
	var f: Fighter = q.f
	var part: VoxelPart = cut.part
	if not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed:
		return false
	var share := Tuning.f("combo.poppet.share")*Tuning.f("combo.payload_share")
	var amount := minf(left_for(f),minf(budget,p.mass_kg*p.vel.length())*share)
	if amount<=0.05 and p.energy:
		amount = minf(left_for(f),Tuning.f("combo.min_body_impact")*share)
	if amount<=0.05:
		return false
	var dir := (part.global_basis*(cut.way as Vector3)).normalized()
	# An ordinary solid contact in front of the puppet wins before this
	# segment. A raised Ward also covers the remote end of the thread.
	if not warded(f,p.vel.normalized(),cut.at,"blood"):
		var h := blow(f,part,part.to_global(cut.local),dir,amount,"blood","cut")
		if h==null:
			return false
		# Use normal HitQueue knockback on the reduced impulse. No
		# secondary movement, control, wet payload or copied sever.
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"poppet_relay",p.cast)
		h.set_meta(&"drop_limit",_allow(f,part))
		h.set_meta(&"depth_k",minf(0.17,by_size("depth")*share))
		note("thread",part.part_name)
		note("echo_j",amount)
	spent_shots[p.cast] = true
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	splash(cut.at,-dir,13,2.5,0.052,[INK[0],INK[2],Color("fbe1d0")],0.48)
	cue("prism_ray",cut.at)
	return true


func _release_screen() -> void:
	if not echoes.is_empty():
		return
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
	screen = null


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	Twin.shine(self,a,b,width,skin)
	_release_screen()


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in echoes.values():
		if not Twin.live(self,q) or left_for(q.f)<=0.05:
			Twin.strip(self,q)
	_release_screen()


func busy() -> bool:
	return super() or not echoes.is_empty()


func retire() -> void:
	for q: Dictionary in echoes.values():
		Twin.strip(self,q)
	_release_screen()
	super()


func paint(out: Array) -> void:
	const Filament := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var tip_: Vector3 = jet.from+UP*0.093
		var end_: Vector3 = jet.to+UP*0.093
		for link: int in 9:
			Filament.line(out,tip_.lerp(end_,link/9.0),tip_.lerp(end_,(link+1)/9.0),0.061,Color("ff9eab"),1.18)
	super(out)
	var t := 0.0 if calm else age
	for q: Dictionary in echoes.values():
		if not Twin.live(self,q):
			continue
		# Two marionette strings knot above the captured shoulders.
		var crown: Vector3 = q.at+UP*1.04
		for i: int in [-1,1]:
			for n in 13:
				var u := n/12.0
				var pt := crown+Vector3(i*(u*0.34+0.045*sin(PI*u)),u*-0.97,0.0)
				out.append(VoxelShape.cube(pt,0.038,INK[3 if posmod(n-int(t*11.0),13)==0 else 1],0.0))
		for n in range(-4,5):
			out.append(VoxelShape.cube(crown+Vector3.RIGHT*0.054*n,0.072,INK[2] if n else Color("fbe1d0"),0.0))
