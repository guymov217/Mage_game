extends "res://scripts/duel/pairs/pair_forms.gd"
## Water + Telekinesis. Only the ankles, one shared fall and slide.
## A grip tied to an upright limb would release the instant he topples.
const Lane := preload("res://scripts/duel/pairs/undertow_lane.gd")
const Art := preload("res://scripts/duel/pairs/undertow_art.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")


class Ankles extends Node:
	var f: Fighter
	var done := false
	var why := ""
	func release(reason: String) -> void:
		done = true
		why = reason


var lane: Lane
var slides: Array[Dictionary] = []
var gates: Array[Vector3] = []
var jets: Array[Dictionary] = []
var post := Vector3.INF
var _beam := {}
var _trail := Vector3.INF
var _tide_reply := {}
var _spray := 0.0
var _cast_from := Vector3.ZERO


func start() -> void:
	lane = Lane.new(self)
	_cast_from = feet_point()
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.BLUE,Art.INK,Art.VIOLET],"sparks":[Art.CREST,Art.FOAM],"light":Art.BLUE,"n":15}


func busy() -> bool:
	return not _tide_reply.is_empty() or not slides.is_empty() or not lane.cells.is_empty() or not gates.is_empty() or post.is_finite() or not jets.is_empty()


## Shared with UniquePairs.soaked. Only test our own cells here.
func wet_at(at: Vector3) -> bool:
	return lane != null and not retired and lane.has(at)


func _pour(foot: Vector3, to: Vector3, radius: float) -> void:
	lane.stroke(foot,to,radius,float(cfg.water_s))


func _jet(foot: Vector3, to: Vector3) -> void:
	_pour(foot,to,float(cfg.lane_m))
	if foot.is_finite() and to.is_finite():
		jets.append({"from":foot,"to":to,"t":0.0})


func bolt() -> void:
	throw_body("water",budget*float(cfg.ball_k),_meet,Art.ball)
	cue("bubble_out",ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	_land(hit.at,f,hit.get("dir",ev.aim_dir))


## Splash down at the point of impact, then run back along the jet path.
## A shot at the floor can catch a heel, never through a closed wall.
func _land(at: Vector3, f: Fighter, way: Vector3) -> void:
	var foot := ground(at)
	if not foot.is_finite():
		return
	var to := foot+(_cast_from-foot).slide(UP).limit_length(float(cfg.stream_m))
	_jet(foot,to)
	splash(foot,UP,15,2.65,0.079,Art.SPRAY,0.4,0.75)
	if f != null:
		_seize(f,to,way,float(cfg.max_m),true)
		return
	for other: Fighter in others():
		if flat_gap(other,foot) < float(cfg.lane_m) and _seize(other,to,way,float(cfg.max_m)):
			break


func beam() -> void:
	super()
	cue("rain_blown",ev.tip)


func _pour_beam() -> void:
	var foot := ground(_beam.to)
	if not foot.is_finite() or _beam.hit.get("ward",false):
		return
	var to := feet_point()
	var length := minf(float(cfg.stream_m),float(cfg.slide_mps)*held+1.15)
	_pour(foot,foot+(to-foot).slide(UP).limit_length(length),float(cfg.lane_m))
	var f: Fighter = _beam.hit.get("fighter")
	if f != null:
		_seize(f,to,_beam.dir,float(cfg.max_m),true)


func burst() -> void:
	for i in 5:
		var way := flat_aim().rotated(UP,deg_to_rad(float(cfg.fan_deg))*(i-2)*0.5)
		_jet(_cast_from+way*0.68,_cast_from+way*float(cfg.fan_m))
	for f: Fighter in others():
		var way := (skin_at(f,_cast_from)-_cast_from).slide(UP)
		if way.normalized().dot(flat_aim()) > 0.62:
			_seize(f,_cast_from,way.normalized(),float(cfg.max_m))
	cue("rain_blown",ev.tip)


func nova() -> void:
	var r := float(cfg.nova_m)
	for i in 16:
		var a := flat_aim().rotated(UP,TAU*i/16.0)
		var foot := ground(_cast_from+a*(r-0.7)+UP*0.16)
		if foot.is_finite() and sees(_cast_from+UP*0.35,foot+UP*0.35):
			# Thin streams swirl inward. A ring left the centre entirely
			# dry and could exhaust the floor budget partway round.
			var end := _cast_from+a.rotated(UP,0.68)*0.45
			_pour(foot,end,Lane.CELL)
			jets.append({"from":foot,"to":end,"t":0.0})
	for f: Fighter in others():
		if _wet(f):
			var foot := ground(skin_at(f,_cast_from))
			if foot.is_finite() and foot.distance_to(_cast_from) <= r+0.1:
				_jet(foot,_cast_from)
				_seize(f,_cast_from,_cast_from.direction_to(foot),float(cfg.max_m))
	cue("bubble_out",source.torso.global_position)


func wall() -> void:
	for foot: Vector3 in row(9,spec.radius_m*float(cfg.wall_k)):
		gates.append(foot)
		_pour(foot,foot-flat_aim()*float(cfg.wall_drag_m),float(cfg.trip_m))
	if not gates.is_empty():
		cue("rain_fall",gates[gates.size()/2])


func raise() -> void:
	post = spot_ahead()
	if post.is_finite():
		_pour(post,post,float(cfg.lane_m))
		cue("rain_fall",post)


func _post() -> void:
	var nearest: Fighter
	var best := float(cfg.post_m)
	var foot := Vector3.INF
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or friend(f):
			continue
		var target := ground(skin_at(f,post+UP))
		if target.is_finite() and post.distance_to(target) < best and sees(post+UP*0.4,target+UP*0.4):
			best = post.distance_to(target)
			foot = target
			nearest = f
	if nearest != null:
		_jet(post,foot)
		_seize(nearest,post,post.direction_to(foot),float(cfg.max_m))


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot,minf(float(cfg.rune_m),spec.radius_m))
		_pour(foot,foot,float(trap.r)+0.24)
		cue("rain_fall",foot)


