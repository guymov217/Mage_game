extends "res://scripts/duel/pairs/scar_dart.gd"
## A dart's splash is a momentary pull, never newly minted blood.
## The ledger supplies any extra centres regardless of their donor.
const Bank := preload("res://scripts/duel/pairs/blood_ledger.gd")
const PLUM := Color("723191")
const HOT := Color("ff6580")
var bank: Node
var dimples := []
var spent := {}
var well_haul := {}
var scraps := {}
var read_at := 0.0


func start() -> void:
	bank = Bank.ensure(home)
	super()


func release_look() -> Dictionary:
	return {"chunks":[INK[1],PLUM,HOT],"sparks":[PLUM,HOT],"light":PLUM,"n":13}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 14:
		var spin := TAU*i/7.0+(0.0 if calm else 8.0*t)
		var p := Vector3(cos(spin)*0.18,sin(spin)*0.18,i*0.049-0.3)
		out.append(VoxelShape.cube(p,0.082,PLUM if i%3 else HOT,0.95))
	return out


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	var floor_hit: bool = not retired and p.caster==source and not p.has_meta(&"catcher_hold") and hit.get("first",false) and not hit.get("curtain",false) and not p.ward_hit and not hit.get("ward",false) and hit.get("fighter")==null
	super(p,hit)
	if floor_hit:
		_wake(hit.at+hit.normal*0.05)


func spray(dt: float) -> void:
	var beat_ready := age>=beat_at
	super(dt)
	if beat_ready and not jet.is_empty() and jet.hit.get("fighter")==null and not jet.hit.is_empty() and not jet.hit.get("ward",false):
		_wake(jet.to)


func nova() -> void:
	super()
	_wake(source.torso.global_position,false)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if eligible(f) and is_instance_valid(p) and p.fighter==f and not p.missing and not p.severed:
		_wake(source.torso.global_position if spec.form=="imbue" else at)


func _wake(at: Vector3,own := true) -> void:
	if retired or not is_instance_valid(bank):
		return
	var splash_at := ground(at)
	if not splash_at.is_finite() or not sees(at,splash_at+UP*0.13):
		return
	if own:
		_sink(splash_at,{},true)
	var radius := Tuning.f("combo.blood_gravity.radius_m")
	for q: Dictionary in bank.pool_marks:
		if float(q.v)<=0.00001 or float(q.end)<=bank.age or q.at.distance_to(splash_at)>radius:
			continue
		if sees(splash_at+UP*0.13,q.at+UP*0.1):
			_sink(q.at,q,false)


func _sink(a: Vector3,patch: Dictionary,own: bool) -> void:
	for s: Dictionary in dimples:
		if s.at.distance_to(a)<0.28:
			return
	var limit := Tuning.f("combo.blood_gravity.s")
	dimples.append({"at":a,"patch":patch,"start":age,"end":age+limit,"own":own})
	note("splash_well" if own else "blood_well",a)
	if dimples.size()==1:
		cue("bubble_out",a)


func _nearest(a: Vector3) -> Dictionary:
	var best := float(cfg.tug_m)
	var found := {}
	for q: Dictionary in dimples:
		var distance := (a-(q.at as Vector3)).slide(UP).length()
		if distance<0.075 or distance>=best or absf(a.y-q.at.y)>1.59 or not sees(a,q.at+UP*0.14):
			continue
		best = distance
		found = q
	return found


