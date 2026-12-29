extends "res://scripts/duel/pairs/mirage_wind.gd"
## Four visual paths. Only one can turn a banner, disperse fog, meet a
## Ward, touch skin or spend momentum. No path generates dust.
const Coat := preload("res://scripts/duel/pairs/mirage_coat.gd")
const Fixture := preload("res://scripts/duel/pairs/gust_fixture.gd")
var doubles := Coat.new()
var cloth := Fixture.new()
var paths := []
var chosen := 0
var sent := false
var next_air := 0.0
var delay := 0.0


static func approach(points: PackedVector2Array,box: Rect2) -> int:
	# Use the final broad movement inside the glyph. A separate
	# release flick outside the bounds never selects a direction.
	if points.is_empty() or box.size.length()<1.0:
		return 0
	var bounds := box.grow(1.15)
	var last := -1
	for i in range(points.size()-1,-1,-1):
		if bounds.has_point(points[i]):
			last = i
			break
	if last<0:
		return 0
	for i in range(last-1,-1,-1):
		if not bounds.has_point(points[i]):
			break
		var delta := points[last]-points[i]
		if delta.length()<0.26*maxf(box.size.x,box.size.y):
			continue
		if absf(delta.y)>absf(delta.x)*1.12:
			return 3 if delta.y<0.0 else 0
		return 1 if delta.x<0.0 else 2
	return 0


func start() -> void:
	if ev.stroke!=null and ev.result!=null and not ev.result.glyphs.is_empty():
		chosen = approach(ev.stroke.points,ev.result.glyphs.back().bbox)
	cloth.find(self)
	note("angle",chosen)
	super()


func _dir(index: int) -> Vector3:
	var angle := deg_to_rad(Tuning.f("combo.illusion_air.spread_deg"))
	match index:
		1:return flat_aim().rotated(UP,angle)
		2:return flat_aim().rotated(UP,-angle)
		3:return (flat_aim()*0.34-UP).normalized()
	return flat_aim()


func _cross(a: Vector3,b: Vector3) -> void:
	paths.clear()
	var width := minf(float(cfg.turn_m),a.distance_to(b)*0.47)
	for i in 4:
		var d := _dir(i)
		var bend := b-d*width
		var flight := a.distance_to(bend)/float(cfg.wind_mps)
		var path := {"a":a,"b":b,"bend":bend,"d":d,"start":age,"at":a,"turn":flight,"width":width,"real":i==chosen}
		paths.append(path)
		if i==chosen:
			delay = flight
	if not told.has("paths"):
		note("paths",paths.size())


func _cast(length: float) -> void:
	var far := clampf(ev.tip.distance_to(ev.lock_point),0.54,length)
	_cross(ev.tip,ev.tip+ev.aim_dir*far)
	cue("snow_wind",ev.tip)


func bolt() -> void:
	_cast(float(cfg.far_m))


func burst() -> void:
	_cast(float(cfg.fan_m))


func nova() -> void:
	super()
	_cross(ev.tip,feet_point()+UP*0.89)


func wall() -> void:
	super()
	if not posts.is_empty():
		_cross(ev.tip,posts[posts.size()/2]+UP*0.95)


func rune() -> void:
	super()
	if not trap.is_empty():
		_cross(ev.tip,trap.at+UP*0.63)


func raise() -> void:
	super()
	if mouth.is_finite():
		_cross(ev.tip,mouth+UP*0.83)


func imbue() -> void:
	super()
	doubles.begin(self)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return doubles.view(self,f,origin)


func unlace() -> void:
	doubles.stop(self)


func _air(a: Vector3,b: Vector3,r: float,d: Vector3) -> void:
	if not a.is_finite() or not b.is_finite() or not sees(a,b):
		return
	cloth.blow(self,a,b,r,d)
	var n := clampi(ceili(a.distance_to(b)/maxf(0.45,r)),1,21)
	for other: Node in home._alive():
		if other==self or other.retired:
			continue
		for i: int in n:
			other.gust(a.lerp(b,float(i+1)/n),r)
	note("moving_air",d)


func _approach() -> void:
	if paths.is_empty() or sent or retired:
		return
	var q: Dictionary = paths[chosen]
	var u := clampf((age-float(q.start))/maxf(0.001,delay),0.0,1.0)
	var now: Vector3 = q.a.lerp(q.bend,u)
	if not sees(q.a,now):
		sent = true
		note("stone",now)
		return
	if age>=next_air:
		var previous: Vector3 = q.get("last",q.a)
		_air(previous,now,0.47,previous.direction_to(now))
		q["last"] = now
		next_air = age+0.048
	if u<1.0:
		return
	sent = true
	var width := float(cfg.fan_m)*0.34 if spec.form=="burst" else float(cfg.rail_m)
	wind(q.bend,q.d,float(q.width)+0.88,width,0.0,float(cfg.spread_s))
	note("turned",q.bend)


