extends "res://scripts/duel/pairs/fire_gate.gd"
## One paid fire front. Pictures never enter embers or beds. The
## victim cap is shared by the impact and every subsequent footfall.
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Auburn := Color("982f39")
const Iris := Color("ba8bee")
const Flame := Color("ff9f2d")
const White := Color("fff29f")
var beds := []
var echoes := {}
var bent := {}
var quiet := false
var exposed := false
var gear := []
var decoys := []
var silhouettes := []
var pure := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	pure = spec.subject=="fire"
	super()


func release_look() -> Dictionary:
	return {"chunks":[Auburn,Flame,Iris],"sparks":[White,Iris],"light":Flame,"n":12}


func bolt() -> void:
	var p := throw_body("fire",budget,_land,Coal.flight.bind(quiet),ev.tip,ev.aim_dir,float(cfg.ball_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.can_sever = false
	cue("fire_wave",ev.tip)
	if not pure:
		for i in 3:
			var d := (ev.aim_dir+_split(i)*0.095).normalized()
			silhouettes.append({"from":ev.tip,"d":d,"end":age+float(cfg.ghost_s)})
		note("fronts",4)


func _split(i: int) -> Vector3:
	return flat_aim().cross(UP).rotated(UP,i*TAU/3.0)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var at: Vector3 = hit.at+hit.normal*0.09
	if is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		if not _scorch(f,hit.part,hit.at,hit.dir,1.0):
			return
		at = f.torso.global_position
	var foot := ground(at)
	if not pure and foot.is_finite() and sees(at,foot+UP*0.19):
		place(foot,float(cfg.bolt_m),1.0)
	silhouettes.clear()
	splash(hit.at,hit.normal,12,2.69,0.066,[White,Flame,Iris],0.41)


func burst() -> void:
	var at := source.torso.global_position
	for target: Array in near(at,float(cfg.burst_m)):
		var p: VoxelPart = target[2]
		var d := at.direction_to(p.global_position)
		if d.slide(UP).normalized().dot(flat_aim())<cos(deg_to_rad(float(cfg.fan_deg))):
			continue
		var point := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
		_scorch(target[0],p,point,d,0.87)
	var front := ground(at+flat_aim()*1.61)
	if front.is_finite() and sees(at,front+UP*0.46):
		place(front,float(cfg.bolt_m),0.72)
	cue("fire_wave",ev.tip)


func _lane(dt: float) -> void:
	var started := _sprayed
	super(dt)
	if started or not _sprayed or jet.is_empty() or pure:
		return
	var foot := ground(jet.from)
	if not foot.is_finite() or beds.is_empty():
		return
	var end: Vector3 = beds[0].at
	for i in 4:
		var spot := ground(foot.lerp(end,0.24+i*0.19)+UP*0.21)
		if spot.is_finite() and sees(jet.from,spot+UP*0.28):
			place(spot,0.45,0.71)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var amount := j if pure else minf(left_for(f),maxf(j,Tuning.f("combo.min_body_impact")))
	return super(f,p,at,d,amount,school,kind,heat)


func _scorch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not impact(f,p,at,d,k):
		return false
	var share_ := 1.0 if pure else Tuning.f("combo.payload_share")
	if ignite(f,p,at,float(cfg.flame_s)*share_):
		var ember: Dictionary = embers.back()
		ember.f = f
		var cloth := ClothLayer.surface(p,false) if not f is Creature else null
		ember.cloth = cloth!=null and lit_here(cloth,ClothLayer._snap(cloth,p.to_local(at)))
		if pure and spec.form!="imbue":
			_cast_shadow(f,ember)
	return true


func _burning(e: Dictionary) -> bool:
	if e.is_empty() or age>=float(e.end) or not is_instance_valid(e.p) or e.p.missing or e.p.severed or not is_instance_valid(e.f) or not e.f.alive or e.p.fighter!=e.f:
		return false
	if e.f is Creature:
		return true
	if e.cloth:
		var cloth := ClothLayer.surface(e.p,false)
		return cloth!=null and lit_here(cloth,ClothLayer._snap(cloth,e.lp))
	for spot: Dictionary in e.p.spots:
		if spot.kind=="fire" and float(spot.t)>0.0:
			return true
	return false


func _cast_shadow(_f: Fighter,_e: Dictionary) -> void: pass
func _images(_dt: float) -> void: pass
func _scene(_out: Array) -> void: pass


func _image_points(at: Vector3) -> Array:
	var out := []
	if exposed:
		return out
	var n := 3 if not pure else (1 if spec.form in ["wall","raise"] else 0)
	for i: int in n:
		var axis := -flat_aim().cross(UP) if pure else _split(i)
		if not pure and spec.form=="wall":
			axis = flat_aim()*[-1.0,1.0,2.0][i]
		var point := ground(at+axis*float(cfg.split_m)+UP*0.44)
		if point.is_finite() and sees(at+UP*0.51,point+UP*0.51):
			out.append(point)
	return out


func place(at: Vector3,radius: float,k: float,single := 0,along := Vector3.ZERO) -> void:
	if retired or not at.is_finite() or beds.size()>=int(cfg.max_n):
		return
	var duration := float(cfg.patch_s) if pure else Tuning.f("combo.illusion_fire.patch_s")
	if spec.form in ["raise","wall"]:
		duration = maxf(duration,minf(4.81,spec.duration_s))
	var high := spec.form in ["wall","raise"]
	var cell := {"at":at,"r":radius,"single":single,"d":along,"k":k,"end":age+duration,"tall":high,"born":age}
	beds.append(cell)
	if spec.form!="imbue":
		for point: Vector3 in _image_points(at):
			decoys.append({"at":point,"r":radius,"tall":high,"end":cell.end,"born":age})
	if beds.size()==1:
		cue("fire_wave",at)
		note("live_field",at)
	if not decoys.is_empty():
		note("false_fields",decoys.size())


func _cross(cell: Dictionary) -> void:
	var a: Vector3 = cell.at+UP*(0.68 if cell.tall else 0.18)
	for f: Fighter in others():
		if not eligible(f,int(cell.single)) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var p := brushes(f,a,float(cell.r))
		if p==null:
			continue
		var point := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if not sees(a,point):
			continue
		var way: Vector3 = cell.d
		if way.is_zero_approx():
			way = (f.torso.global_position-source.torso.global_position).slide(UP).normalized()
		elif spec.form=="nova":
			way = -way
		if _scorch(f,p,point,way,float(cell.k)):
			note("crossed",f.get_instance_id())


func advance(dt: float,read: bool) -> void:
	for piece: SolidPieces.Piece in thrown:
		if piece.ward_hit and not told.has("ward"):
			note("ward")
	if not exposed and Reveal.marked(source):
		_clear_false()
	for cell: Dictionary in beds.duplicate():
		if age>=float(cell.end):
			beds.erase(cell)
		elif read:
			_cross(cell)
	decoys = decoys.filter(func(q):return age<float(q.end))
	silhouettes = silhouettes.filter(func(q):return age<float(q.end))
	embers = embers.filter(func(e):return _burning(e))
	_images(dt)


func _clear_false() -> void:
	exposed = true
	decoys.clear()
	silhouettes.clear()
	for clone: Node3D in gear:
		if is_instance_valid(clone):
			clone.hide()
			clone.queue_free()
	gear.clear()
	if not retired and not is_queued_for_deletion():
		note("shown")


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Echo.draw_aim(self,f,origin)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	Echo.shine(self,a,b,width,skin)
	if exposed:
		return
	var points := []
	if is_instance_valid(source) and is_instance_valid(source.torso):
		points.append(source.torso.global_position)
	if not trap.is_empty():
		points.append(trap.at+UP*0.31)
		points.append_array(_image_points(trap.at))
	for q: Dictionary in beds+decoys:
		points.append(q.at+UP*0.29)
	for clone: Node3D in gear:
		if is_instance_valid(clone):
			points.append(clone.global_position)
	for q: Dictionary in silhouettes:
		points.append(q.from+q.d*float(cfg.ball_mps)*age)
	for pt: Vector3 in points:
		var nearest := Geometry3D.get_closest_point_to_segment(pt,a,b)
		if nearest.distance_to(pt)<=width+0.79 and sees(nearest,pt):
			_clear_false()
			break


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light" and not retired:
		lit_segment(at,at+UP*0.66,r,null)


func water(at: Vector3,r: float) -> void:
	if retired:
		return
	super(at,r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not bent.has(p.id) and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			bent[p.id] = true
			p.vel = p.vel.rotated(UP,float(cfg.wet_turn))
			p.basis = SolidPieces.basis_fwd(p.vel)
			note("deflected",p.id)
	for cell: Dictionary in beds.duplicate():
		if at.distance_to(cell.at)<=r+float(cell.r) and sees(at+UP*0.09,cell.at+UP*0.11):
			beds.erase(cell)
			note("quenched",cell.at)
			cue("steam_hiss",cell.at)
	for q: Dictionary in echoes.values():
		if q.has("ember") and not embers.has(q.ember):
			Echo.strip(self,q)
		elif q.f==source and source.torso.global_position.distance_to(at)<=r+0.58:
			Echo.strip(self,q)
			coat = 0.0


func hazard(at: Vector3) -> Vector3:
	for cell: Dictionary in beds:
		if near_flat(cell.at,at,float(cell.r)):
			return cell.at
	return super(at)


func active() -> bool:
	return not beds.is_empty() or not echoes.is_empty() or not silhouettes.is_empty() or not decoys.is_empty()


func retire() -> void:
	if retired:
		return
	for q: Dictionary in echoes.values():
		Echo.strip(self,q)
	super()
	_clear_false()
	beds.clear()


func _plume(out: Array,at: Vector3,height: float,bright: bool,seed: int,t: float) -> void:
	var axis := flat_aim().cross(UP)
	for i in 5:
		var u := (i+1)*0.2
		var sway := sin(seed+t*8.0+u*3.5)
		var lean := axis*0.088*sway*u if bright else axis*0.067*u
		var point := at+UP*(height*u)+lean
		var col := (White if i<2 else Flame) if bright else (Flame if i<3 else Iris)
		out.append(VoxelShape.cube(point,0.152-0.017*i,col,1.07 if bright else 0.76))


func _bed(out: Array,q: Dictionary,hot: bool,t: float) -> void:
	var scale_ := minf(1.0,maxf(0.1,(float(q.end)-age)*5.4))
	var count := 8 if q.tall else 5
	for j: int in count:
		var axis := flat_aim().rotated(UP,j*2.39)
		var r := 0.061+j*0.07
		var foot: Vector3 = q.at+axis*r
		var h := (1.43 if q.tall else 0.66)*(1.0-0.059*j)
		if hot:
			h *= 1.07+0.14*sin(j*2.8+t*8.2)
		# Under a held false channel the embers spread along the floor.
		# Keep the real bed and its copies below the airborne strands.
		if not pure and not q.tall and not jet.is_empty():
			h *= 0.59
		out.append(VoxelShape.cube(foot+UP*0.061,0.177,Auburn if hot else Iris,0.34))
		_plume(out,foot,h*scale_,hot,j,t)


func _brand(out: Array,a: Vector3,hot: bool,t: float) -> void:
	for i in 3:
		var d := _split(i)
		var tip := a+d*0.42
		_plume(out,tip,0.33,hot,i,t)
		for j in 5:
			out.append(VoxelShape.cube(tip.lerp(a-d.cross(UP)*0.29,j*0.2)+UP*0.058,0.085,Flame if hot else Iris,0.74))


func paint(out: Array) -> void:
	if retired:
		return
	var t := 0.0 if quiet else age
	for q: Dictionary in beds:
		_bed(out,q,true,t)
	for q: Dictionary in decoys:
		_bed(out,q,false,t)
	for e: Dictionary in embers:
		if is_instance_valid(e.p):
			_plume(out,e.p.to_global(e.lp),0.43,true,1,t)
	if not trap.is_empty():
		_brand(out,trap.at,true,t)
		if not pure:
			for a: Vector3 in _image_points(trap.at):
				_brand(out,a,false,t)
	if not jet.is_empty():
		for i: int in (1 if pure or exposed else 4):
			var dest: Vector3 = jet.to+(_split(i-1)*float(cfg.split_m) if i else Vector3.ZERO)
			var count := clampi(ceili((jet.from as Vector3).distance_to(dest)/0.089),12,196) if i==0 else 42
			for j in count:
				# A flicker of the purple doubles exposes the live golden
				# thread when the four rays overlap from a side view.
				if i>0 and (j+int(t*12.0)+i)%4==0:
					continue
				var u := j/float(count)
				var coal := (White if fposmod(u*5.0-t,1.0)<0.18 else Flame) if i==0 else Iris
				out.append(VoxelShape.cube(jet.from.lerp(dest,u)+UP*0.039*sin(j+t*7.0),0.108,coal,1.17 if i==0 else 0.87))
	for row_: Dictionary in silhouettes:
		var ball: Vector3 = row_.from+row_.d*age*float(cfg.ball_mps)
		for i in 6:
			out.append(VoxelShape.cube(ball-row_.d*i*0.087,0.206-i*0.025,Flame if i<2 else Iris,0.93))
	if coat>0.0 and is_instance_valid(source):
		_plume(out,source.torso.global_position-flat_aim().cross(UP)*0.31,0.61,true,1,t)
	_scene(out)


func glows() -> Array:
	var lamps := []
	for e: Dictionary in embers:
		if is_instance_valid(e.p):
			lamps.append({"at":e.p.to_global(e.lp)+UP*0.14,"c":Flame,"e":1.44,"r":2.21})
			if lamps.size()==2:
				return lamps
	for q: Dictionary in beds:
		lamps.append({"at":q.at+UP*0.37,"c":Flame,"e":1.26,"r":1.82})
		if lamps.size()==2:
			break
	return lamps
