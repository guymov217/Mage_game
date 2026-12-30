extends "res://scripts/duel/pairs/bench_drive.gd"
## Every rebound is a straight continuation. Never aim at a target
## when a bank resolves. A spent throw cannot start another branch.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Gather := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Knots := preload("res://scripts/duel/pairs/wick_bonds.gd")
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var bonds := Knots.new()
var pile := false
var branches := []
var sap := {}
var queued := []
var spring := []
var cover: SolidPieces
var leaves := []


func release_look() -> Dictionary:
	return {"chunks":[OAK,Knots.TINT[1]],"light":Knots.TINT[2],"sparks":[Knots.TINT[2],GRAIN],"n":12}


func _straight(p: SolidPieces.Piece,wood: bool,id: int,count: int,end: float) -> void:
	p.g = 0.0
	p.g_after = 0.0
	p.drag = 0.0
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO
	p.kind = "blunt"
	p.can_sever = false
	p.hits = p.bounces+1
	p.set_meta(&"ord_live_wood",{"id":id,"wood":wood,"n":count,"end":end})


func burst() -> void:
	_charge(ev.tip,ev.aim_dir,1.0)


func nova() -> void:
	_charge(ev.tip,ev.aim_dir,1.0)
	var a := source.torso.global_position
	for q: Dictionary in Gather.row(self,a,a,float(cfg.nova_m)):
		if q.kind!="wood":
			continue
		var outward: Vector3 = (q.at-a).slide(UP).normalized()
		if not outward.is_zero_approx() and Gather.take(self,q):
			branches.append({"from":a+outward*0.18,"d":outward,"q":q})


func raise() -> void:
	# The existing spring spends its one real piece of furniture.
	# A stationary launch point cannot dismiss another live summon.
	base = spot_ahead()
	if base.is_finite():
		lasting = true
		cue("chunk_rise",base)
		note("post",base)


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()>n:
		_straight(thrown.back(),prop.kind=="wood",int(prop.id),0,age+float(cfg.flight_s))
	for q: Dictionary in branches:
		var item: Dictionary = q.q
		var k := float(item.k)/maxi(1,branches.size())
		_throw_again({"a":q.from,"d":q.d,"v":by_size("speed_mps"),"k":k,"n":0,"id":item.id,"end":age+float(cfg.flight_s),"j":budget*float(cfg.launch_k)*k})
	branches.clear()


