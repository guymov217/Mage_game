extends "res://scripts/duel/pairs/buried_iron.gd"
## A loose plate is the gong. Ringing does not give a second wound
## to the wearer, and muting a listener never mutes the whole arena.
const Hearing := preload("res://scripts/duel/pairs/acoustic_lens.gd")
const BRONZE := Color("d49045")
const AQUA := Color("63fff0")
var waves := []
var ears := {}
var spent := {}
var pushed := {}
var thin := false


func start() -> void:
	accents = AQUA
	outer = BRONZE
	add_to_group(Hearing.GROUP)
	super()


func _iron(f: Fighter) -> float:
	var kg := 0.0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if ClashSound.is_metal(ad.mat) and not Fighter._cosmetic(ad.id):
				kg += int(ad.alive)*float(Data.material(ad.mat).get("mass",0.031))*Armory.KG_PER_CELL
	return kg


func armoured(gear: Dictionary,at: Vector3,d: Vector3) -> void:
	if thin or retired or not Forge.attached(gear) or gear.ad.has("forge_owner") or not gear.ad.get("anvil",{}).is_empty():
		return
	var f: Fighter = gear.f
	var kg := _iron(f)
	if kg<=0.0:
		return
	var piece := Plate.new()
	if not piece.drop(self,f,gear.p,gear.ad,d):
		piece.free()
		return
	var id := f.get_instance_id()
	var k := clampf(sqrt(kg/float(cfg.heavy_kg)),0.28,1.0)*Tuning.f("combo.payload_share")*clampf(spec.power,0.44,1.0)
	waves.append({"at":at,"born":age,"f":f,"d":d,"k":k,"r":0.0,"piece":piece})
	note("gong",id)
	note("plate_drop",piece.get_instance_id())
	cue("brand_clang",at)
	splash(at,-d+UP*0.31,12,2.44,0.056,[AQUA,BRONZE,STEEL],0.97)
	if spent.has(id) or Knockback.guarded(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	spent[id] = true
	var duration := Tuning.f("combo.gong.deafen_s")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if duration>0.09 and RuneTrap.claim_control(f,duration):
		ears[id] = {"f":f,"start":age+0.055,"end":age+duration}
		note("deafened",id)


func deafens(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not f.alive:
		return false
	var q: Dictionary = ears.get(f.get_instance_id(),{})
	return not q.is_empty() and q.f==f and age>=float(q.start) and age<float(q.end)


func _ring(q: Dictionary,dt: float) -> void:
	var radius := Tuning.f("combo.gong.radius_m")
	var old := float(q.r)
	q.r = minf(radius,old+dt*float(cfg.wave_mps))
	var origin: Vector3 = q.at
	for f: Fighter in others():
		if f==q.f or not eligible(f) or DuelDodge.passing(f) or pushed.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var pt := skin_at(f,origin)
		var gap := origin.distance_to(pt)
		if gap<old-0.21 or gap>float(q.r)+0.19 or not sees(origin,pt):
			continue
		var axis := (pt-origin).slide(UP).normalized()
		if axis.is_zero_approx():
			axis = flat_aim()
		pushed[f.get_instance_id()] = true
		if warded(f,axis,pt,"sound") or not mobile(f):
			continue
		var dv := float(cfg.wave_push)*float(q.k)*(1.0-0.56*gap/radius)*clampf(float(home.room.yields(f)),0.0,1.0)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
				p.apply_central_impulse(axis*dv*p.mass)
		note("neighbour",f.get_instance_id())
	if float(q.r)>=radius:
		waves.erase(q)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in ears.keys():
		var q: Dictionary = ears[id]
		if not is_instance_valid(q.f) or not q.f.alive or age>=float(q.end):
			ears.erase(id)
	for q: Dictionary in waves.duplicate():
		_ring(q,dt)


func gust(at: Vector3,r: float) -> void:
	for h: Dictionary in receipts.values():
		if at.distance_to(h.at)<=r+0.24 and sees(at,h.at):
			thin = true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			thin = true
	for q: Dictionary in waves.duplicate():
		if absf(at.distance_to(q.at)-float(q.r))<=r+0.37 and sees(at,q.at):
			waves.erase(q)
			note("smothered",at)
	for id: int in ears.keys():
		var f: Fighter = ears[id].f
		if is_instance_valid(f) and is_instance_valid(f.head) and at.distance_to(f.head.global_position)<=r+0.33 and sees(at,f.head.global_position):
			ears.erase(id)
			note("heard",id)


func extra() -> bool:
	return super() or not ears.is_empty() or not waves.is_empty()


func stop_all() -> void:
	ears.clear()
	waves.clear()
	super()


func details(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	if spec.form=="wall" and not retired:
		# Suspended bronze chimes mark both the winding and armed positions.
		var across := flat_aim().cross(UP)
		for row: Dictionary in marks+fields:
			var hook: Vector3 = row.at+UP*1.93
			var centre := hook-UP*0.44+flat_aim()*(0.046*sin(t*4.2+hook.z))
			Ink.line(out,hook-across*0.29,hook+across*0.29,0.077,STEEL)
			for sign_: float in [-1.0,1.0]:
				var rope := across*sign_*0.17
				Ink.line(out,hook+rope,centre+rope+UP*0.25,0.042,AQUA,0.69)
			for spoke in 16:
				var v := TAU*spoke/16.0
				var d := UP*cos(v)+across*sin(v)
				var rim := centre+d*0.328
				out.append(VoxelShape.cube(rim,0.128,BRONZE,0.84))
				if spoke%2==0:
					Ink.line(out,centre+d*0.091,rim,0.079,BRONZE,0.23)
			out.append(VoxelShape.cube(centre+flat_aim()*0.048,0.174,AQUA,0.8))
	for q: Dictionary in waves:
		var a: Vector3 = q.at
		var r := float(q.r)
		for j in 20:
			var d := flat_aim().rotated(UP,TAU*j/20.0)
			var side := d.cross(UP)*minf(0.27,r*0.143)
			var mid := a+d*r
			var peak := mid+UP*(0.071+0.123*sin(t*12.1+j*2.33))
			Ink.line(out,mid-side,peak,0.067,AQUA,1.14)
			Ink.line(out,peak,mid+side,0.044,STEEL,0.87)
			if j%2==0:
				out.append(VoxelShape.cube(mid-d*0.156-UP*0.129,0.092,BRONZE,1.17))
	for item: Dictionary in ears.values():
		if not is_instance_valid(item.f) or not is_instance_valid(item.f.head):
			continue
		for sign_: float in [-1.0,1.0]:
			var x: Vector3 = item.f.head.global_basis.x*sign_
			var at: Vector3 = item.f.head.global_position+x*0.253
			for i in 3:
				var tip := at+x*(0.065*i+0.034*sin(t*9.91))+UP*(0.13-i*0.039)
				Ink.line(out,tip,tip-UP*(0.26-i*0.078),0.064,BRONZE if i==0 else AQUA,0.91)
