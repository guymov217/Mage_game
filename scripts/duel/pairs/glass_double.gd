extends "res://scripts/duel/pairs/mirror_force.gd"
## Every visible copy in one cast shares one glass skin. Copying an
## ally never wounds them. The real body is the only damage recipient.
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
var echoes := {}
var shell_hp := 0.0
var screen: SolidPieces
var exposed := false
var beam_start := -1.0


func start() -> void:
	shell_hp = Tuning.f("combo.arcane_illusion.shell_hp")
	super()


func _present(f: Fighter,at: Vector3) -> bool:
	if retired or exposed or shell_hp<=0.0 or not is_instance_valid(f) or echoes.has(f.get_instance_id()):
		return false
	var image := Echo.new()
	if not Echo.offer(self,f,at,float(cfg.copy_s)*Tuning.f("combo.payload_share"),image,true):
		image.free()
		return false
	if not is_instance_valid(screen):
		screen = court.solid
		screen.blade_walls.append(self)
	note("shell",at)
	return true


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Echo.draw_aim(self,f,origin)


func help(f: Fighter) -> bool:
	return _present(f,f.torso.global_position)


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if spec.form in ["raise","imbue"] or not is_instance_valid(f.torso):
		return
	if spec.form=="nova" and not echoes.is_empty():
		return
	_present(f,f.torso.global_position)


func stations(at: Vector3) -> void:
	super(at)
	for q: Array in near(at,float(cfg.nova_m)):
		if not q[0] is Creature and friend(q[0]):
			help(q[0])


func raise() -> void:
	super()
	if not sites.is_empty():
		var at: Vector3 = sites[0].at+UP*clampf(source.torso.global_position.y-feet_point().y,0.63,1.36)
		if sees(ev.tip,at):
			_present(source,at)


func answer(h: HitEvent,p: VoxelPart) -> void:
	super(h,p)
	_present(source,source.torso.global_position)


func sustain(f: Fighter,dt: float) -> void:
	if not echoes.has(f.get_instance_id()) or f.state!="stand" or Knockback.guarded(f):
		return
	if beam_start<0.0:
		beam_start = age
	if age-beam_start<float(cfg.drag_s) and carry(f,flat_aim()*float(cfg.drag_mps),10.6,dt):
		note("drawn_away",f.get_instance_id())


func _detach() -> void:
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
	screen = null


func _release_all() -> void:
	_detach()
	for q: Dictionary in echoes.values():
		Echo.strip(self,q)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or shell_hp<=0.0 or not home.live() or not is_instance_valid(source) or not source.alive:
		return {}
	if p.ward_hit or p.state!=SolidPieces.FLY or motion.is_zero_approx() or p.form=="" and p.cast==0:
		return {}
	if p.cast==cast_id and p.caster==source:
		return {}
	var best := {}
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			continue
		var half := Vector3(0.376,0.774,0.376)+Vector3.ONE*p.radius
		var box := AABB(q.at-half,half*2.0)
		# A copied ally can still cast out of the shell.
		if box.has_point(p.pos):
			continue
		var a: Variant = box.intersects_segment(p.pos,p.pos+motion)
		if a==null or not sees(a,q.at):
			continue
		var t := p.pos.distance_to(a)/maxf(0.0001,motion.length())
		if t<float(best.get("fraction",INF)):
			best = {"curtain":self,"fraction":t,"at":a,"copy_id":q.id}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or shell_hp<=0.0 or p.state!=SolidPieces.FLY or not echoes.has(cut.copy_id) or not Echo.live(self,echoes[cut.copy_id]):
		return false
	shell_hp = 0.0
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	note("swallowed" if p.school=="space" else "blocked_shot",p.cast)
	cue("prism_ray",cut.at)
	cue("prism_split",cut.at)
	splash(cut.at,UP,21,3.92,0.069,[Snowglass,Violetglass,PrismWindow],1.18)
	_release_all()
	return true


func cancel_at(at: Vector3,r: float,school: String) -> void:
	if school!="space":
		return
	if is_instance_valid(source) and coat>0.0 and brushes(source,at,r)!=null:
		coat = 0.0
	for q: Dictionary in echoes.values():
		if at.distance_to(q.at)<=r+0.59 and sees(at,q.at):
			note("swallowed",at)
			shell_hp = 0.0
			_release_all()
			break


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in echoes.values():
		var pt := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if skin==q.f or pt.distance_to(q.at)<width+0.68 and sees(pt,q.at):
			Echo.strip(self,q)
			note("revealed",q.id)
	if echoes.is_empty() and told.has("revealed"):
		exposed = true
		_detach()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if school=="light":
		lit_segment(at,at,r,null)


func advance(dt: float) -> void:
	super(dt)
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			Echo.strip(self,q)
			continue
		q.image.track(float(q.end)-age)
	if echoes.is_empty():
		_detach()


func active() -> bool:
	return super() or not echoes.is_empty()


func clear_objects() -> void:
	_release_all()
	super()


func picture(out: Array,t: float) -> void:
	var side := flat_aim().cross(UP)
	for q: Dictionary in echoes.values():
		var a: Vector3 = q.at
		# Tall window facets wrap the copied pose, their white seam
		# only closes at the crown. No zone ellipse under the feet.
		for i in 6:
			var d := side.rotated(UP,i*TAU/6.0)
			var low := a+d*0.31-UP*0.74
			var shoulder := a+d*0.443+UP*0.24
			var peak := a+d*0.13+UP*0.78
			Etch.line(out,low,shoulder,0.038,Violetglass,0.79)
			Etch.line(out,shoulder,peak,0.033,Snowglass,1.08)
			Etch.line(out,shoulder,a+d.rotated(UP,PI/3.0)*0.32-UP*0.31,0.031,PrismWindow,0.59)
			var bead := low.lerp(shoulder,fposmod(0.67*t+i/6.0,1.0))
			out.append(VoxelShape.cube(bead,0.056,Snowglass,1.36))
