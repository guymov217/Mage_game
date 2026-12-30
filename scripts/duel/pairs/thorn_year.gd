extends "res://scripts/duel/pairs/amber_window.gd"
## Each amber capsule grows an actual projectile screen. Body movement
## stays possible through it, paying a limited thorn contact at its rim.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
var roots := []
var nicked := {}
var survey := 0.0


func start() -> void:
	accent = Hedge.LEAF
	paint_edge = Hedge.BARK
	super()


func _sprout(q: Dictionary,pt: Vector3) -> void:
	var a := closest(q,pt)
	var floor_ := ground(pt)
	if not floor_.is_finite() or absf(floor_.y-pt.y)>2.87 or not sees(a,floor_+UP*0.32):
		return
	Hedge.add(self,floor_,float(cfg.stem_m),float(cfg.height_m),age,float(cfg.grow_s),q.end,q.id)


func _rim(q: Dictionary) -> void:
	var r := float(q.r)*0.87
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	if a.distance_to(b)>1.76:
		var side := a.direction_to(b).cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b)/0.76),3,19)
		for i: int in n+1:
			var mid := a.lerp(b,float(i)/n)
			_sprout(q,mid+side*r)
			_sprout(q,mid-side*r)
	else:
		var n := clampi(ceili(TAU*r/0.71),8,29)
		for j: int in n:
			_sprout(q,a+flat_aim().rotated(UP,TAU*j/n)*r)
	for b_: Breakable in Breakable.all:
		if not is_instance_valid(b_) or b_.kind!="wood" or b_.broken or not court.is_ancestor_of(b_) or b_.is_queued_for_deletion():
			continue
		var box := Growth.box_of(b_)
		var from := closest(q,box.get_center())
		var face := from.clamp(box.position,box.end)
		var pos := face+face.direction_to(from)*0.087
		if face.distance_to(from)<=float(q.r) and sees(from,pos):
			Hedge.add(self,pos,0.48,1.26,age,float(cfg.grow_s),q.end,q.id,b_)


func _brush(f: Fighter) -> void:
	var id := f.get_instance_id()
	if not _allowed(f) or nicked.has(id):
		return
	for q: Dictionary in roots:
		var h := Hedge.height(self,q)
		if h<0.31:
			continue
		var a: Vector3 = q.at+UP*minf(0.54,h*0.65)
		if flat_gap(f,a)>float(q.r)+0.44:
			continue
		var p := brushes(f,a,float(q.r)+0.12)
		if not _live(p) or not sees(a,p.global_position):
			continue
		var dir := a.direction_to(p.global_position)
		if dir.is_zero_approx():
			dir = flat_aim()
		if warded(f,dir,p.global_position,"nature"):
			return
		var k := float(cfg.cut_k)*Tuning.f("combo.payload_share")
		var hit := blow(f,p,p.global_position,dir,budget*k,"nature","cut")
		if hit==null:
			return
		hit.set_meta(&"bone_safe",true)
		hit.set_meta(&"school_trial",true)
		hit.set_meta(&"depth_k",0.3*Tuning.f("combo.payload_share"))
		SpellHits.set_edge(hit,flat_aim().cross(UP)*0.089)
		nicked[id] = true
		splash(p.global_position,UP,6,1.03,0.046,[Hedge.GOLD,Hedge.LEAF],0.82)
		note("thorn_cut",id)
		return


func advance(dt: float) -> void:
	super(dt)
	var zones := {}
	for q: Dictionary in pockets:
		zones[q.id] = true
		if not q.get("seeded",false):
			q["seeded"] = true
			_rim(q)
	roots = roots.filter(func(x):return zones.has(x.zone) and Hedge.living(self,x))
	if roots.is_empty():
		Hedge.detach(self)
	elif age>=survey:
		survey = age+float(cfg.scan_s)
		for f: Fighter in others():
			_brush(f)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	return Hedge.stop(self,p,cut)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	Hedge.sever(self,a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	Hedge.sever(self,at,at,r,"burnt")


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="chaos":
		var zones := {}
		for q: Dictionary in pockets:
			zones[q.id] = true
		roots = roots.filter(func(x):return zones.has(x.zone))
		if roots.is_empty():
			Hedge.detach(self)


func clear_objects() -> void:
	Hedge.detach(self)
	roots.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		var across := flat_aim().cross(UP)
		# A low interwoven hedge shows where the real thorn stems will open.
		for i: int in sites.size():
			var root: Vector3 = sites[i].at+UP*0.12
			for slope: float in [-1.0,1.0]:
				var tip := root+across*(0.49*slope)+UP*(0.84+0.058*sin(t*2.0+i))
				Ink.line(out,root,tip,0.142,Hedge.BARK,0.34)
				for n in 3:
					var base := root.lerp(tip,0.29+n*0.32)
					var spike := base+UP*(0.31-n*0.032)-across*(slope*0.13)
					Ink.line(out,base,spike,0.116,Hedge.JADE,0.48)
					out.append(VoxelShape.cube(spike,0.135,Hedge.LEAF,0.84))
	Hedge.draw(self,out,t)