func _stream(dt: float) -> void:
	if held<0.0:
		if spec.form=="beam":
			paths.clear()
			steady.clear()
		return
	var ray := stream(dt)
	if ray.is_empty():
		steady.clear()
		paths.clear()
		return
	_cross(ray.from,ray.to)
	var p: Dictionary = paths[chosen]
	if not sees(p.a,p.bend):
		steady.clear()
		return
	var length := reach(p.bend,p.d,float(p.width)+0.42)
	steady = {"from":p.bend,"dir":p.d,"seen":{},"r":beam_wide(),"ring":false,"half":0.0,"tail":0.0,"k":cfg.beam_share,
		"far":length,"head":length,"serial":0}
	if age>=_next:
		_next = age+float(cfg.beat_s)
		_meet(steady)
		_air(p.a,p.bend,0.47,(p.a as Vector3).direction_to(p.bend))
		_air(p.bend,p.bend+p.d*length,beam_wide(),p.d)


func contact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,context := {}) -> bool:
	if spec.form in ["wall","nova","rune","raise","imbue"]:
		d = _dir(chosen)
	if not valid_foe(f) or not is_instance_valid(p) or p.fighter!=f:
		return false
	if spec.form=="bolt" and DuelWard.covers(f,ev.aim_dir) and warded(f,ev.aim_dir,at,"illusion"):
		return false
	if not super(f,p,at,d,k,context):
		return false
	if spec.form not in ["bolt","burst","beam"]:
		_air(at-d*0.41,at,0.56,d)
	return true


func lane_effect(q: Dictionary,_dt: float) -> void:
	if q.ring or age<float(q.next):
		return
	q.next = age+0.053
	var a: Vector3 = q.from+q.dir*q.tail
	var b: Vector3 = q.from+q.dir*q.head
	_air(a,b,float(q.r),q.dir)


func plume(_dt: float) -> void:
	doubles.track(self)
	cloth.release(self)
	if spec.form in ["bolt","burst"]:
		_approach()
	for q: Dictionary in paths:
		var span := age-float(q.start)
		var u := clampf(span/maxf(0.001,float(q.turn)),0.0,1.0)
		var v := clampf((span-float(q.turn))*float(cfg.wind_mps)/maxf(0.05,float(q.width)),0.0,1.0)
		q.at = q.a.lerp(q.bend,u) if u<1.0 else q.bend.lerp(q.b,v)
	if not paths.is_empty() and spec.form!="beam" and age>delay+float(cfg.tell_s) and posts.is_empty() and trap.is_empty() and not mouth.is_finite():
		paths.clear()


func reveal(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in paths:
		if lit(a,b,q.at,r+0.27) or lit(a,b,q.bend,r+0.23):
			revealed = true
	for skin: Node3D in doubles.images:
		if skin.visible and lit(a,b,skin.global_position,r+0.62):
			revealed = true
	if revealed:
		unlace()
		note("revealed")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="earth" and not paths.is_empty() and not sent and spec.form in ["bolt","burst"] and lit(at,at,paths[chosen].at,r+0.26):
		sent = true
		note("blocked",at)
	super(school,at,r,energy,from)


func linger() -> bool:
	return not paths.is_empty() or not cloth.held.is_empty()


func retire() -> void:
	paths.clear()
	cloth.release(self,true)
	super()


func _exit_tree() -> void:
	cloth.release(self,true)
	super()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for q: Dictionary in paths:
		if revealed and not q.real:
			continue
		var ink := MINT if revealed else LILAC.lerp(MINT,0.58)
		if spec.form=="beam":
			for j in 7:
				Ink.line(out,q.a.lerp(q.bend,j/7.0),q.a.lerp(q.bend,(j+1)/7.0),0.093,ink,1.02)
			Ink.line(out,q.bend,q.b,0.121,ink)
			coil(out,q.b,q.d,0.22,ink)
		elif spec.form in ["wall","raise","rune","nova"]:
			var radius := 0.48 if spec.form=="rune" else 0.92
			coil(out,q.bend,UP,radius,ink)
			Ink.line(out,q.bend,q.b,0.071,ink)
		else:
			coil(out,q.at,q.d,0.24,ink)
	for skin: Node3D in doubles.images:
		if skin.visible:
			coil(out,skin.global_position+UP*0.21,UP,0.58,MINT)
	for row: Dictionary in cloth.held.values():
		if row.fire and is_instance_valid(row.item):
			var a: Vector3 = row.item.global_position
			Ink.line(out,a,a+row.d*0.29+UP*0.123,0.133,Color("fa882e"))
			Ink.line(out,a,a+row.d*0.19+UP*0.082,0.083,Color("ffe691"))
