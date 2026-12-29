extends "res://scripts/duel/pairs/fourfold.gd"
## Three booms one can dodge and a fourth, silent, physical strike.
## Sound is projected at the pictures. No picture can touch a Ward.
const Mint := Color("7afde1")
const Aqua := Color("44b9ed")
var hush := {}
var impaired := {}
var rattled := {}
var scattered := false
var peal_at := 0.0


func cue(_key: String,_at: Vector3) -> void:
	# Suppress inherited Hand and impact cues for the real path.
	pass


func _sing(at: Vector3,last: bool) -> void:
	if get_meta(&"rolled_receipt","")=="illusion+chaos":
		return
	if retired or opened or scattered or not at.is_finite():
		return
	var count := int(told.get("peals",0))
	if count>=int(cfg.voice_n):
		return
	home.play("splinter_burst" if last else "splinter_hum",at,cast_id+count)
	note("peals",count+1)
	note("report" if last else "decoy",at)


func _projection(last: bool) -> void:
	if spec.form in ["bolt","burst"] or opened or scattered:
		return
	var pos := _lamp()
	if not pos.is_finite() and not station_echo.is_empty():
		pos = station_echo[0].at+UP*0.47
	if not pos.is_finite():
		return
	for delta: Vector3 in offsets:
		_sing(pos+delta*(0.52 if spec.form=="nova" else 1.0),last)


func start() -> void:
	super()
	if spec.form not in ["bolt","burst"]:
		_projection(spec.form=="nova")
		peal_at = age+float(cfg.chime_s)


func travelling(p: SolidPieces.Piece) -> void:
	super(p)
	# Delay flight sounds until the decoys are spatially separate.
	for q: Dictionary in pictures:
		q["sounded"] = false


func _shatter(at: Vector3) -> void:
	if scattered or retired or rattled.size()>=int(cfg.shatter_n):
		return
	var r := float(cfg.shatter_m)
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or prop.broken or not prop.is_inside_tree() or prop.is_queued_for_deletion() or prop.kind not in ["glass","ice","crystal"] or prop.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(prop)
		var pt := at.clamp(box.position,box.end)
		if rattled.has(prop.get_instance_id()) or pt.distance_to(at)>r or box.size[box.size.min_axis_index()]>0.29:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK))
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=prop:
			continue
		rattled[prop.get_instance_id()] = true
		prop.burst_now(pt,flat_aim(),budget*0.058)
		note("brittle",pt)
		if rattled.size()>=int(cfg.shatter_n):
			return
	for other: Node in home._alive():
		if other==self or other.retired:
			continue
		for pt: Vector3 in other.ice_points():
			if not rattled.has(pt) and pt.distance_to(at)<r and sees(at,pt-at.direction_to(pt)*minf(0.16,pt.distance_to(at))):
				rattled[pt] = true
				other.shatter(pt,0.39)
				note("brittle",pt)
				if rattled.size()>=int(cfg.shatter_n):
					return


func stopped(hit: Dictionary) -> void:
	if hit.has("at"):
		_shatter(hit.at)


func deliver(f: Fighter,p: VoxelPart) -> void:
	if scattered or not _allowed(f) or not _live(p) or not last_real.has(f.get_instance_id()):
		return
	var id := f.get_instance_id()
	var at: Vector3 = last_real[id].at
	_shatter(at)
	if spec.form not in ["nova","bolt","burst"]:
		_projection(true)
	if impaired.has(id) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var silence := spec.form=="nova" and not f is Creature
	if silence and RuneTrap.has_status(f,"silenced"):
		return
	var span := Tuning.f("sound.nova_silence_s") if silence else float(cfg.daze_s)
	span *= Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)*clampf(spec.power,0.52,1.0)
	if span<0.04 or not RuneTrap.claim_control(f,span):
		return
	impaired[id] = true
	if silence:
		hush[id] = RuneTrap.clock()+span
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = hush[id]
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,span)
		note("staggered",id)


func _unsilence(id: int) -> void:
	var flags: Dictionary = RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==hush[id]:
		flags.erase("silenced")
	hush.erase(id)


func gust(at: Vector3,r: float) -> void:
	if retired or scattered:
		return
	for id: int in hush.keys():
		var f := instance_from_id(id) as Fighter
		if is_instance_valid(f) and is_instance_valid(brushes(f,at,r)) and sees(at,f.torso.global_position):
			_unsilence(id)
	if _crosses(at,at,_lamp(),r+0.43):
		scattered = true
		note("scattered",at)


func advance(dt: float) -> void:
	var old := pictures.duplicate()
	super(dt)
	for id: int in hush.keys():
		if RuneTrap.clock()>=float(hush[id]):
			_unsilence(id)
	if opened or scattered:
		return
	for q: Dictionary in old:
		if not pictures.has(q):
			_sing(q.at,true)
		elif not q.sounded and age>=float(cfg.delay_s):
			q.sounded = true
			_sing(q.at,false)
	if not station_echo.is_empty() or not ray.is_empty() or coat>0.0:
		if age>=peal_at:
			peal_at = age+float(cfg.chime_s)
			_projection(false)


func active() -> bool:
	return super() or not hush.is_empty()


func clear_objects() -> void:
	for id: int in hush.keys():
		_unsilence(id)
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var t := 0.0 if quiet else age
	out.append(VoxelShape.cube(a,scale_*0.138,Snowglass,0.89))
	for j in 3:
		for i in 13:
			var angle := TAU*i/13.0
			var r := scale_*(0.081+0.064*j+0.022*sin(angle*3.0+t*5.9))
			var at := a+side.rotated(d,angle)*r-d*j*0.086
			out.append(VoxelShape.cube(at,0.056*scale_,Mint if j!=1 else Aqua,1.11))
