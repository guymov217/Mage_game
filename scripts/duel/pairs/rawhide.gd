extends "res://scripts/duel/pairs/transmute_cast.gd"
## A single shrinking band per victim. A real blade can free the
## wearer, and a wet or burning band cannot tighten. Friendly
## stitches never submit a wound, a knock or a control claim.
const Hide := preload("res://scripts/duel/pairs/hide_patch.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const JOINT := &"ord_rawhide_joint"
const FRESH := Color("7be195")
var bands := {}
var treated := {}
var receipts := {}
var cut_now := {}


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _damp(f: Fighter,p: VoxelPart) -> bool:
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return true
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet)>=Tuning.f("matter.douse_wet"):
		return true
	if p.spots.any(func(s):return s.t>0.0 and s.kind in ["fire","sealed_fire"]):
		return true
	return home.soaked(p.global_position) or home.soaked(_standing_at(f))


func _standing_at(f: Fighter) -> Vector3:
	return f.torso.global_position-UP*(0.88*f.S)


func _assist(f: Fighter,a: Vector3) -> void:
	if retired or not Stitch.friendly(self,f) or not home.can_hit(f) or treated.has(f.get_instance_id()) or DuelDodge.passing(f):
		return
	var cuts := Stitch.wounds(f) if spec.form in ["nova","raise"] else Stitch.wounds(f,a)
	for p: VoxelPart in cuts:
		if not Hide.clear(p) or p.fighter!=f or p.has_meta(&"cocoon_dry") or p.has_meta(&"rime_stump") or not sees(a,p.global_position) or _damp(f,p):
			continue
		var cell := Plate.pick(f,p,p.global_position,float(cfg.plate_m)*f.S,false)
		var q := Hide.tan(self,f,p,cell,true,true)
		if q.is_empty():
			continue
		if not Stitch.close(p):
			Hide.drop(self,q)
			return
		var id := f.get_instance_id()
		q.end = age+float(cfg.band_s)
		q["pieces"] = [q.duplicate()]
		q["until"] = age
		bands[id] = q
		treated[id] = true
		note("bound",p)
		cue("palm_runes_seal",p.global_position)
		return


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or not home.can_hit(f):
		return false
	if Stitch.friendly(self,f):
		_assist(f,at)
		return false
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	if not super(f,p,at,d,k,frozen):
		return false
	if not stamps.is_empty() and stamps.back().p==p:
		var q: Dictionary = stamps.back()
		q.cell = cell
		q["settled"] = f is Creature
		if not f is Creature:
			q.due = age+0.23
			receipts[f.get_instance_id()] = q
			if not court.hits.landed.is_connected(_receipt):
				court.hits.landed.connect(_receipt)
	return true


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.get_meta(&"transmute_owner",0)!=get_instance_id() or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	var q: Dictionary = receipts.get(id,{})
	if q.is_empty() or q.f!=f or q.p!=p:
		return
	receipts.erase(id)
	if not res.is_empty() and not res.get("clot",false) and not res.get("stone",false) and not res.get("cocoon",false) and (not res.get("blocked",false) or res.get("armor",false)):
		q.settled = true
	q.due = age


