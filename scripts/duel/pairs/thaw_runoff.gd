extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Fire. An orange-tipped needle melts where it entered. Gravity,
## never a radius query, decides which joints and coat panels get wet.
const Water := preload("res://scripts/duel/pairs/thaw_water.gd")
const Art := preload("res://scripts/duel/pairs/thaw_runoff_art.gd")
var flows := []
var panes := []
var jet := {}
var rain := Vector3.INF
var _next := 0.0
var _cooled := 0.0
var _spilled := {}


func release_look() -> Dictionary:
	return {"chunks":[Art.BLUE,Art.GLASS],"sparks":[Art.WHITE,Art.TIP],"light":Art.GLASS,"n":12}


# Do not apply the ordinary Ice touch to a whole radius. The needle
# carries its water into a single wound and never freezes the floor.
func meets() -> bool: return false


func busy() -> bool: return not flows.is_empty() or not panes.is_empty() or rain.is_finite()


func bolt() -> void:
	_launch(ev.tip,ev.aim_dir,1.0)
	cue("shard_out",ev.tip)


func burst() -> void:
	for i in range(-1,2):
		_launch(ev.tip,ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))),1.0/3.0)
	cue("shard_out",ev.tip)


func _launch(at: Vector3, dir: Vector3, k: float) -> void:
	var look := {"hot":false,"bare":false}
	var p := throw_body("ice",budget*k,_meet.bind(k,look),Art.needle.bind(k,look),at,dir,by_size("speed_mps"))
	if p != null:
		p.kind = "stab"
		p.hits = 1
		p.set_meta(&"slush",look)


