extends "res://scripts/duel/pairs/living_scale.gd"
## A large lantern finds more hidden bodies with a shorter flash.
## A stationary light is permitted to reveal newcomers but not to
## blind them every tick. A marked face must remain in clear sight.
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const MILK := Color("fffbe0")
const AMBER := Color("f19b38")
const BLUE := Color("66d9e7")
var lanterns := []
var shown := {}
var _look_due := 0.0
var _beam_lit := false


func palette() -> Array:
	return [AMBER,MILK,BLUE,MILK]


func radius_for(k: float) -> float:
	return k * float(cfg.reach_light_m)


func dazzle(k: float) -> float:
	var spread := k/Tuning.f("size.min_scale")
	return minf(float(Tuning.value("light.glare").limit_s),float(cfg.flash_s)*clampf(spec.power,0.72,1.0)/(spread*spread))


func _open_light(at: Vector3,k: float,flash_now: bool,one := 0) -> void:
	if not at.is_finite() or retired:
		return
	var r := radius_for(k)
	var item := {"at":at, "k":k, "r":r, "born":age, "end":age+float(cfg.shine_s), "one":one}
	if lanterns.size()<6:
		lanterns.append(item)
	note("lit_radius",r)
	note("exposure_s",dazzle(k))
	if flash_now:
		for f: Fighter in others():
			if eligible(f,one) and f.torso.global_position.distance_to(at)<r+0.63 and not DuelWard.covers(f,at.direction_to(f.torso.global_position)):
				Flash.flash(self,at,r,dazzle(k),1.0,false,f)
	_look_due = 0.0


func received(f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	# Keep the light on the near side of cloth. A burst uses a
	# diffuser; shrinking its bead still cannot triple the flash.
	var glow := maxf(1.27,k) if spec.form=="burst" else k
	_open_light(at-d*0.18,glow,true,f.get_instance_id() if spec.form=="imbue" else 0)


func on_surface(hit: Dictionary,k: float) -> void:
	# SolidPieces sends its contact normal. A wall should illuminate
	# its near face instead of burying the lantern in the masonry.
	var pt: Vector3 = hit.at + (hit.get("normal",UP) as Vector3)*0.075
	_open_light(pt,maxf(1.27,k) if spec.form=="burst" else k,true)


func _lane(dt: float) -> void:
	super(dt)
	if not _beam_lit and not jet.is_empty() and not is_instance_valid(jet.hit.get("fighter")) and not jet.hit.get("ward",false):
		_beam_lit = true
		_open_light(jet.to-jet.dir*0.12,at_range(jet.from.distance_to(jet.to)),true)


func _sources() -> Array:
	var lit := lanterns.duplicate()
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		lit.append({"at":source.torso.global_position,"r":radius_for(mantle_k),"one":0})
	for q: Dictionary in fields:
		var h := 1.22 if spec.form in ["wall","raise"] else 0.37
		lit.append({"at":q.at+UP*h, "r":minf(radius_for(q.measure),float(q.r)+1.19), "one":q.single})
	if not jet.is_empty():
		lit.append({"at":jet.to-jet.dir*0.088,"r":radius_for(at_range(jet.from.distance_to(jet.to))),"one":0})
	return lit


func _read() -> void:
	var illuminated := {}
	var candidates := others()
	for q: Dictionary in _sources():
		var a: Vector3 = q.at
		var r := float(q.r)
		# A countered illusion gets the real, illuminated segment to a
		# lit body. Never send a sphere of solid-through-wall damage.
		for f: Fighter in candidates:
			if not eligible(f,int(q.one)) or illuminated.has(f.get_instance_id()):
				continue
			var at := skin_at(f,a)
			if a.distance_to(at)>r or not sees(a,at) or DuelWard.covers(f,a.direction_to(at)):
				continue
			var id := f.get_instance_id()
			illuminated[id] = f
			if not shown.has(id):
				Reveal.mark(self,f)
				note("exposed",id)
			preload("res://scripts/duel/pairs/pair_contacts.gd").light(self,a,at,f)
		for other: Node in home._alive():
			if other==self or other.retired or other.spec.subject not in ["illusion","shadow"] or not is_instance_valid(other.source) or not is_instance_valid(other.source.torso):
				continue
			var actor: Vector3 = other.source.torso.global_position
			if a.distance_to(actor)<=r and sees(a,actor):
				other.felt("light",a,r,0.0,a)
	for id: int in shown:
		if not illuminated.has(id) and is_instance_valid(shown[id]):
			Reveal.clear(self,shown[id])
	shown = illuminated


func upkeep(_dt: float) -> void:
	lanterns = lanterns.filter(func(q):return age<float(q.end))
	if age >= _look_due or (not shown.is_empty() and lanterns.is_empty() and fields.is_empty() and jet.is_empty() and coat<=0.0):
		_look_due = age+float(cfg.read_light_s)
		_read()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="shadow":
		return
	disperse(at,r)
	for q: Dictionary in lanterns.duplicate():
		if q.at.distance_to(at)<=r+0.33 and sees(at,q.at):
			lanterns.erase(q)
			note("darkened")
	_read()


func extra() -> bool:
	return not lanterns.is_empty() or not shown.is_empty()


func stop_all() -> void:
	for f: Variant in shown.values():
		if is_instance_valid(f):
			Reveal.clear(self,f)
	shown.clear()
	lanterns.clear()


func _star(out: Array,a: Vector3,k: float,x: Vector3,y: Vector3,u: float) -> void:
	var v := clampf(1.0-u,0.0,1.0)
	var s := 0.079*v
	var emit := clampf(1.23/k,0.38,1.53)
	out.append(VoxelShape.cube(a,s*(1.4+k*0.35),MILK,emit))
	for i in 8:
		var ang := TAU*i/8.0
		var ray := x*cos(ang)+y*sin(ang)
		for j: int in range(1+int(i%2==0)*2):
			var m := 0.073*(j+1)
			out.append(VoxelShape.cube(a+ray*m*k,s*(0.93-0.17*j),MILK if j==0 else AMBER,emit))
		out.append(VoxelShape.cube(a+ray*0.263*k,s*0.58,BLUE if i%2 else AMBER,0.87))


func _picture(_t: float,_v: float,lens: Dictionary) -> Array:
	var out := []
	_star(out,Vector3.ZERO,float(lens.k),Vector3.RIGHT,UP,0.0)
	return out


func details(out: Array) -> void:
	var side := flat_aim().cross(UP)
	for q: Dictionary in lanterns:
		var u := (age-float(q.born))/float(cfg.shine_s)
		_star(out,q.at,q.k,side,UP,smoothstep(0.61,1.0,u))
		var r := float(q.r)*(0.29 if quiet else 0.17+0.19*u)
		for i in 8:
			var radial := side.rotated(UP,TAU*i/8.0)
			var at: Vector3 = q.at + radial*r
			for j in 3:
				out.append(VoxelShape.cube(at+UP*(0.049*j)-radial*j*0.085,0.061*(1.0-0.94*u),AMBER if j==0 else MILK,0.91))
	for f: Variant in shown.values():
		if is_instance_valid(f) and is_instance_valid(f.torso):
			_star(out,f.torso.global_position+UP*(0.76+f.torso.half_ext.y),0.66,side,UP,0.18)