func _mobile(f: Fighter) -> bool:
	if not is_instance_valid(f) or not eligible(f) or not is_instance_valid(f.torso) or f.state!="stand" or f.torso.freeze or f.in_air():
		return false
	if Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func _claim() -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if spent.has(id) or not _mobile(f):
			continue
		var q := _nearest(f.torso.global_position)
		if q.is_empty():
			continue
		var seconds := (float(q.end)-age)*clampf(float(home.room.dazes(f)),0.0,1.0)
		if seconds<0.068 or Tuning.i("combo.zone_control_hits")<1:
			continue
		spent[id] = true
		if RuneTrap.claim_control(f,seconds):
			well_haul[id] = {"f":f,"well":q,"end":age+seconds}
			note("tug",id)
	if not is_instance_valid(court.solid) or scraps.size()>=int(cfg.scrap_n):
		return
	for chip: SolidPieces.Piece in court.solid.pieces:
		if chip.state not in [SolidPieces.REST,SolidPieces.LOOSE] or chip.heat>0.0 or chip.energy or chip.ward_hit or chip.fade_s>0.0 or chip.has_meta(&"catcher_hold") or scraps.has(chip.id):
			continue
		var q := _nearest(chip.pos+UP*0.12)
		if q.is_empty():
			continue
		chip.hits = maxi(1,chip.hits)
		chip.ground = false
		chip.state = SolidPieces.LOOSE
		chip.vel = ((q.at-chip.pos)*5.4).limit_length(2.45)
		scraps[chip.id] = true
		note("scrap",chip.id)
		if scraps.size()>=int(cfg.scrap_n):
			break


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in dimples.duplicate():
		if age>=float(q.end) or (not q.own and (not is_instance_valid(bank) or q.patch not in bank.pool_marks or float(q.patch.v)<=0.00001)):
			dimples.erase(q)
	if not dimples.is_empty() and age>=read_at:
		read_at = age+float(cfg.scan_s)
		_claim()
	for id: int in well_haul.keys():
		var held_: Dictionary = well_haul[id]
		var f: Fighter = held_.f
		var q: Dictionary = held_.well
		if not _mobile(f) or q not in dimples or age>=float(held_.end) or not sees(q.at+UP*0.16,f.torso.global_position):
			well_haul.erase(id)
			continue
		var pull: Vector3 = (q.at-f.torso.global_position).slide(UP)
		if pull.length()<0.065 or pull.length()>float(cfg.tug_m):
			well_haul.erase(id)
			continue
		var axis := pull.normalized()
		var speed := minf(float(cfg.haul_mps),pull.length()*5.0)
		var gain := clampf(speed-f.torso.linear_velocity.dot(axis),0.0,float(cfg.haul_mps2)*dt)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and p.fighter==f and not p.freeze and not p.severed and not p.missing:
				p.apply_central_impulse(axis*gain*p.mass)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired or school!="levitation":
		return
	for id: int in well_haul.keys():
		var f: Fighter = well_haul[id].f
		if is_instance_valid(f) and brushes(f,at,r)!=null and sees(at,f.torso.global_position):
			well_haul.erase(id)
			note("released",id)


func busy() -> bool:
	return super() or not dimples.is_empty() or not well_haul.is_empty()


func retire() -> void:
	dimples.clear()
	well_haul.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.119),1,264)
		var phase := 0.0 if calm else age*3.70
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.145+(0.019 if lit else 0.0),INK[3] if lit else HOT,1.27 if lit else 0.89))
	if spec.form=="wall":
		# The rim pours inwards along the same radius as the open well.
		var well_side := flat_aim().cross(UP)
		var well_time := 0.0 if calm else age
		for rim: Dictionary in line:
			var mouth: Vector3 = rim.at+UP*(1.91+0.14*cos(well_time*5.4))
			var sink: Vector3 = rim.at+UP*0.61
			for wing: int in [-1,1]:
				var lip: Vector3 = mouth+well_side*wing*minf(0.55,float(rim.r))
				var neck := lip.lerp(sink,0.69)-well_side*wing*0.128
				Ink.line(out,lip,neck,0.111,PLUM,0.86)
				Ink.line(out,neck,sink,0.076,HOT,0.81)
				Ink.line(out,lip,mouth-UP*0.12,0.104,HOT,0.99)
				var drain := fposmod(well_time*1.56,1.0)
				out.append(VoxelShape.cube(lip.lerp(neck,drain*drain),0.149,INK[3],1.12))
	# Only an actual fresh splash throws the outward fan. Each trail curls
	# back toward the same living well, without adding a second hit.
	if not calm:
		for hollow: Dictionary in dimples:
			var seconds := age-float(hollow.start)
			if not hollow.own or seconds<0.0 or seconds>=0.40:
				continue
			var f := seconds/0.40
			var strength := 1.0-f
			for fan: int in 13:
				var spoke := Vector3.RIGHT.rotated(UP,fan*2.39996+0.69*f*f)
				var reach := (0.43+float((fan*7)%5)*0.09)*4.0*f*strength
				var lift := (0.36+float(fan%4)*0.162)*4.0*f*strength
				var crest: Vector3 = hollow.at+spoke*reach+UP*(0.075+lift)
				var speed := (spoke*reach+UP*lift)*(1.0-2.0*f)+spoke.cross(UP)*0.34*f
				Ink.line(out,crest,crest-speed*0.24,0.049+0.061*strength,PLUM,0.69)
				out.append(VoxelShape.cube(crest,0.09+0.055*strength,HOT if fan%3 else INK[3],0.65+1.41*strength))
	for q: Dictionary in dimples:
		var u := clampf((age-float(q.start))/(float(q.end)-float(q.start)),0.0,1.0)
		var turn := 0.0 if calm else 4.7*u
		for i in 16:
			var k := float(i%8)/8.0
			var d := Vector3.RIGHT.rotated(UP,turn+PI*float(i/8)+k*4.9)
			var tip: Vector3 = q.at+d*(0.11+0.52*k)*(1.0-u*0.46)+UP*(0.032+k*k*0.15)
			out.append(VoxelShape.cube(tip,0.073+0.047*k,PLUM.lerp(HOT,k),0.91))
			if i%4==0:
				Ink.line(out,tip,tip-d*0.092+UP*0.098,0.056,INK[2],1.0)