func _meet(p: SolidPieces.Piece, hit: Dictionary, k: float, look: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var f: Fighter = hit.get("fighter")
	if f == null:
		splash(at,hit.get("normal",UP),14,2.9,0.057,[Art.BLUE,Art.GLASS,Art.WHITE],0.13,1.0)
		cue("ice_crack",at)
		Water.pour(self,at,float(cfg.pool_m))
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(b,at,"water")
		return
	if not home.can_hit(f) or f == source:
		return
	if look.bare:
		if not warded(f,hit.dir,at,"water"):
			_drain(f,hit.part,at,-hit.dir,false)
			note("warm_only")
	else:
		_stab(f,hit.part,at,hit.dir,k,not look.get("cool",false))


func _stab(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, hot: bool) -> void:
	var burn := hot and _cooled <= age
	var power := float(cfg.stab_k)+(float(cfg.scald_k) if burn else 0.0)
	var h := Water.hit(self,f,p,at,way,k*power,"stab")
	if h == null:
		return
	h.set_meta(&"depth_k",by_size("depth"))
	h.set_meta(&"bone_safe",true)
	if burn:
		eats(h,float(cfg.lip_m)*sqrt(k))
		note("scalded",h.momentum())
	note("stabbed",p.part_name)
	_drain(f,p,h.point,h.normal,burn)


func _shower(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, hot: bool) -> void:
	var burn := hot and _cooled <= age
	var h := Water.hit(self,f,p,at,way,k*(float(cfg.spray_k) if burn else float(cfg.cold_k)),"burn" if burn else "blunt")
	if h == null:
		return
	h.set_meta(&"bone_safe",true)
	_drain(f,p,h.point,h.normal,burn)


func _drain(f: Fighter, p: VoxelPart, at: Vector3, normal: Vector3, hot: bool) -> void:
	if not Water.live(p):
		return
	var down := []
	var low := at.y
	# Snapshot eligibility at the impact. A subsequent crouch, head bob
	# or the recoil lifting a shoulder cannot redirect the stream upward.
	for q: VoxelPart in f.parts:
		if not Water.live(q) or q == p or q.global_position.y > at.y:
			continue
		var below := at.y-q.global_position.y
		down.append({"p":q,"due":sqrt(2.0*below/float(cfg.gravity))})
		low = minf(low,q.global_position.y)
	Water.wash(self,f,p,at,float(cfg.wet))
	var n := normal.normalized() if normal.length_squared() > 0.0001 else -flat_aim()
	var duration := maxf(0.1,sqrt(2.0*(at.y-low+0.11)/float(cfg.gravity)))
	var s := {"on":Lodged.new(f,p,at,n),"f":f,"p":p,"local":p.to_local(at),"down":down,
		"hot":hot,"travel":duration,"t":0.0,"end":duration+float(cfg.fade_s),"y":at.y}
	flows.append(s)
	splash(at,n,9,1.48,0.047,[Art.TIP,Art.WHITE] if hot else [Art.GLASS,Art.WHITE],0.39,1.0)
	cue("steam_hiss" if hot else "mud_splat",at)
	note("draining",at)


func _flow(s: Dictionary, dt: float) -> void:
	var f: Fighter = s.f
	s.t += dt
	if not is_instance_valid(f) or not f.alive or not Water.live(s.p) or float(s.t) >= float(s.end):
		flows.erase(s)
		return
	for q: Dictionary in s.down:
		if float(s.t) >= float(q.due) and not q.has("passed"):
			q.passed = true
			if Water.live(q.p):
				Water.wash(self,f,q.p,q.p.global_position,float(cfg.wet))
				note("passed",q.p.part_name)
	if float(s.t) >= float(s.travel) and not _spilled.has(f):
		_spilled[f] = true
		Water.pour(self,f.torso.global_position,float(cfg.pool_m))


func wall() -> void:
	lasting = true
	var width := spec.radius_m*float(cfg.wall_k)
	var count := int(cfg.wall_n)
	# Ice teeth and low spillways. The same height drives the solid and
	# the visible ice, so a shot over a spillway really does clear it.
	var centre := spot_ahead()
	var spacing := width*2.0/maxi(1,count-1)
	var side := flat_aim().cross(UP)
	for foot: Vector3 in row(count,width):
		var tooth := absi(roundi((foot-centre).dot(side)/maxf(spacing,0.01))) % 2 == 0
		var height := float(cfg.wall_h) * (1.0 if tooth else float(cfg.spill_k))
		_panel(foot,spacing,height,false)
	cue("ice_grow",ev.lock_point)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lasting = true
		_panel(foot,float(cfg.pillar_m),float(cfg.pillar_h),true)
		cue("ice_grow",foot)


func _panel(at: Vector3, width: float, h: float, pillar: bool) -> void:
	panes.append({"at":at,"width":width,"h":h,"height":0.0,"pillar":pillar,"body":null,"hot":true,"next":0.0})


func _solid(s: Dictionary) -> void:
	if s.body != null:
		return
	for f: Fighter in others()+[source]:
		if is_instance_valid(f) and flat_gap(f,s.at) < float(s.width)*0.72+0.45:
			return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	add_child(body)
	s.body = body
	s.shape = shape.shape


func _break(s: Dictionary) -> void:
	if is_instance_valid(s.body):
		s.body.collision_layer = 0
		s.body.queue_free()
	panes.erase(s)


func _sweat(s: Dictionary) -> void:
	var at: Vector3 = s.at
	var u := clampf(age/float(cfg.rise_s),0.0,1.0)
	var life := minf(spec.duration_s,float(cfg.melt_s)) if s.pillar else spec.duration_s
	var loss := clampf((age-float(cfg.rise_s))/maxf(0.25,life-float(cfg.rise_s)),0.0,1.0)
	s.height = float(s.h)*u*(1.0-loss if s.pillar else 1.0-loss*0.38)
	if retired or age >= life:
		_break(s)
		return
	if u < 1.0:
		return
	if age >= float(s.next):
		s.next = age+0.1
		_solid(s)
		if is_instance_valid(s.body):
			var h := maxf(0.08,float(s.height))
			s.shape.size = Vector3(float(s.width),h,float(s.width) if s.pillar else 0.19)
			s.body.global_transform = Transform3D(Basis(flat_aim().cross(UP),UP,-flat_aim()),at+UP*h*0.5)
		if not s.has("pool"):
			s.pool = true
			Water.pour(self,at+flat_aim()*(0.54 if s.pillar else 0.18)+UP*0.12,float(cfg.pool_m))
	var reach := float(cfg.pillar_r if s.pillar else cfg.wall_r)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or flat_gap(f,at) > reach:
			continue
		var pos := f.torso.global_position
		var d := (pos-at).slide(UP).normalized()
		if d.length_squared() < 0.01:
			d = flat_aim()
		var a := at+UP*minf(1.5,float(s.height))
		if s.pillar:
			a += d*(float(s.width)*0.71+0.05)
		else:
			a += flat_aim()*(0.14 if d.dot(flat_aim()) >= 0.0 else -0.14)
		var p := brushes(f,a,reach) if f is Creature else f.torso
		if p == null or absf(pos.y-at.y) > float(s.height)+0.5:
			continue
		var target := skin_at(f,a)
		if target.is_finite() and sees(a,target):
			_shower(f,p,target,d-UP*0.22,0.97,s.hot)


func nova() -> void:
	rain = source.torso.global_position+UP*0.25
	_drain(source,source.torso,rain,-flat_aim(),false)
	cue("steam_hiss",rain)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a,spec.radius_m)
		cue("ice_grow",a)