func imbue() -> void:
	_trail = _cast_from
	_pour(_trail,_trail,float(cfg.lane_m))
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		if retired or not is_instance_valid(source):
			return
		# Plain Undertow spends its coat only on a grip. A Tide Dice
		# return spends one draw on the exact attacker after the queue.
		var at := feet_point()
		if get_meta(&"rolled_receipt","")=="water+chaos":
			coat = 0.0
			_tide_reply = coat_hit(h,at)
		_pour(at,at,float(cfg.lane_m))
		splash(at,UP,12,2.1,0.088,Art.SPRAY,0.2,0.7)
		note("shed",age))
	cue("rain_fall",_cast_from)


## Escape an actual hostile grasp. Do not reset the shared control clock,
## clear other debuffs, or spend the mantle on a friendly rescue.
func _escape() -> void:
	var foot := feet_point()
	if foot.distance_to(_trail) > 0.20:
		_pour(foot,_trail if foot.distance_to(_trail) < 1.2 else foot,0.46)
		_trail = foot
	if not _wet(source):
		return
	var slipped := false
	for g: Node in get_tree().get_nodes_in_group("pair_grips"):
		if g.f == source and not g.done:
			var p: Node = g.get_parent()
			if p != null and p.has_method("friend") and not p.friend(source):
				g.release("slipped")
				slipped = true
	var spells := court.get_node_or_null("DuelSpells")
	if spells != null:
		for mix in spells.get_children():
			if mix is Mix and is_instance_valid(mix.source) and mix.source != source and not SpellHits.teammate(mix.source.slot,source):
				for g: Dictionary in mix.grips:
					if g.f == source and float(g.end) > mix.age:
						g.end = mix.age-0.01
						slipped = true
	if slipped:
		coat = 0.0
		splash(foot,UP,22,3.5,0.09,Art.SPRAY,0.52,0.9)
		note("escaped")
		cue("bubble_pop",foot)


## A fresh jet can join an older puddle, but walking onto dry ground or
## leaving both soles in the air releases the pull immediately.
func _wet(f: Fighter) -> bool:
	if f.in_air() or f.jump_t > 0.0 or f.has_meta(IceFloor.ON):
		return false
	if not lane.under(f).is_empty():
		return true
	for p: Vector3 in RuneTrap.feet_of(f):
		if not lane.blocked.has(Zone.key_of(p)) and home.soaked(p):
			return true
	return false