func _throw_again(q: Dictionary) -> void:
	if retired or not home.live() or age>=float(q.end) or not is_instance_valid(source) or not source.alive or q.j<=0.05:
		return
	var p := throw_body("animation",float(q.j),_arrive.bind(float(q.k),float(q.j)),_flight(),q.a,q.d,float(q.v))
	if p!=null:
		_straight(p,true,int(q.id),int(q.n),float(q.end))
		if q.n>0:
			note("departed",q.d)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if retired or not _owns_prop(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	var wood: Dictionary = p.get_meta(&"ord_live_wood",{})
	var col: Variant = hit.get("collider")
	if p.ward_hit or hit.get("ward",false) or not wood.get("wood",false) or is_instance_valid(hit.get("fighter")) or not col is StaticBody3D or hit.get("floor",false):
		super(p,hit,k,native)
		return
	var n: Vector3 = hit.normal
	var incoming: Vector3 = hit.dir
	if n.is_zero_approx() or incoming.dot(n)>-0.055 or int(wood.n)>=Tuning.i("combo.green_wood.bounces") or age>=float(wood.end):
		super(p,hit,k,native)
		return
	var at: Vector3 = hit.at
	var dir := incoming.bounce(n.normalized()).normalized()
	var fraction := minf(1.0,p.mass_kg*float(hit.speed)/maxf(0.01,native))
	var j := native*fraction*float(cfg.retention)
	var v := float(hit.speed)*float(cfg.retention)
	var a := at+n.normalized()*(p.radius+0.048)
	p.state = SolidPieces.GONE
	if not sees(at+n*0.014,a) or j<=0.05 or v<1.03:
		_break(at,n)
		return
	queued.append({"a":a,"d":dir,"v":v,"k":k*fraction*float(cfg.retention),"n":int(wood.n)+1,"id":wood.id,"end":wood.end,"j":j})
	spring.append({"at":at,"d":dir,"born":age})
	note("bank",{"at":at,"incoming":incoming,"normal":n,"dir":dir,"n":int(wood.n)+1,"id":wood.id,"before":native,"after":j})
	cue("root_snap",at)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or not home.can_hit(f) or DuelDodge.passing(f):
		return
	if Stitch.friendly(self,f):
		if f==source or sap.has(f.get_instance_id()):
			return
		sap[f.get_instance_id()] = true
		for cut: VoxelPart in Stitch.wounds(f,at):
			if cut.fighter==f and not cut.has_meta(&"cocoon_dry") and not cut.has_meta(&"rime_stump") and Stitch.close(cut):
				note("stitched",cut)
				cue("palm_runes_seal",cut.global_position)
				leaves.append({"p":cut,"born":age})
				break
	elif Garden.opponent(self,f):
		super(f,p,at,d,k)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null:
		bonds.ticket(self,h,f,p)
		if not court.hits.landed.is_connected(_receipt):
			court.hits.landed.connect(_receipt)
	return h


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	bonds.settle(self,h,f,p,res)


func wall() -> void:
	super()
	if is_instance_valid(gate) and is_instance_valid(court.solid):
		cover = court.solid
		cover.blade_walls.append(self)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or not is_instance_valid(gate) or gate.broken or p.ward_hit or motion.is_zero_approx() or p.state!=SolidPieces.FLY or p.school!="animation" or p.has_meta(&"catcher_hold"):
		return {}
	if p.has_meta(&"ord_green_screen") and p.get_meta(&"ord_green_screen")==get_instance_id():
		return {}
	var axis := flat_aim()
	var plane_gap := (p.pos-gate.global_position).dot(axis)
	var side := 1.0 if plane_gap>=0.0 else -1.0
	var n := axis*side
	var speed := -motion.dot(n)
	if speed<=0.00001:
		return {}
	var t := (absf(plane_gap)-float(cfg.wall_depth_m)*0.5-p.radius-0.099)/speed
	if t<0.0 or t>1.0:
		return {}
	var a := p.pos+motion*t
	var off := a-gate.global_position
	if absf(off.dot(axis.cross(UP)))>float(cfg.wall_half_m)+p.radius or off.y<0.0 or off.y>float(cfg.wall_height_m)+p.radius:
		return {}
	return {"at":a,"n":n,"fraction":t,"curtain":self}


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or not is_instance_valid(gate) or gate.broken or p.state!=SolidPieces.FLY or p.has_meta(&"catcher_hold"):
		return false
	p.set_meta(&"ord_green_screen",get_instance_id())
	p.vel = p.vel.bounce(cut.n)*float(cfg.retention)
	p.pos = cut.at+cut.n*0.057
	p.basis = SolidPieces.basis_fwd(p.vel)
	note("turned",p.id)
	spring.append({"at":cut.at,"d":p.vel.normalized(),"born":age})
	cue("root_snap",cut.at)
	return true


func tick_extra(dt: float) -> void:
	bonds.tick(self,dt)
	for q: Dictionary in queued.duplicate():
		queued.erase(q)
		_throw_again(q)
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or not _owns_prop(p):
			continue
		var info: Dictionary = p.get_meta(&"ord_live_wood",{})
		if not info.is_empty() and age>=float(info.end):
			p.state = SolidPieces.GONE
			_break(p.pos,UP)
			continue
		if not sees(p.pos,p.pos+p.vel*dt*2.5):
			continue
		var touch := meet_friend(p)
		if not touch.is_empty():
			_body(touch.fighter,touch.part,touch.at,touch.dir,1.0)
			_break(touch.at,touch.dir)
	if not is_instance_valid(gate) and is_instance_valid(cover):
		cover.blade_walls.erase(self)
		cover = null
	spring = spring.filter(func(q):return age-float(q.born)<0.33)
	leaves = leaves.filter(func(q):return age-float(q.born)<0.51 and is_instance_valid(q.p))


func _points() -> Array:
	var out := super()
	for q: Dictionary in queued:
		out.append(q.a)
	return out


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	bonds.cut(self,at,at,r)
	for spot: Vector3 in _points():
		if spot.distance_to(at)<r+0.39 and (sees(at,spot) or (is_instance_valid(gate) and at.distance_to(gate.global_position)<r+0.43)):
			note("burnt",spot)
			retire()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="fire":
		flame(at,r)
	else:
		super(school,at,r,energy,from)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	bonds.cut(self,a,b,r)


func ongoing() -> bool:
	return not queued.is_empty() or not leaves.is_empty() or not spring.is_empty() or not bonds.waiting.is_empty() or not bonds.live.is_empty()


func finish_extra() -> void:
	bonds.clear()
	branches.clear()
	queued.clear()
	spring.clear()
	leaves.clear()
	if is_instance_valid(cover):
		cover.blade_walls.erase(self)
		cover = null
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	super(out,a,s,k,t)
	var flex := sin(t*11.31)*0.048*k
	for side: int in [-1,1]:
		var d := s*side
		var tip := a+d*0.29*k+UP*(0.26*k+flex*side)
		Ink.line(out,a+d*0.13*k,tip,0.079*k,Knots.TINT[1],0.73)
		Ink.line(out,tip,tip+d*0.169*k+UP*0.063*k,0.078*k,Knots.TINT[2],1.07)


func detail(out: Array) -> void:
	if spec.form=="wall" and is_instance_valid(gate) and not gate.broken:
		var arch_axis := flat_aim().cross(UP)
		var bow_time := 0.0 if rest else sin(age*5.0)*0.086
		var crown := gate.global_position+UP*(float(cfg.wall_height_m)+0.046)
		for branch: int in [-1,1]:
			var bough := crown
			for bud in range(1,10):
				var spread := float(bud)/9.0
				var fork := crown+arch_axis*branch*spread*float(cfg.wall_half_m)+UP*(0.86+bow_time)*sin(spread*PI)
				Ink.line(out,bough,fork,0.143,Knots.TINT[0],0.33)
				if bud%2:
					var leaf := fork+arch_axis*branch*0.13+UP*0.23
					Ink.line(out,fork,leaf,0.114,Knots.TINT[1],0.75)
					out.append(VoxelShape.cube(leaf,0.122,Knots.TINT[2],0.96))
				bough = fork
	for q: Dictionary in spring:
		var u := clampf((age-float(q.born))/0.33,0.0,1.0)
		var side: Vector3 = q.d.cross(UP)
		for i in range(-3,4):
			var a: Vector3 = q.at+side*0.136*i
			var b: Vector3 = a+q.d*(0.49-0.035*i*i)*sin(u*PI)
			Ink.line(out,a,b,0.079,Knots.TINT[1] if i%2 else Knots.TINT[2],0.86)
	for q: Dictionary in leaves:
		if not is_instance_valid(q.p):
			continue
		var u := clampf((age-float(q.born))/0.51,0.0,1.0)
		for i in 6:
			var a: Vector3 = q.p.global_position+UP*0.33*u
			var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0)
			Ink.line(out,a+d*0.11,a+d*0.24+UP*0.17,0.079,Knots.TINT[2],0.97)