func imbue() -> void:
	_drain(source,source.torso,source.torso.global_position+UP*0.24,-flat_aim(),false)
	set_coat(_collar)


func _collar(h: HitEvent, _p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(source):
		return
	coat = 0.0
	note("burst_coat")
	_drain(source,source.torso,source.torso.global_position+UP*0.24,-h.velocity.normalized(),false)


func _trap(f: Fighter, at: Vector3) -> void:
	var p := leg(f)
	if not f is Creature and is_instance_valid(p):
		var thigh: VoxelPart = f.by_name.get("thigh"+String(p.part_name).right(1))
		if Water.live(thigh):
			p = thigh
	if not Water.live(p) or not sees(at+UP*0.14,p.global_position):
		return
	var way := (p.global_position-at).normalized()
	var pos := skin_at(f,at) if f is Creature else p.global_position
	_stab(f,p,pos,way,1.0,true)


func work(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"slush"):
			var look: Dictionary = p.get_meta(&"slush")
			if not look.get("cool",false) and not look.bare and not look.hot:
				var end := p.pos+p.vel.normalized()*float(cfg.flare_m)
				var ray := PhysicsRayQueryParameters3D.create(p.pos,end,MASK | VoxelPart.LAYER_BODY)
				look.hot = not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	for s: Dictionary in flows.duplicate():
		_flow(s,dt)
	for s: Dictionary in panes.duplicate():
		_sweat(s)
	jet = stream(dt)
	if not jet.is_empty() and age >= _next:
		_next = age+float(cfg.beat_s)
		if jet.hit.get("fighter") != null:
			_shower(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,float(cfg.beat_k),true)
	if rain.is_finite():
		for q: Array in near(rain,spec.radius_m*minf(1.0,age/float(cfg.rain_s))):
			var f: Fighter = q[0]
			if not struck.has(f.get_instance_id()):
				var pos := skin_at(f,rain)
				_shower(f,q[2],pos,rain.direction_to(pos),1.0,true)
		if age >= float(cfg.rain_s):
			rain = Vector3.INF
	var f := sprung()
	if f != null:
		_trap(f,trap.at)
		trap.clear()


func _cool(at: Vector3, r: float, fire: bool) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"slush") and p.pos.distance_to(at) <= r+p.radius and sees(at,p.pos):
			var look: Dictionary = p.get_meta(&"slush")
			look.cool = true
			look.hot = false
			if fire:
				look.bare = true
				p.vel *= 0.78
			note("melted" if fire else "cooled")
	for s: Dictionary in panes.duplicate():
		if (s.at as Vector3).distance_to(at) <= r+float(s.width)*0.7:
			if fire:
				_break(s)
			else:
				s.hot = false
	if not fire and not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at) <= r:
		_cooled = age+float(cfg.cool_s)


func water(at: Vector3, r: float) -> void: _cool(at,r,false)
func cold(_at: Vector3, _r: float) -> void: pass
func flame(at: Vector3, r: float) -> void: _cool(at,r,true)


func hazard(at: Vector3) -> Vector3:
	for s: Dictionary in panes:
		if near_flat(at,s.at,float(cfg.pillar_r if s.pillar else cfg.wall_r)):
			return s.at
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	return Vector3.INF


func paint(out: Array) -> void: Art.paint(self,out)


func glows() -> Array:
	var out := []
	for s: Dictionary in flows:
		if s.hot and s.t < 0.31 and s.on.holds():
			out.append({"at":s.on.at(),"c":Art.TIP,"r":0.88,"e":1.3})
	for s: Dictionary in panes:
		if s.hot and out.size() < 3:
			out.append({"at":s.at+UP*s.height,"c":Art.TIP,"r":1.46,"e":1.4})
	return out