func _seize(f: Fighter, to: Vector3, way: Vector3, limit: float, direct := false) -> bool:
	if not home.can_hit(f) or friend(f) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return false
	var p := leg(f)
	if p == null or (not direct and not _wet(f)):
		return false
	var at := p.global_position-UP*p.half_ext.y*0.45
	if not direct and not sees(to+UP*0.3,at):
		return false
	var pull := (to-f.torso.global_position).slide(UP)
	var dir := pull.normalized() if pull.length() > 0.06 else -flat_aim()
	var incoming := way.normalized() if way.length() > 0.01 else -dir
	if warded(f,incoming,at,"water"):
		return false
	eats(blow(f,p,at,incoming,budget*float(cfg.hit_k),"water","blunt"),float(cfg.bite_m))
	note("struck",f)
	var caught: bool = f.state == "stand" and _wet(f) and not Knockback.guarded(f) and RuneTrap.claim_control(f,float(cfg.max_s))
	pay_off(f,dir if caught else incoming.slide(UP).normalized(),float(cfg.recoil_mps),{"kind":"plaster","colors":Art.SPRAY,
		"fill":0.19,"size":0.056,"climb_s":0.21,"burn_s":0.3,"linger_s":1.75,"top":0.64},"water")
	if not caught:
		return true
	var legs := RuneTrap.shins_of(f)
	if f is Creature:
		f.stagger = maxf(f.stagger,float(cfg.prone_s)*float(home.room.dazes(f)))
	else:
		f.fall(float(cfg.prone_s))
		if f.state != "down":
			return true
		for shin: VoxelPart in legs:
			if not shin.freeze:
				shin.apply_central_impulse(dir*shin.mass*float(cfg.ankle_mps))
				ClothLayer.soak(f,shin,shin.global_position,0.56)
	var hook := Ankles.new()
	hook.f = f
	add_child(hook)
	hook.add_to_group("pair_grips")
	slides.append({"f":f,"grip":hook,"to":to,"from":f.torso.global_position,"dir":dir,"limit":limit,"t":0.0,"worn":false})
	note("ankles",f)
	cue("hand_close",at)
	return true


func _end(s: Dictionary, why: String) -> void:
	var hook: Ankles = s.grip
	if not hook.done:
		hook.release(why)
	hook.queue_free()
	slides.erase(s)
	note("freed",why)
	if is_instance_valid(s.f) and is_instance_valid(s.f.torso):
		var at: Vector3 = s.f.torso.global_position
		var foot := ground(at)
		if foot.is_finite():
			splash(foot,UP,23,2.8,0.084,Art.SPRAY,0.58,0.86)
			cue("bubble_pop",foot)


func _tow(s: Dictionary, dt: float) -> void:
	var f: Fighter = s.f
	var hook: Ankles = s.grip
	if hook.done or retired or not home.can_hit(f) or not is_instance_valid(source) or not source.alive:
		_end(s,hook.why if hook.done else "gone")
		return
	s.t += dt
	if not _wet(f) or DuelDodge.passing(f):
		_end(s,"dry")
		return
	var at := f.torso.global_position
	var d := ((s.to as Vector3)-at).slide(UP)
	var gone := (at-(s.from as Vector3)).slide(UP).length()
	var stop := 0.17 if spec.form in ["rune","wall","raise"] else float(cfg.stop_m)
	if d.length() <= stop or d.dot(s.dir) <= 0.0 or gone >= float(s.limit) or s.t >= float(cfg.max_s) or spec.form == "beam" and held < 0.0:
		_end(s,"end")
		return
	var way := d.normalized()
	var next := ground(at+way*0.52)
	if not next.is_finite() or absf(next.y-f.ground_level) > 0.42 or not thing_ahead(f,way,0.54).is_empty():
		_end(s,"edge")
		return
	var speed := minf(float(cfg.slide_mps),float(home.room.limits().dv_mps))
	if not carry(f,way*speed,float(cfg.push_mps2),dt):
		_end(s,"cover")
		return
	if not told.has("sliding"):
		note("sliding",f)
	if gone > 0.33 and not s.worn and not f is Creature and ClothLayer.on():
		s.worn = true
		var robe := ClothLayer.surface(f.torso)
		if robe != null:
			var edge := f.torso.to_local(at-UP*f.torso.half_ext.z)
			var i := robe.lay.nearest(edge,0.26)
			if i >= 0:
				ClothLayer.current._op(f,robe,"wear",{"c":robe.lay.pos[i],"r":0.12,"k":0.21})
				note("scraped")


