extends "res://scripts/duel/pairs/water_mirage.gd"
## A dry path gives one reflection. Additional arcs begin at real wet
## ground, ice or a polished metal face and never enter SolidPieces.
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Coat := preload("res://scripts/duel/pairs/mirage_coat.gd")
var mirrors := []
var doubles := Coat.new()
var next_read := 0.0


func place(at: Vector3) -> void:
	if spec.form=="beam":
		_spawn(at,float(cfg.lane_m))
	else:
		super(at)


func _candidate(a: Vector3,b: Vector3,p: Vector3,kind: String,options: Array) -> void:
	if not p.is_finite():
		return
	var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(p,a,b)
	var gap := p.distance_to(q)
	if gap>Tuning.f("combo.illusion_water.mirror_m") or not sees(p+UP*0.092,q):
		return
	for other: Dictionary in options:
		if (other.p as Vector3).distance_to(p)<float(cfg.mirror_gap_m):
			return
	options.append({"p":p,"gap":gap,"kind":kind})


func launch(a: Vector3,b: Vector3) -> void:
	if cleared or not b.is_finite():
		return
	var options := []
	for q: Dictionary in home.water_floor.pools:
		if not ponds.has(q):
			_candidate(a,b,q.at,"ice" if q.chill>0.0 else "water",options)
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for p: Vector3 in c.ice_points():
			_candidate(a,b,p,"ice",options)
	for prop: Breakable in Breakable.all:
		if not is_instance_valid(prop) or prop.broken or not prop.is_inside_tree() or prop.kind not in Arc.Pulse.METALS or prop.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(prop)
		var center := box.get_center()
		var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(center,a,b)
		var face := q.clamp(box.position,box.end)
		_candidate(a,b,face+center.direction_to(face)*0.12,"metal",options)
	options.sort_custom(func(x,y):return x.gap<y.gap)
	mirrors.clear()
	var fixed := spec.form in ["burst","imbue"]
	var count := 3 if fixed else mini(3,1+options.size())
	for i: int in count:
		var slot := Vector3.ZERO
		var kind := "air"
		if i<options.size() and i<2:
			slot = options[i].p+UP*0.12
			kind = options[i].kind
		else:
			slot = a+side*(1.1 if i%2==0 else -1.1)+UP*(0.14+i*0.16)
		var offset := ((slot-a).slide(UP)).dot(side)
		var right := side*(1.0 if offset>=0.0 else -1.0)
		var end := b+right*(0.37+0.21*i)
		if kind!="air":
			end.y = slot.y+maxf(0.38,absf(b.y-slot.y))
		var seconds := maxf(0.19,a.distance_to(b)/float(cfg.strike_mps))
		mirrors.append({"a":slot,"b":end,"at":slot,"kind":kind,"right":right,"born":age,"duration":seconds})
	note("surfaces",mini(2,options.size()))
	note("orbs",count+1)


func imbue() -> void:
	super()
	doubles.begin(self)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return doubles.view(self,f,origin)


func show_light(a: Vector3,b: Vector3,r: float) -> void:
	var found := false
	for skin: Node3D in doubles.images:
		if skin.visible and lit(a,b,skin.global_position,r+0.63):
			found = true
	for q: Dictionary in mirrors:
		if lit(a,b,q.at,r+0.17) or lit(a,b,q.a,r+0.27):
			found = true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and lit(a,b,p.pos,r+p.radius):
			found = true
	if found:
		cleared = true
		clean_up()
		note("revealed")


func update_images(_dt: float) -> void:
	doubles.track(self)
	if held>=0.0 and not jet.is_empty() and age>=next_read:
		next_read = age+0.19
		launch(jet.from,jet.to)
	for q: Dictionary in mirrors.duplicate():
		var u := clampf((age-float(q.born))/float(q.duration),0.0,1.0)
		q.at = q.a.lerp(q.b,u)+UP*sin(PI*u)*0.37
		if u>=1.0 and trap.is_empty() and posts.is_empty() and held<0.0:
			mirrors.erase(q)


func running() -> bool:
	return super() or not mirrors.is_empty()


func clean_up() -> void:
	mirrors.clear()
	doubles.stop(self)


func _exit_tree() -> void:
	doubles.stop(self)
	super()


func paint(out: Array) -> void:
	super(out)
	if retired or cleared:
		return
	for skin: Node3D in doubles.images:
		if not skin.visible:
			continue
		for i in 9:
			var a := skin.global_position+side*(i-4)*0.091-UP*fposmod(i*0.28+(0.0 if quiet else age*1.74),1.07)
			Ink.line(out,a,a-UP*0.14,0.046,BLUE if i%2 else LILAC)
	for q: Dictionary in mirrors:
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var at: Vector3 = q.at
		if spec.form=="beam":
			ribbon(out,a,b,LILAC)
		elif spec.form in ["wall","raise","rune"]:
			var high := 0.62 if spec.form=="rune" else 1.92
			ribbon(out,b,b+UP*high,LILAC)
			for j in 3:
				var x: Vector3 = q.right*0.31*(j-1)
				Ink.line(out,b+x,b+x+UP*high,0.083,BLUE)
		else:
			out.append(VoxelShape.cube(at,0.225,BLUE,0.26))
			for j in 8:
				var rot := TAU*j/8.0+(0.0 if quiet else age*6.41)
				var v: Vector3 = q.right*cos(rot)+UP*sin(rot)
				Ink.line(out,at+v*0.135,at+v*0.17-flat_aim()*0.14,0.055,LILAC if j%2 else WHITE)
