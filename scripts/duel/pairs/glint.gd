extends "res://scripts/duel/pairs/razor.gd"
## The height of the physical contact matters. A low edge rakes shadows
## off the floor. A high edge may dazzle several viewers along one plane.
const Halo := preload("res://scripts/duel/pairs/glint_art.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var disks := []
var shadows := []
var eyes := {}
var _dim := false
var _lean := 0.0


func release_look() -> Dictionary:
	return {"chunks":[Halo.GOLD,Halo.ROSE], "sparks":[Halo.WHITE,Halo.BLUE], "light":Halo.GOLD, "n":14}


func _flash() -> Dictionary:
	return {"kind":"plaster","colors":[Halo.GOLD,Halo.ROSE],"emit":1.07,"fill":0.081,"climb_s":0.12,"burn_s":0.11,"linger_s":0.28}


func _impact_colors() -> Array: return [Halo.BLUE,Halo.GOLD,Halo.WHITE]
func _drawing() -> Callable: return Halo.flight


func busy() -> bool:
	return super() or not disks.is_empty() or not eyes.is_empty()


func imbue() -> void:
	lasting = true
	super()


func retire() -> void:
	coat = 0.0
	super()


func burst() -> void:
	for i in range(-1,2):
		var d := ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.burst_deg)) * i)
		var point := ev.lock_point + UP * float(cfg.step_m) * i
		if absf(i) > 0:
			d = ev.tip.direction_to(point).rotated(UP,deg_to_rad(float(cfg.burst_deg)) * i)
		_send(ev.tip,d,1.0/3.0,-PI/6.0)
	cue("release_blades",ev.tip)


func nova() -> void:
	super()
	var eye := Sight.point(source)
	if eye.is_finite():
		fan = eye
	_sheet_light(fan, UP)


func _hunt() -> void:
	var from := hunt + UP * float(cfg.rise_m)
	var nearest := float(cfg.hunt_m)
	var point := Vector3.INF
	for f: Fighter in others():
		var eye := Sight.point(f)
		if eye.is_finite() and eye.distance_to(from) < nearest and sees(from,eye):
			nearest = eye.distance_to(from)
			point = eye
	if point.is_finite():
		_send(from,from.direction_to(point),1.0,-PI/6.0,float(cfg.hunt_mps))
		cue("stone_whistle",from)
		note("hunted",point)
		hunt = Vector3.INF


func _prepare(h: HitEvent) -> void:
	if spec.form in ["wall","rune","raise","imbue"]:
		h.can_sever = false
		h.set_meta(&"bone_safe",true)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_dim = p.has_meta(&"blunted") or p.has_meta(&"smothered") or p.ward_hit
	_lean = turn
	super(p,hit,k,turn)
	_dim = false


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if not _dim and not retired and (not is_instance_valid(b) or not _props.has(b)):
		_project(at - way * 0.042,way,_lean)
	super(b,at,way,k,swept)


func _slice(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,turn := 0.0) -> void:
	if not is_instance_valid(f):
		return
	var before := left_for(f)
	if spec.form in ["wall","rune","nova"]:
		turn = -PI/6.0
	super(f,p,at,way,k,turn)
	if _dim or retired or left_for(f) >= before or spec.form == "nova":
		return
	if spec.form == "rune":
		_sheet_light(trap.at + UP * 0.078,UP)
	elif spec.form == "wall":
		_sheet_light(at,flat_aim())
	elif spec.form == "imbue" and Sight.point(f).distance_to(at) < 0.84:
		_sheet_light(Sight.point(f),UP)
	else:
		_project(at,way,turn)


func _project(at: Vector3,way: Vector3,turn: float) -> void:
	var normal := way.cross(Art.edge(way,turn)).normalized()
	if spec.form in ["burst","raise"]:
		normal = UP
	if normal.is_zero_approx():
		normal = UP
	_sheet_light(at,normal)


func _lowered(f: Fighter) -> bool:
	var below := -deg_to_rad(float(cfg.duck_deg))
	if f is Creature:
		return f.brain != null and f.brain.gaze_axis().y < sin(below)
	if is_instance_valid(duel) and f.slot >= 0 and f.slot < duel.inputs.size():
		var camera: Variant = duel.inputs[f.slot].cam
		return is_instance_valid(camera) and float(camera.pitch) < below
	return false


func _dark(a: Vector3,b: Vector3) -> bool:
	for shade_: Dictionary in shadows:
		var p := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(shade_.at,a,b)
		if p.distance_to(shade_.at) <= float(shade_.r):
			return true
	return false


func _sheet_light(at: Vector3,normal: Vector3) -> void:
	if _dark(at,at):
		note("snuffed",at)
		return
	var r := Tuning.f("combo.glint.radius_m")
	var tangent := normal.cross(UP)
	if tangent.length_squared() < 0.001:
		tangent = normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var rays := []
	for i in int(cfg.spokes):
		var d := tangent.rotated(normal,i * TAU / float(cfg.spokes))
		var end := at + d * r
		var q := PhysicsRayQueryParameters3D.create(at,end,MASK)
		var cover := get_world_3d().direct_space_state.intersect_ray(q)
		if not cover.is_empty():
			end = cover.position
		if _dark(at,end):
			rays.append(at)
			continue
		rays.append(end)
		Contacts.light(self,at,end)
		if preload("res://scripts/duel/pairs/ruby_socket.gd").redirect(self,at,end,1.0):
			continue
		if is_instance_valid(home.lab()) and home.lab().perception != null:
			home.lab().perception.reveal_at(at.lerp(end,0.74))
	disks.append({"at":at,"n":normal,"born":age,"rays":rays})
	note("plane",at)
	for f: Fighter in others():
		if blocked.has(f.get_instance_id()) or DuelDodge.passing(f):
			continue
		var eye := Sight.point(f)
		if not eye.is_finite() or DuelWard.covers(f, at.direction_to(eye)):
			continue
		var feet := leg(f)
		for aim: Vector3 in [eye, f.torso.global_position, feet.global_position if is_instance_valid(feet) else eye]:
			if at.distance_to(aim) > r or absf((aim-at).dot(normal)) > float(cfg.thickness_m) or _dark(at,aim) or not sees(at,aim):
				continue
			Reveal.mark(self,f)
			eyes[f] = age + float(cfg.mark_s)
			note("outline",f)
			if aim == eye and not _lowered(f):
				Flash.flash(self,at,r,float(cfg.flash_s),1.0,false,f)
			break


func shade(at: Vector3,r: float) -> void:
	shadows.append({"at":at,"r":r,"end":age + float(cfg.shade_s)})
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"smothered",true)
			note("snuffed",p.pos)
	for sheet: Dictionary in disks.duplicate():
		if at.distance_to(sheet.at) <= r:
			disks.erase(sheet)


func work(dt: float) -> void:
	super(dt)
	disks = disks.filter(func(s): return not retired and age < float(s.born)+float(cfg.disk_s))
	shadows = shadows.filter(func(s): return age < float(s.end))
	for f in eyes.keys():
		if retired or not is_instance_valid(f) or age >= float(eyes[f]):
			if is_instance_valid(f):
				Reveal.clear(self,f)
			eyes.erase(f)


func _exit_tree() -> void:
	for f in eyes.keys():
		if is_instance_valid(f):
			Reveal.clear(self,f)
	super()


func paint(out: Array) -> void:
	Halo.paint(self,out)


func glows() -> Array:
	if not disks.is_empty():
		return [{"at":disks.back().at,"c":Halo.GOLD,"e":1.27,"r":2.16}]
	return []