func _answer_tide() -> void:
	var reply := _tide_reply
	_tide_reply = {}
	if retired or not is_instance_valid(source) or not source.alive:
		return
	var from := source.torso.global_position
	var to := feet_point()
	if not to.is_finite():
		return
	for found: Array in near(from,float(cfg.max_m)):
		var f: Fighter = found[0]
		if not coat_from(f,reply) or _allied_summon(f) or friend(f) or DuelDodge.passing(f):
			continue
		var p := leg(f)
		if not is_instance_valid(p) or not sees(from,p.global_position):
			return
		var foot := ground(p.global_position)
		if not foot.is_finite() or not sees(to+UP*0.3,foot+UP*0.3):
			return
		_jet(foot,to)
		_seize(f,to,from.direction_to(p.global_position),float(cfg.max_m),true)
		return


func work(dt: float) -> void:
	lane.step(dt)
	if not _tide_reply.is_empty():
		_answer_tide()
	if retired:
		gates.clear()
		post = Vector3.INF
		trap = {}
		coat = 0.0
		held = -1.0
		lane.cells.clear()
	for j: Dictionary in jets.duplicate():
		j.t += dt
		if float(j.t) > 0.42:
			jets.erase(j)
	_beam = stream(dt)
	_spray -= dt
	if _spray <= 0.0:
		_spray = 0.085
		if not _beam.is_empty():
			_pour_beam()
		if age >= spec.duration_s:
			post = Vector3.INF
			gates.clear()
		if post.is_finite():
			_post()
		if coat > 0.0:
			_escape()
		for f: Fighter in others() if not gates.is_empty() else []:
			for foot: Vector3 in gates:
				if flat_gap(f,foot) <= float(cfg.trip_m):
					_seize(f,foot-flat_aim()*float(cfg.wall_drag_m),flat_aim(),float(cfg.wall_drag_m))
					break
	if not trap.is_empty():
		var f := sprung()
		if f != null and _wet(f):
			_seize(f,trap.at,flat_aim(),float(cfg.rune_m))
			trap = {}
	for s: Dictionary in slides.duplicate():
		_tow(s,dt)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for foot: Vector3 in gates:
		if near_flat(foot,at,float(cfg.trip_m)) and lane.has(foot):
			return foot
	return post if post.is_finite() and near_flat(post,at,float(cfg.post_m)) else Vector3.INF


func _interrupt(at: Vector3, r: float, freeze: bool) -> void:
	if freeze and ice == null:
		make_ice(float(cfg.ice_s))
	var n := lane.interrupt(at,r+0.15,float(cfg.ice_s) if freeze else float(cfg.water_s),ice if freeze else null)
	if n == 0:
		return
	note("frozen" if freeze else "dried",n)
	cue("ice_grow" if freeze else "steam_hiss",at)
	splash(at,UP,10,2.1,0.11,[Art.FOAM,Art.CREST],0.3,0.7)
	for s: Dictionary in slides.duplicate():
		if not _wet(s.f):
			_end(s,"ice" if freeze else "dry")


func cold(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r+p.radius and not p.has_meta(&"deflected"):
			p.set_meta(&"deflected",true)
			p.vel = p.vel.rotated(UP,1.1)*0.70
			splash(p.pos,UP,13,2.7,0.076,Art.SPRAY,0.52,0.8)
			note("deflected")
	_interrupt(at,r,true)


func flame(at: Vector3, r: float) -> void:
	melt(at,r)
	_interrupt(at,r,false)


func arcane(at: Vector3, r: float) -> void:
	for s: Dictionary in slides.duplicate():
		if is_instance_valid(s.f) and flat_gap(s.f,at) <= r+0.45:
			_end(s,"arcane")


func paint(out: Array) -> void:
	if lane != null:
		Art.paint(self,out,_beam)


func glows() -> Array:
	if post.is_finite() and wet_at(post):
		return [{"at":post+UP,"c":Art.CREST,"e":1.14,"r":3.6}]
	if not slides.is_empty() and is_instance_valid(slides[0].f):
		return [{"at":slides[0].f.torso.global_position,"c":Art.BLUE,"e":1.0,"r":2.6}]
	return []
