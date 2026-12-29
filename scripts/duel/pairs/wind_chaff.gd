extends "res://scripts/duel/pairs/mirage_wind.gd"
## A real pressure wave, then a silent screen of travelling images.
## Remember the source's previous spell once so the follow-up can hide.
var previous := "air"
var tint := MINT
var streamers := []
var fired := false
var volley_at := 0.0


func start() -> void:
	for pen: Caster in home.room.hands():
		if not is_instance_valid(pen) or not is_instance_valid(pen.wizard) or pen.wizard.f!=source:
			continue
		for i in range(pen.events.size()-1,-1,-1):
			var event: CastEvent = pen.events[i]
			if event==ev or event.spec==spec or event.spec==null or event.spec.backfire or event.spec.power<=0.0 or event.spec.subject=="":
				continue
			previous = event.spec.subject
			tint = Color(Grammar.school(previous).color)
			break
	note("copy",previous)
	super()


func _open(a: Vector3,d: Vector3,length: float,all_dirs: bool) -> void:
	if revealed:
		return
	streamers.clear()
	var n := Tuning.i("combo.air_illusion.fakes")
	var turn := TAU*float(cast_id%37)/37.0
	for i: int in n:
		var angle := TAU*i/n+turn
		var dir := d.rotated(UP,angle) if all_dirs else d
		var offset := side*cos(angle)+UP*sin(angle)
		var width := float(cfg.coil_m)*0.5 if all_dirs else float(cfg.coil_m)
		var base := a+offset*width
		if spec.form=="wall":
			base = a+side*(i*2.0/(n-1)-1.0)*float(cfg.wall_m)+UP*(0.29*sin(angle))
		var far := reach(base,dir,length)
		if far<0.31:
			continue
		streamers.append({"a":base,"at":base,"d":dir,"offset":offset,"angle":angle,"far":far,"phase":float(i)/n,"end":age+Tuning.f("combo.air_illusion.s")})
	volley_at = age
	note("silent",streamers.size())


func lane_effect(q: Dictionary,_dt: float) -> void:
	if fire_once(q):
		var length := float(q.far)
		if spec.form=="beam":
			length = minf(length,float(cfg.beam_m))
		_open(q.from,q.dir,length,q.ring)


func fire_once(q: Dictionary) -> bool:
	if revealed or fired or float(q.k)<=0.0:
		return false
	fired = true
	return true


func spring_images(a: Vector3) -> void:
	if not fired:
		fired = true
		_open(a+UP*0.67,flat_aim(),float(cfg.ring_m),true)


func plume(_dt: float) -> void:
	if revealed:
		return
	if not fired and coat>0.0 and source.torso.linear_velocity.slide(UP).length()>0.91:
		fired = true
		_open(source.torso.global_position,-flat_aim(),float(cfg.fan_m),false)
	if not fired and not posts.is_empty() and age>=float(cfg.arm_s):
		var a: Vector3 = posts[posts.size()/2]+UP*0.94
		for f: Fighter in others():
			if not valid_foe(f):
				continue
			var d := a.direction_to(f.torso.global_position)
			if d.dot(flat_aim())>0.0 and sees(a,f.torso.global_position):
				fired = true
				_open(a,d,float(cfg.far_m),false)
				break
	for q: Dictionary in streamers.duplicate():
		if age>=float(q.end):
			streamers.erase(q)
			continue
		var d: Vector3 = q.d
		var a: Vector3 = q.a
		var length := float(q.far)
		if not steady.is_empty():
			d = steady.dir
			a = steady.from+q.offset*float(cfg.coil_m)
			length = minf(length,float(steady.far))
		elif coat>0.0:
			a = source.torso.global_position+q.offset*0.32
		if length<0.075:
			continue
		var u := fposmod(float(q.phase)+(age-volley_at)*float(cfg.chaff_mps)/length,1.0)
		q.at = a+d*length*u+q.offset*(0.094*sin(PI*u+float(q.angle)))
		q.d = d


func reveal(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in streamers:
		if lit(a,b,q.at,r+0.26) or lit(a,b,q.a,r+0.28):
			revealed = true
			streamers.clear()
			note("dispersed")
			return


func linger() -> bool:
	return not streamers.is_empty()


func retire() -> void:
	streamers.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for sign_: float in [-1.0,1.0]:
			var a := source.torso.global_position+side*sign_*0.43
			coil(out,a+UP*0.28,UP,0.226,tint if not revealed else MINT)
	for q: Dictionary in streamers:
		var a: Vector3 = q.at
		var d: Vector3 = q.d
		var x := d.cross(UP).normalized()
		var t := float(q.angle)+(0.0 if quiet else age*7.41)
		var wing := x*cos(t)+UP*sin(t)
		match previous:
			"earth","metal","gravity","size":
				out.append(VoxelShape.cube(a,0.219,tint,0.33))
				out.append(VoxelShape.cube(a+wing*0.102,0.131,LILAC,0.33))
			"ice","blades","lightning","arcane":
				Ink.line(out,a+d*0.19,a-d*0.27,0.092,tint)
				Ink.line(out,a+d*0.19,a-d*0.11+wing*0.116,0.064,LILAC)
				Ink.line(out,a+d*0.19,a-d*0.11-wing*0.116,0.064,WHITE)
			"nature","beasts","life","necromancy","animation":
				for sign_: float in [-1.0,1.0]:
					Ink.line(out,a,a+wing*sign_*0.202-d*0.139,0.093,tint)
				out.append(VoxelShape.cube(a,0.133,WHITE,0.6))
			_:
				out.append(VoxelShape.cube(a,0.159,tint,1.01))
				Ink.line(out,a+wing*0.083,a-d*0.16,0.089,LILAC)
		Ink.line(out,a,a-d*0.38,0.056,tint)
