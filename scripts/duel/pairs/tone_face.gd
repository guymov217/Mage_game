extends "res://scripts/duel/pairs/cast_lens.gd"
## The two sound orders share a three-pronged voice and the same real,
## limited breakage path. Only Downbeat has a free pressure front.
const Nib := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("67ffcf")
const AZURE := Color("39c7ff")
const RIM := Color("ffb34a")
const DOT := Color("fff9da")
var glass := {}
var next_note := 0.0


func ring_note(at: Vector3, scale_: float) -> void:
	if age<next_note:
		return
	next_note=age+0.135
	var pitch := clampf(1.78-0.58*scale_,0.64,1.46)
	note("pitch",pitch)
	if is_instance_valid(court.sound) and DisplayServer.get_name()!="headless":
		var voice: Node=court.sound.play("world.market_bell",at,"size_note",-13.5)
		if is_instance_valid(voice):
			voice.set("pitch_scale",pitch)


func fits(_item: float, _scale: float) -> bool:
	return true


func _reachable(at: Vector3, edge: Vector3, prop: Breakable) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at,edge,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or SolidPieces.breakable_of(hit.collider)==prop


func brittle(at: Vector3, radius: float, pitch: float) -> void:
	var cap := int(cfg.shatter_n)
	if glass.size()>=cap:
		return
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or b.broken or b.kind not in ["ice","glass","crystal"] or glass.has(b.get_instance_id()):
			continue
		if b.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(b)
		var edge := at.clamp(box.position,box.end)
		var side := box.size[box.size.max_axis_index()]
		var k := clampf(side,0.5,2.0)
		if at.distance_to(edge)>radius or not fits(k,pitch):
			continue
		if not distance_body and box.size[box.size.min_axis_index()]>0.35:
			continue
		if not _reachable(at,box.get_center(),b):
			continue
		glass[b.get_instance_id()]=true
		var d := at.direction_to(box.get_center())
		b.burst_now(edge,d if not d.is_zero_approx() else flat_aim(),budget*0.09)
		flare(edge,k)
		note("brittle",k)
		if glass.size()>=cap:
			return
	for c: Node in home._alive():
		if c==self:
			continue
		for a: Vector3 in c.ice_points():
			if a.distance_to(at)>radius or glass.has(a):
				continue
			var broad: bool=c.spec.form in ["wall","raise","nova"]
			if not fits(1.91 if broad else 0.71,pitch):
				continue
			if not sees(at,a-at.direction_to(a)*minf(0.24,at.distance_to(a))):
				continue
			glass[a]=true
			if c.has_method(&"_break_slab") and "sheet" in c:
				for slab: Dictionary in c.sheet.duplicate():
					if is_instance_valid(slab.body) and slab.at.distance_to(a-UP*0.8)<0.26:
						c._break_slab(slab)
						c.sheet.erase(slab)
						break
			else:
				c.shatter(a,0.47)
			if "ice" in c and c.ice!=null:
				c.ice.melt(a,0.47)
			flare(a,pitch)
			note("struck_ice",a)
			if glass.size()>=cap:
				return


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	disperse(at,r)
	note("air",at)


func _fan(out: Array, at: Vector3, d: Vector3, r: float, t: float) -> void:
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x=Vector3.RIGHT
	for j in 3:
		for i in 11:
			var u := i/5.0-1.0
			var a := at+x*u*r*(1.0-0.18*j)+d*r*(0.24-0.43*u*u-j*0.21)
			a+=UP*(0.06*r*sin(t*5.3+i)+0.11*j)
			out.append(VoxelShape.cube(a,0.074+r*0.043,RIM if i==0 or i==10 else (MINT if j!=1 else DOT),1.13))


func _bell(out: Array, at: Vector3, k: float, t: float) -> void:
	var r := 0.125*k
	for j in 3:
		for i in 10:
			var a := TAU*(i+0.5*j)/10.0+t*1.45
			var normal := Vector3(cos(a),0,sin(a))
			var pos := at+r*(normal*(1.03-j*0.24)+UP*(0.56*j-0.52))
			out.append(VoxelShape.cube(pos,r*0.51,RIM if j==0 else (DOT if i==0 else AZURE),1.11))
	out.append(VoxelShape.cube(at-UP*r*0.79+Vector3.RIGHT*sin(t*5.8)*r*0.29,r*0.67,DOT,1.29))


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	_bell(out,Vector3.ZERO,lens.k,0.0 if quiet else t)
	return out


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var at := source.torso.global_position
		if distance_body:
			_bell(out,at+UP*0.66,mantle_k,t)
		else:
			_fan(out,at+flat_aim()*0.44,flat_aim(),0.48,t)
	if not jet.is_empty():
		if distance_body:
			Nib.line(out,jet.from,jet.to,0.062,AZURE,1.12)
		else:
			# Keep a straight sounding string visible beneath the seven pressure fronts.
			var length_m: float = jet.from.distance_to(jet.to)
			var count := clampi(ceili(length_m/0.082),12,184)
			for j in count:
				var u := (j+0.5)/float(count)
				var pulse := pow(maxf(0.0,cos((u*7.0-t*2.0)*TAU)),4.0)
				var at: Vector3 = jet.from.lerp(jet.to,u)
				out.append(VoxelShape.cube(at,0.086+0.037*pulse,MINT.lerp(DOT,pulse),1.11))
		for i in 7:
			var at: Vector3=jet.from.lerp(jet.to,(i+1)/7.0)
			if distance_body:
				_bell(out,at,at_range(jet.from.distance_to(at)),t)
			else:
				# Stagger the echo sizes so the fans read as beats instead of two parallel bands.
				var width := 0.18+0.11*maxf(0.0,cos(t*5.4-i*1.7))
				_fan(out,at,jet.dir,width,t)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var r := float(q.r)
		var a: Vector3=q.at+UP*0.06
		var k := float(q.get("measure",0.81))
		var high := 2.27 if spec.form=="raise" else (1.56 if spec.form=="wall" else 0.39)
		if distance_body:
			_bell(out,a+UP*high,k*1.24,t)
		else:
			_fan(out,a+UP*high,flat_aim(),minf(r,0.83),t)
		for j in 18:
			var b := TAU*j/18.0
			var axis := Vector3(cos(b),0,sin(b))
			var top := a+axis*r+UP*(high*0.22*(1.0+sin(j*1.73+t*5.1)))
			var w := 0.058 if r<2.0 else 0.092
			Nib.line(out,a+axis*r,top,w,AZURE if distance_body else MINT,0.86)
			out.append(VoxelShape.cube(top,w*1.16,RIM,1.19))
	for pop: Dictionary in pops:
		var a := age-float(pop.born)
		if distance_body:
			_bell(out,pop.at,maxf(0.11,1.82-a*3.44),t)
		else:
			_fan(out,pop.at,flat_aim(),0.19+a,t)
	details(out)
