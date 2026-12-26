extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire + Telekinesis. A tug on the hem ends with a snag of the opponent's
## own robe flying back. Wet cloth holds, bare flesh has nothing to tear off.
const Patch := preload("res://scripts/duel/pairs/fire_grasp_cloth.gd")
const Art := preload("res://scripts/duel/pairs/fire_grasp_art.gd")
var catches: Array[Dictionary] = []
var rags: Array[Dictionary] = []
var stakes: Array[Vector3] = []
var sweeps: Array[Dictionary] = []
var _beam := {}


func release_look() -> Dictionary:
	return {"chunks":[Art.PURPLE,Art.RED,Art.ORANGE],"sparks":[Art.EDGE,Art.GOLD],"light":Art.ORANGE,"n":15}


func busy() -> bool:
	return not (catches.is_empty() and rags.is_empty() and stakes.is_empty() and sweeps.is_empty())


func bolt() -> void:
	throw_body("fire",budget*float(cfg.ball_k),_meet,Art.ball)
	cue("coal_out",ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	splash(hit.at,hit.get("normal",UP),14,2.8,0.069,Art.FIRE,0.84)
	if p.ward_hit:
		note("ward")
	elif hit.body:
		_catch(hit.fighter,hit.part,hit.at,hit.get("dir",ev.aim_dir),"hem")
	else:
		var foot := ground(hit.at)
		if foot.is_finite():
			home.scar.mark(foot,0.38,"char")


func beam() -> void:
	super()
	cue("fire_in",ev.tip)


func burst() -> void:
	_sweep(deg_to_rad(float(cfg.burst_deg)),float(cfg.burst_m))


func nova() -> void:
	_sweep(PI,float(cfg.nova_m))


func _sweep(half: float, far: float) -> void:
	var origin := source.torso.global_position
	var forward := flat_aim()
	sweeps.append({"origin":origin,"way":forward,"half":half,"far":far})
	cue("fire_wave",origin)
	for f: Fighter in others():
		for at: Vector3 in meets_at(f,origin,forward,far):
			var way := origin.direction_to(at)
			if origin.distance_to(at) > far or way.slide(UP).normalized().dot(forward) < cos(half)-0.001 or not sees(origin,at):
				continue
			_catch(f,brushes(f,at,0.45) if f is Creature else f.torso,at,way,"hem")
			break


func wall() -> void:
	lasting = true
	stakes.assign(row(int(cfg.wall_n),spec.radius_m*float(cfg.wall_k)))
	if not stakes.is_empty():
		cue("fire_in",stakes[stakes.size()/2])


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lasting = true
		stakes.append(foot)
		cue("fire_in",foot)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot,spec.radius_m)
		cue("brand_rack",foot)


func imbue() -> void:
	set_coat(_retort)
	cue("coal_out",source.torso.global_position)


