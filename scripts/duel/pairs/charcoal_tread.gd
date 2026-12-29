extends RefCounted
const Coal := preload("res://scripts/duel/pairs/charcoal_piece.gd")
const Tread := preload("res://scripts/duel/pairs/redwater_prints.gd")
const UP := Vector3.UP


static func spiral(t: float,speed: float,look: Dictionary,quiet: bool) -> Array:
	var out := []
	var phase := 0.0 if quiet else t*5.8
	for i in 26:
		var u := i/25.0
		var a := u*TAU*1.75+phase
		var center := Vector3.BACK*(u*minf(t*speed+0.18,1.18)-0.19)
		var d := Vector3(cos(a),sin(a),0.0)
		var r := 0.19-0.088*u
		out.append(VoxelShape.cube(center,r,Coal.COAL[i%3],0.0))
		out.append(VoxelShape.cube(center+d*r,r*0.43,Color("f2ddc5") if look.bright else Coal.BRASS,0.0))
		if look.haze:
			out.append(VoxelShape.cube(center-d*r*1.4,r*0.31,Coal.COAL[2],0.0))
	return out


static func held(q: Dictionary) -> bool:
	return is_instance_valid(q.w) and is_instance_valid(q.wand) and q.w.held_wand()==q.wand and q.w.wand_side()==q.side and is_instance_valid(q.p) and not q.p.severed and not q.p.missing


static func draw(c: Node,out: Array,quiet: bool) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var t := 0.0 if quiet else float(c.age)
	for q: Dictionary in c.prints:
		var k := clampf((float(q.end)-c.age)*3.0,0.1,1.0)
		var across: Vector3 = q.dir.cross(UP)*(-1.0 if q.side==0 else 1.0)
		for v: Vector2 in Tread.SHOE:
			var a: Vector3 = q.at+q.dir*v.y+across*v.x+UP*0.014
			out.append(VoxelShape.cube(a,0.073*k,Coal.COAL[0],0.044,0.27))
	for q: Dictionary in c.grips:
		if not held(q):
			continue
		var p: VoxelPart = q.p
		for i in 11:
			var d := Vector3(cos(TAU*i/11.0),0,sin(TAU*i/11.0))
			out.append(VoxelShape.cube(p.to_global(d*p.half_ext*1.17-UP*p.half_ext.y*0.72),0.048,Coal.COAL[i%3],0.071))
	if c.coat>0.0:
		var p: VoxelPart = c.casting_arm()
		if is_instance_valid(p):
			for i in 13:
				var d := Vector3(cos(TAU*i/13.0),0,sin(TAU*i/13.0))
				out.append(VoxelShape.cube(p.to_global(d*p.half_ext*1.31+UP*p.half_ext.y*(i-6)*0.13),0.072,Coal.BRASS if i%4==0 else Coal.COAL[0],0.46))
	if c.wave.is_finite():
		var reach := float(c.cfg.nova_m) if c.spec.form=="nova" else float(c.cfg.fan_m)
		var arc := TAU if c.spec.form=="nova" else 2.0*deg_to_rad(float(c.cfg.fan_deg))
		for i in 39:
			var d: Vector3 = c.flat_aim().rotated(UP,arc*(i/38.0-0.5))
			var at: Vector3 = c.wave+d*reach*minf(1.0,c.age/float(c.cfg.sweep_s))
			out.append(VoxelShape.cube(at+UP*0.2*cos(i),0.149,Coal.COAL[i%3],0.063))
	var index := -1
	for q: Dictionary in c.mounts:
		if q.kind=="wall":
			index+=1
		if not q.alive or q.kind not in ["wall","raise","floor"]:
			continue
		var u := clampf((c.age-float(q.start))/float(c.cfg.arm_s),0.08,1.0)
		var size := 0.194 if q.kind=="wall" else 0.25
		var h := 2.92 if q.kind=="raise" else (0.44 if q.kind=="floor" else (2.22 if index%2 else 1.28))
		var lean := 0.37 if index%2 else -0.33
		for j in 15:
			var a: Vector3 = q.foot+(UP*h+side*lean)*u*j/14.0+UP*0.052
			for k in 3:
				var point := a+side*(k-1)*size*0.82
				var crack := k==1 and j%4!=0
				var color: Color = Coal.COAL[(j+k)%3]
				if crack:
					color = Coal.HOT if q.has("hot") else Coal.BRASS
				out.append(VoxelShape.cube(point,size*(0.68 if crack else 1.0),color,0.91 if crack else 0.062))
			if j%3==0:
				out.append(VoxelShape.cube(a+side*0.39+UP*0.14*sin(t*2.5+j),0.068,Coal.COAL[1],0.073))
