extends "res://scripts/duel/pairs/tone_face.gd"
## The actual aperture at contact selects the note. A small note can
## crack a limb's rime, a low note a wall. The intervals do not overlap.
var hush := {}
var next_hum := 0.0


func fits(item: float, scale_: float) -> bool:
	return absf(item-scale_)<=Tuning.f("combo.resonance_size.band")


func _toll(at: Vector3, k: float) -> void:
	ring_note(at,k)
	brittle(at,float(cfg.shatter_m),k)
	if not fits(1.93,k):
		return
	var lab: Node=home.lab()
	if not is_instance_valid(lab) or not is_instance_valid(lab.kiln):
		return
	var floor_at := ground(at)
	if not floor_at.is_finite() or absf(floor_at.y-at.y)>float(cfg.shatter_m):
		return
	var layer: Dictionary=lab.kiln.surface(floor_at)
	if not layer.is_empty() and layer.kind=="glass":
		lab.kiln._remove(layer.cast,"shattered")
		note("glaze",floor_at)


# The frozen-limb listener inspects the event before the body reply.
# Only the mark is set here. Hush and stagger wait for its receipt.
func _watch_section(h: HitEvent, f: Fighter, p: VoxelPart, cells: int, data: Dictionary) -> void:
	h.set_meta(&"off_pitch", not fits(0.66, float(data.k)))
	super(h, f, p, cells, data)


func rider(f: Fighter, _p: VoxelPart, face: Vector3, _d: Vector3, k: float) -> void:
	_toll(face,k)
	var nova_ := spec.form=="nova"
	var seconds := control(f,float(cfg.hush_s if nova_ else cfg.limp_s)*clampf(spec.power*Tuning.f("combo.payload_share"),0.51,1.0))
	if seconds<=0.0:
		return
	f.stagger=maxf(f.stagger,minf(seconds,float(cfg.limp_s)))
	note("staggered",f.get_instance_id())
	if not nova_:
		return
	var until := RuneTrap.clock()+seconds
	var id := f.get_instance_id()
	if not RuneTrap._status.has(id):
		RuneTrap._status[id]={}
	var row: Dictionary=RuneTrap._status[id]
	if float(row.get("silenced",0.0))>=until:
		return
	row.silenced=until
	var entry := {"f":f,"until":until,"end":age+seconds}
	if f is Creature:
		var monster := f as Creature
		entry["old"]=monster.memory.get("silenced_until",-1.0)
		entry["quiet"]=maxf(float(entry.old),monster.age+seconds)
		monster.memory.silenced_until=entry.quiet
	hush[id]=entry
	note("hush",id)


func _resume(id: int) -> void:
	var q: Dictionary=hush[id]
	hush.erase(id)
	var row: Dictionary=RuneTrap._status.get(id,{})
	if row.get("silenced",-1.0)==q.until:
		row.erase("silenced")
	if is_instance_valid(q.f) and q.f is Creature and q.f.memory.get("silenced_until",-1.0)==q.quiet:
		q.f.memory.silenced_until=q.old
	note("resumed",id)


func on_surface(hit: Dictionary, k: float) -> void:
	_toll(hit.at+hit.normal*0.06,k)


func _stage(q: Dictionary) -> void:
	super(q)
	if spec.form=="rune":
		q.measure=at_range(ev.tip.distance_to(q.at))
		q.r=q.peak
		q.radius=q.r


func _sweep(q: Dictionary) -> void:
	# A near Rune stays high-pitched when it springs. Waiting for the
	# regular growing-field threshold would leave that rune unarmed.
	if spec.form!="rune":
		super(q)
		return
	for f: Fighter in others():
		if not eligible(f) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := brushes(f,q.at+UP*0.38,float(q.r)+0.88) if f is Creature else leg(f)
		if is_instance_valid(p) and sees(q.at+UP*0.11,p.global_position):
			level=q.measure
			_impact(f,p,p.global_position,flat_aim(),float(q.k),false)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["rune","imbue"]:
		_toll(q.at+UP*0.19,q.measure)
	else:
		update_site(q,0.0)


func update_site(q: Dictionary, _dt: float) -> void:
	if spec.form in ["rune","imbue"]:
		return
	var band := floori(float(q.measure)*2.0)
	if q.seen.has(band):
		return
	q.seen[band]=true
	_toll(q.at+UP*0.32,q.measure)


func upkeep(_dt: float) -> void:
	for id: int in hush.keys():
		var q: Dictionary=hush[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive:
			_resume(id)
	if age<next_hum:
		return
	next_hum=age+0.147
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			ring_note(p.pos,float(p.get_meta(&"waxing_lens").k))
			return
	if not jet.is_empty():
		var u := clampf(held/float(cfg.ring_s),0.0,1.0)
		var a: Vector3=jet.from.lerp(jet.to,u)
		ring_note(a,at_range(jet.from.distance_to(a)))
	elif coat>0.0:
		ring_note(source.torso.global_position,mantle_k)


func gust(at: Vector3, r: float) -> void:
	super(at,r)
	for id: int in hush.keys():
		var f: Variant=hush[id].f
		if is_instance_valid(f) and is_instance_valid(f.torso) and f.torso.global_position.distance_to(at)<=r+0.78:
			_resume(id)


func stop_all() -> void:
	for id: int in hush.keys():
		_resume(id)


func extra() -> bool:
	return not hush.is_empty()


## The wall is a rack of resonant glass. A fine high note leaves tall,
## narrow tines, while a heavy low note opens into a broad bell.
func paint(out: Array) -> void:
	if spec.form != "wall":
		super(out)
		return
	var forward := flat_aim()
	var side := forward.cross(UP)
	var t := 0.0 if quiet else age
	var index := 0
	for q: Dictionary in marks + fields:
		var at: Vector3 = q.at + UP*0.08
		var k := float(q.get("measure",ratio(float(cfg.arm_s) if not reverse else 0.0)))
		var scale_ := clampf(k*0.48,0.18,0.92)
		var span := 0.18 + scale_*0.27
		var height := 2.07 - 0.64*scale_ + 0.29*sin(index*1.48)
		var swing := side*(0.042*sin(t*6.1+index*1.27))
		var neck := at + UP*0.64
		Nib.line(out,at,neck,0.112,AZURE,0.74)
		for sign_: float in [-1.0,1.0]:
			var across := side*sign_*span
			var tine := neck + across + UP*0.31
			var tip := at + across + UP*height + swing
			Nib.line(out,neck,tine,0.088,AZURE,0.86)
			Nib.line(out,tine,tip,0.098,RIM,0.99)
			out.append(VoxelShape.cube(tip,0.147,DOT,1.22))
			var toe := at + forward*float(q.r)*sign_
			Nib.line(out,at,toe,0.093,AZURE,0.45)
			out.append(VoxelShape.cube(toe,0.104,RIM,0.84))
		_bell(out,at+UP*(height-0.18)+swing,k*1.24,t)
		index += 1
	for pop: Dictionary in pops:
		_bell(out,pop.at,maxf(0.11,1.82-(age-float(pop.born))*3.44),t)
	details(out)


func details(out: Array) -> void:
	for q: Dictionary in hush.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var at: Vector3=q.f.torso.global_position+UP*0.92
		for side in [-1.0,1.0]:
			var v: Vector3=flat_aim().cross(UP)*side*0.16
			Nib.line(out,at+v+UP*0.119,at-v-UP*0.119,0.061,RIM,1.11)