func _retort(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	for f: Fighter in others():
		if f.slot != h.caster_id:
			continue
		var at := skin_at(f,part.global_position)
		if not sees(part.global_position,at):
			continue
		coat = 0.0
		note("shed",age)
		_catch(f,brushes(f,at,0.45) if f is Creature else f.torso,at,part.global_position.direction_to(at),"sleeve")
		break


## A single hit and at most a single control claim, even if an arm passes
## through several hands or stays in a beam. No second grasp on a torn robe.
func _catch(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, kind: String) -> void:
	if retired or not home.can_hit(f) or friend(f) or not is_instance_valid(p) or not is_instance_valid(source) or not source.alive:
		return
	if struck.has(f.get_instance_id()) or DuelDodge.passing(f) or warded(f,way,at,"fire"):
		return
	var patch := Patch.new()
	patch.take(f,p,at,source.torso.global_position,kind)
	var power := float(cfg.hit_k)*budget
	eats(blow(f,p,at,way,power,"fire","burn",0.0 if patch.wet else float(cfg.heat)),float(cfg.bite_m))
	note("struck",f)
	var grab := patch.point()
	var g := hold(f,grab,float(cfg.grip_s),{"limbs":[patch.part],"slow":float(cfg.slow),"colors":[Art.PURPLE,Art.EDGE,Art.ORANGE],
		"strands":1,"turns":1.3,"width_m":0.045,"emit":0.5})
	var back := (source.torso.global_position-f.torso.global_position).slide(UP).normalized()
	var pull := back if g != null else way
	# The grip already has its own continuous pull. Convert the initial tug
	# to the intended speed before push_only applies its point-hit gain.
	# A knockdown from another blow or a dodge can still break the grip.
	var tug := float(cfg.recoil_mps)
	if g != null and not f is Creature:
		tug /= maxf(1.0,Tuning.f("knockback.gain_hit"))
	pay_off(f,pull+UP*0.07,tug,{"kind":"smoulder" if patch.wet else "flame","climb_s":0.24,"top":0.63,"burn_s":0.69,"linger_s":2.0},"fire")
	cue("fire_in",grab)
	if g == null:
		return
	catches.append({"grip":g,"patch":patch,"at":grab,"t":0.0})
	note("held",f)
	if patch.cloth == null:
		note("bare")
	elif patch.wet:
		note("wet")
	else:
		ClothLayer.ignite(f,patch.part,grab,float(cfg.heat))
		note(kind,patch.part)


func _pull(c: Dictionary, dt: float) -> void:
	var g: Grip = c.grip
	var patch: Patch = c.patch
	if not is_instance_valid(g) or g.done:
		catches.erase(c)
		return
	var f := g.f
	if retired or not is_instance_valid(source) or not source.alive or not home.can_hit(f) or not patch.intact() or (spec.form == "beam" and held < 0.0):
		_free(c,"gone")
		return
	c.t += dt
	c.at = patch.point()
	var way := (source.torso.global_position-f.torso.global_position).slide(UP)
	if not sees(c.at,source.torso.global_position):
		_free(c,"cover")
		return
	if patch.cloth != null and not patch.wet:
		if patch.cloth.wet_of(patch.cell) >= Tuning.f("cloth.wet_stop"):
			_quench(c)
		elif float(c.t) >= float(cfg.tear_s) or patch.cloth.opened(patch.cell):
			_rip(c)
			return
	if way.length() > float(cfg.let_go_m):
		var speed := minf(float(cfg.drag_mps),float(home.room.limits().dv_mps))
		if not carry(f,way.normalized()*speed,float(cfg.drag_mps2),dt):
			_free(c,"cover")
			return
		if not told.has("reeled"):
			note("reeled",f)


func _free(c: Dictionary, why: String) -> void:
	var g: Grip = c.grip
	if is_instance_valid(g) and not g.done:
		g.release(why)
	catches.erase(c)
	if why in ["cut","arcane","cover"]:
		splash(c.at,UP,12,2.2,0.064,[Art.PURPLE,Art.EDGE],0.7)
		cue("vine_snap",c.at)
		note(why)


func _rip(c: Dictionary) -> void:
	var patch: Patch = c.patch
	var g: Grip = c.grip
	var removed := patch.tear(g.f,float(cfg.patch_m))
	if removed == 0 and not patch.cloth.opened(patch.cell):
		_free(c,"gone")
		return
	note("torn",removed)
	var to := feet_point()
	if to.is_finite():
		var distance := to.distance_to(c.at)
		rags.append({"from":c.at,"at":c.at,"to":to,"dyed":patch.dyed,"time":maxf(0.38,distance/float(cfg.return_mps)),"t":0.0,"landed":false})
	_free(c,"torn")
	splash(c.at,UP,10,1.9,0.047,[patch.dyed,Art.ORANGE],0.66)
	cue("vine_snap",c.at)


## Commit the landing point on release. The caster can clear it, cover
## stops it, and only the fire on the floor can set another robe alight.
func _rag(r: Dictionary, dt: float) -> void:
	r.t += dt
	if not r.landed:
		var u := clampf(float(r.t)/float(r.time),0.0,1.0)
		var next := (r.from as Vector3).lerp(r.to,u)+UP*(2.7*u*(1.0-u)+0.085)
		if sees(r.at,next):
			r.at = next
			if u < 1.0:
				return
		var foot := ground(r.at)
		if not foot.is_finite():
			rags.erase(r)
			return
		r.at = foot+UP*0.06
		r.landed = true
		r.t = 0.0
		home.scar.mark(foot,float(cfg.rag_r_m),"char")
		home.scar.smoke(r.at,0.32,float(cfg.rag_s))
		note("returned",foot)
		cue("fire_in",foot)
	if float(r.t) > float(cfg.rag_s) or retired:
		rags.erase(r)
		return
	if float(r.t) < 0.18 or r.get("caught",false) or not is_instance_valid(source) or not home.can_hit(source) or source.in_air():
		return
	if flat_gap(source,r.at) < float(cfg.rag_r_m) and sees(r.at,source.torso.global_position):
		var hem := Patch.new()
		hem.take(source,source.torso,source.torso.global_position,r.at,"hem")
		if hem.cloth != null and not hem.wet and ClothLayer.ignite(source,hem.part,hem.point(),float(cfg.heat)):
			note("backfire",source)
		r.caught = true


func _reach(foot: Vector3) -> void:
	var r := float(cfg.post_m if spec.form == "raise" else cfg.snag_m)
	var top := foot+UP*float(cfg.height_m)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		var dest := skin_at(f,foot+UP)
		var joint := Geometry3D.get_closest_point_to_segment(dest,foot,top)
		var way := joint.direction_to(dest)
		if joint.distance_to(dest) <= r and sees(joint,dest):
			_catch(f,brushes(f,dest,0.45) if f is Creature else f.torso,dest,way if way.length() > 0.01 else flat_aim(),"sleeve" if spec.form == "wall" else "hem")


func work(dt: float) -> void:
	if retired:
		stakes.clear()
		coat = 0.0
		held = -1.0
		rags.clear()
	if age > 0.42:
		sweeps.clear()
	_beam = stream(dt)
	if not _beam.is_empty():
		var hit: Dictionary = _beam.hit
		var f: Fighter = hit.get("fighter")
		if f != null and not hit.get("ward",false):
			_catch(f,hit.part,_beam.to,_beam.dir,"hem")
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var p := leg(f)
			if p != null and sees(trap.at+UP*0.12,p.global_position):
				_catch(f,p,p.global_position,UP,"boot")
			trap = {}
	if age >= spec.duration_s:
		stakes.clear()
	if age > 0.18:
		for foot: Vector3 in stakes:
			_reach(foot)
	for c: Dictionary in catches.duplicate():
		_pull(c,dt)
	for r: Dictionary in rags.duplicate():
		_rag(r,dt)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for foot: Vector3 in stakes:
		if near_flat(foot,at,float(cfg.post_m if spec.form == "raise" else cfg.snag_m)):
			return foot
	return Vector3.INF


func _quench(c: Dictionary) -> void:
	var patch: Patch = c.patch
	patch.wet = true
	ClothLayer.douse(patch.part)
	splash(c.at,UP,14,2.0,0.08,[Color("a9bad8"),Color("8a8fa1")],0.18)
	cue("steam_hiss",c.at)
	note("wet")


func water(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r+p.radius and not p.has_meta(&"deflected"):
			p.set_meta(&"deflected",true)
			p.vel = p.vel.rotated(UP,0.95)*0.74+UP*1.2
			splash(p.pos,UP,13,2.7,0.076,[Art.ORANGE,Color("93c5e9")],0.52)
			note("deflected")
	for c: Dictionary in catches:
		var patch: Patch = c.patch
		if patch.cloth != null and not patch.wet and at.distance_to(c.at) <= r+0.32:
			_quench(c)
	for rag: Dictionary in rags.duplicate():
		if at.distance_to(rag.at) <= r+0.33:
			rags.erase(rag)
			cue("steam_hiss",rag.at)
			splash(rag.at,UP,15,2.0,0.078,[Color("b9cce2")],0.4)
			note("doused")
	for foot: Vector3 in stakes.duplicate():
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,foot,foot+UP*float(cfg.height_m))) < r+0.2:
			stakes.erase(foot)
			cue("steam_hiss",foot)
			splash(foot,UP,13,2.7,0.095,[Color("acc9dd")],0.3)
			note("doused")


func arcane(at: Vector3, r: float) -> void:
	for c: Dictionary in catches.duplicate():
		if at.distance_to(c.at) <= r+0.32:
			_free(c,"arcane")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for c: Dictionary in catches.duplicate():
		var p: Vector3 = c.at
		var near := Geometry3D.get_closest_point_to_segment(p,a,b) if a != b else a
		if near.distance_to(p) <= r+0.25:
			_free(c,"cut")


func paint(out: Array) -> void:
	Art.paint(self,out,_beam)


func glows() -> Array:
	var out := []
	for c: Dictionary in catches:
		out.append({"at":c.at,"c":Art.PURPLE,"e":0.96,"r":1.45})
	for r: Dictionary in rags:
		out.append({"at":r.at,"c":Art.ORANGE,"e":0.90,"r":1.2})
	if not stakes.is_empty():
		out.append({"at":stakes[stakes.size()/2]+UP,"c":Art.ORANGE,"e":1.45,"r":3.2})
	return out