func dress(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not q.get("settled",false) or not Garden.still_opposed(source,f) or f.has_meta(JOINT) or bands.has(f.get_instance_id()):
		return
	if _damp(f,p) or not mobile(f) or not Hide.clear(p):
		note("loose",p)
		return
	var piece := Hide.tan(self,f,p,q.cell,true,false)
	if piece.is_empty():
		return
	var span := control(f,minf(float(cfg.wear_s),Tuning.f("rune.control_max_s")))
	if span<=0.0:
		Hide.drop(self,piece)
		return
	piece["until"] = age+span
	piece.end = age+span
	piece["pieces"] = [piece.duplicate()]
	piece["seam"] = age+float(cfg.arm_step_s)
	f.set_meta(JOINT,self)
	bands[f.get_instance_id()] = piece
	note("wrapped",p)
	cue("hand_close",p.global_position)


func _extend(q: Dictionary) -> void:
	if spec.form!="beam" or q.f is Creature or held<0.0 or jet.is_empty() or age<float(q.seam) or jet.hit.get("fighter")!=q.f:
		return
	q.seam = INF
	var f: Fighter = q.f
	for hand: Dictionary in f.arm.values():
		if q.p!=hand.fore and q.p!=hand.upper:
			continue
		var p: VoxelPart = hand.upper if q.p==hand.fore else hand.fore
		if not Hide.clear(p) or p.fighter!=f or _damp(f,p) or not sees(jet.from,p.global_position):
			return
		var cell := Plate.pick(f,p,p.global_position,float(cfg.plate_m)*f.S,false)
		var sleeve := Hide.tan(self,f,p,cell,true,false)
		if not sleeve.is_empty():
			sleeve.end = q.end
			q.pieces.append(sleeve)
			note("sleeve",p)
		return


func stride_factor(f: Fighter) -> float:
	if retired or not is_instance_valid(f) or not f.alive or not bands.has(f.get_instance_id()):
		return 1.0
	var id := f.get_instance_id()
	var q: Dictionary = bands[id]
	if q.ally or cut_now.has(id) or age>=float(q.until) or not Hide.live(self,q) or not mobile(f) or not Garden.still_opposed(source,f) or not home.can_hit(f) or not f.has_meta(JOINT) or f.get_meta(JOINT)!=self:
		return 1.0
	if q.pieces.any(func(item):return not Hide.live(self,item) or _damp(f,item.p)):
		return 1.0
	var u := clampf((age-float(q.born))/Tuning.f("combo.tanning.shrink_s"),0.0,1.0)
	return 1.0-Tuning.f("combo.tanning.max_slow")*smoothstep(0.0,1.0,u)


func _loosen(id: int,why: String) -> void:
	if not bands.has(id):
		return
	var q: Dictionary = bands[id]
	bands.erase(id)
	cut_now.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(JOINT) and q.f.get_meta(JOINT)==self:
		q.f.remove_meta(JOINT)
	for piece: Dictionary in q.pieces:
		Hide.drop(self,piece)
	q.pieces.clear()
	if not retired and why!="":
		note(why,id)


func slice_binding(p: VoxelPart) -> void:
	# Preserve material through the blade's own contact. The same
	# swing immediately stops slowing and frees the band next step.
	if retired or not is_instance_valid(p) or not is_instance_valid(p.fighter):
		return
	var id := p.fighter.get_instance_id()
	if bands.has(id) and bands[id].pieces.any(func(piece):return piece.p==p):
		cut_now[id] = true


func _nearby(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if retired:
		return
	for id: int in bands.keys():
		var q: Dictionary = bands[id]
		for piece: Dictionary in q.pieces:
			if not Hide.live(self,piece):
				continue
			var pos: Vector3 = piece.p.global_position
			var at := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pos,a,b)
			if at.distance_to(pos)<=r+piece.p.half_ext.length() and sees(at,pos):
				_loosen(id,why)
				break


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_nearby(a,b,r,"slit")


func water(at: Vector3,r: float) -> void:
	_nearby(at,at,r,"wet")


func flame(at: Vector3,r: float) -> void:
	_nearby(at,at,r,"burnt")


func counter(at: Vector3,r: float) -> void:
	_nearby(at,at,r,"undone")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="water":
		water(at,r)
	elif school=="fire":
		flame(at,r)
	elif school=="blades":
		blade(from if from.is_finite() else at,at,r)
	else:
		super(school,at,r,energy,from)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty():
		return
	for f: Fighter in Growth.bodies():
		if f==source or not Stitch.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var a := f.torso.global_position
		if a.distance_to(Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to))<=float(cfg.beam_width) and sees(jet.from,a):
			_assist(f,a)


func _sweep(q: Dictionary) -> void:
	super(q)
	if spec.form not in ["nova","wall","raise"]:
		return
	var eye: Vector3 = q.at+UP*0.81
	for f: Fighter in Growth.bodies():
		if not Stitch.friendly(self,f) or not is_instance_valid(f.torso) or not home.can_hit(f):
			continue
		if flat_gap(f,q.at)<=float(q.r) and absf(f.torso.global_position.y-eye.y)<1.56 and sees(eye,f.torso.global_position):
			_assist(f,eye)


