extends "res://scripts/duel/pairs/gravity_cast.gd"
## A timing and placement proxy. It can warn, arm, shed and open,
## but it has no offensive path. The rolled body alone spends impulse.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var host_roll: Node
var issued := 0


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var n := marks.size()
	super(at,r,k,wait,single)
	if marks.size()>n:
		marks.back()["order_index"] = issued
		issued += 1


func wall() -> void:
	var spots := row(3,float(cfg.half_m))
	for x: Vector3 in spots:
		if sees(ev.tip,x+UP*0.44):
			_point(x,float(cfg.wall_m),0.86)


func _open(q: Dictionary) -> void:
	if retired or not is_instance_valid(host_roll) or host_roll.retired or q.lifted:
		return
	var at: Vector3 = q.at
	var soil := ground(at)
	var high := at+UP*float(cfg.drop_m)
	if not soil.is_finite() or absf(soil.y-at.y)>0.14 or not sees(at+UP*0.08,high):
		note("roof",at)
		return
	# A shield in the actual falling column can catch this Chaos
	# body. Neither a remote bystander nor an allied ward spends it.
	var prey := 0
	var nearest := INF
	for f: Fighter in others():
		if not eligible(f,q.single) or not is_instance_valid(f.torso):
			continue
		var gap := flat_gap(f,at)
		if gap>float(q.r) or not sees(high,f.torso.global_position):
			continue
		if gap<nearest:
			prey = f.get_instance_id()
			nearest = gap
		if gap<0.49 and warded(f,ev.aim_dir,f.torso.global_position,"chaos"):
			return
	if int(q.single)!=0 and prey!=int(q.single):
		return
	host_roll.deliver(q,high,issued,prey)


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.072),1,288)
		var ray_scroll := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*3.34
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(-ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.092+(0.017 if ray_lit else 0.0),Color("fffaf0") if ray_lit else Color("ce9efe"),1.37 if ray_lit else 0.96))
	if marks.is_empty():
		Chart.paint(self,out)