func travel(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.caster==source and not p.has_meta(&"catcher_hold") and not p.ward_hit and sees(p.pos,p.pos+p.vel*dt*2.5):
			var hit := meet_friend(p)
			if not hit.is_empty():
				_arrive(p,hit)
	for id: int in bands.keys():
		var q: Dictionary = bands[id]
		if cut_now.has(id):
			_loosen(id,"slit")
		elif not Hide.live(self,q) or not home.can_hit(q.f) or not (Stitch.friendly(self,q.f) if q.ally else (Garden.still_opposed(source,q.f) and q.f.has_meta(JOINT) and q.f.get_meta(JOINT)==self)):
			_loosen(id,"released")
		elif q.pieces.any(func(piece):return not Hide.live(self,piece) or _damp(q.f,piece.p)):
			_loosen(id,"loose")
		elif not q.ally:
			_extend(q)
	for id: int in receipts.keys():
		if age>=float(receipts[id].due):
			receipts.erase(id)


func extra() -> bool:
	return not bands.is_empty()


func clear_all() -> void:
	for id: int in bands.keys():
		_loosen(id,"")
	receipts.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)


func _exit_tree() -> void:
	clear_all()
	super()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.065),1,264)
		var phase := 0.0 if quiet else age*4.75
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.079+(0.019 if lit else 0.0),FRESH if lit else Hide.PALE,1.27 if lit else 0.89))
	if spec.form=="wall":
		# Cross-laced hide tightens over the live strip.
		var seam_axis := flat_aim().cross(UP)
		var seam_time := 0.0 if quiet else age
		for clasp: Dictionary in marks+fields:
			var reach := minf(float(clasp.r),0.376)*(0.87+0.12*cos(seam_time*4.8))
			for stitch: int in [-1,1]:
				var head: Vector3 = clasp.at+seam_axis*reach*stitch+UP*1.84
				var hem: Vector3 = clasp.at+seam_axis*reach*stitch+UP*0.24
				Etch.line(out,hem,head,0.118,Hide.GRAIN,0.53)
				for tie: int in 3:
					var loop_at := hem.lerp(head,tie/3.0)
					var cross_at := hem.lerp(head,(tie+1)/3.0)-seam_axis*reach*stitch*2.0
					Etch.line(out,loop_at,cross_at,0.082,Hide.PALE,0.98)
					out.append(VoxelShape.cube(loop_at,0.139,FRESH,0.89))
	var t := 0.0 if quiet else age
	for q: Dictionary in bands.values():
		if not Hide.live(self,q):
			continue
		var k := 0.0 if q.ally else 1.0-stride_factor(q.f)
		for piece: Dictionary in q.pieces:
			if not Hide.live(self,piece):
				continue
			Hide.grain(out,piece,t)
			var p: VoxelPart = piece.p
			var width := maxf(0.138,maxf(p.half_ext.x,p.half_ext.z))+0.113-k*0.24
			for j in 3:
				var y := (j-1)*0.078
				for i in 10:
					var a := Vector3.RIGHT.rotated(UP,TAU*i/10.0)*width
					var b := a.rotated(UP,TAU/10.0)
					Etch.line(out,p.to_global(a+UP*y),p.to_global(b+UP*y),0.073,Hide.BARK if (i+j)%3 else Hide.GRAIN,0.61)
				var rim := Vector3.BACK*width+UP*y
				var tongue := Vector3.RIGHT*(0.26-k*0.52+0.037*sin(t*6.0+j))
				Etch.line(out,p.to_global(rim),p.to_global(rim+tongue),0.074,FRESH if q.ally else Hide.PALE,1.07)
	for q: Dictionary in fields:
		if spec.form not in ["wall","raise","rune"]:
			continue
		var h := 1.91 if spec.form=="raise" else (0.37 if spec.form=="rune" else 1.29)
		var a: Vector3 = q.at+UP*0.037
		var side := flat_aim().cross(UP)*0.31
		for j in range(-2,3):
			var off := side*j*0.46
			var b := a+UP*h+off+flat_aim()*0.091*sin(t*4.0+j)
			Etch.line(out,a+off,b,0.125,Hide.BARK if j%2 else Hide.GRAIN,0.53)
			Etch.line(out,b-side*0.093,b+side*0.087,0.064,Hide.PALE,1.19)
