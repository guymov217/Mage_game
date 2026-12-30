extends "res://scripts/duel/pairs/fire_front.gd"
## Only the part of a front that has already crossed a paid spill
## carries it. A later ring or another ray must earn its own colour.
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const WINE := Color("b81d46")
const RED := Color("ff7664")
var ledger: Node
var current_wave := {}
var splashes := []
var stains := {}
var scooped := 0
var mist_used := false


func start() -> void:
	hot_voice = false
	ledger = Ledger.ensure(home)
	super()


func release_look() -> Dictionary:
	return {"chunks":[WINE,RED,MINT],"sparks":[SKY,RED],"light":MINT,"n":13}


func eligible(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not super(f,single) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _along(q: Dictionary,pt: Vector3) -> float:
	var dp: Vector3 = (pt-q.from).slide(UP)
	if q.ring:
		return dp.length()
	var flat: Vector3 = q.dir.slide(UP)
	if flat.length_squared()<0.02:
		return (pt-q.from).dot(q.dir)
	return dp.dot(flat)/flat.length_squared()


func _lift(q: Dictionary,old: float,now: float) -> void:
	var cap := Tuning.i("combo.red_tide.max_pools")
	if retired or muted or q.seed or q.blocked or not is_instance_valid(ledger) or scooped>=cap:
		return
	var swept := []
	for patch: Dictionary in ledger.pool_marks:
		if float(patch.v)<=0.0 or float(patch.end)<=float(ledger.age):
			continue
		var d := _along(q,patch.at)
		if d<maxf(0.0,old-0.035) or d>now:
			continue
		var centre: Vector3 = q.from+q.dir*d
		if q.ring:
			centre = patch.at+UP*(q.from.y-patch.at.y)
		if absf(centre.y-patch.at.y)>float(cfg.skirt_m) or (centre-patch.at).slide(UP).length()>float(cfg.front_m):
			continue
		var foot: Vector3 = patch.at+UP*0.059
		if sees(q.from,centre) and sees(centre,foot):
			swept.append({"d":d,"patch":patch,"to":centre})
	swept.sort_custom(func(a,b):return a.d<b.d)
	for row: Dictionary in swept:
		if scooped>=cap:
			break
		if not ledger.pool_marks.has(row.patch):
			continue
		ledger.pool_marks.erase(row.patch)
		q["tint_at"] = minf(float(q.get("tint_at",INF)),float(row.d))
		q["volume"] = float(q.get("volume",0.0))+float(row.patch.v)
		splashes.append({"at":row.patch.at,"to":row.to,"born":age})
		scooped += 1
		note("lifted",scooped)


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	current_wave = q
	q["swept_from"] = old
	super(q,old,now)
	_lift(q,old,now)
	current_wave = {}


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	var q := current_wave
	# A coat returns straight to the actual assailant, with no
	# free pass over puddles behind the caster.
	if q.is_empty():
		var a := source.torso.global_position
		q = {"from":a,"dir":a.direction_to(pt),"ring":false,"seed":false,"blocked":false,
			"swept_from":0.0,"radius":a.distance_to(pt)}
	var dist := _along(q,pt)
	_lift(q,float(q.swept_from),minf(dist,float(q.radius)))
	var coloured := float(q.get("tint_at",INF))<=dist and sees(q.from,pt)
	if not coloured and mist_used:
		return true
	if not coloured:
		mist_used = true
	var wet := float(cfg.mist_wet)
	if coloured:
		wet = minf(float(cfg.wet_cap),wet+sqrt(float(q.volume))*float(cfg.soak))
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,wet)
		if not f is Creature:
			ClothLayer.soak(f,p,pt,wet)
	if coloured:
		stains[f.get_instance_id()] = {"p":p,"f":f,"lp":p.to_local(pt),"end":age+Tuning.f("combo.red_tide.stain_s")}
	note("washed" if coloured else "mist",p.part_name)
	return true


func gust(at: Vector3,r: float) -> void:
	# A dispersed front loses its held column. The spent receipt
	# cannot be collected again by another pulse.
	var active_fronts := fronts.duplicate()
	super(at,r)
	if not muted or retired or not fronts.is_empty():
		return
	for q: Dictionary in active_fronts:
		if float(q.get("volume",0.0))<=0.0:
			continue
		var a: Vector3 = q.at
		if q.ring:
			var d := (at-a).slide(UP).normalized()
			a += (d if not d.is_zero_approx() else flat_aim())*float(q.radius)
		var b := ground(a)
		if not b.is_finite():
			b = a-UP*1.24
		b += UP*0.052
		splashes.append({"at":a,"to":b,"born":age,"fall":true})
		note("rain",a)


func water(at: Vector3,r: float) -> void:
	for id: int in stains.keys():
		var q: Dictionary = stains[id]
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<=r+0.28 and sees(at,q.p.global_position):
			stains.erase(id)
			note("rinsed",id)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	splashes = splashes.filter(func(row):return age-float(row.born)<0.34)
	for id: int in stains.keys():
		var q: Dictionary = stains[id]
		if age>=float(q.end) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or not eligible(q.f):
			stains.erase(id)


func active() -> bool:
	return super() or not stains.is_empty() or not splashes.is_empty()


func retire() -> void:
	stains.clear()
	splashes.clear()
	current_wave = {}
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var tip := at+UP*k*(0.18+i*0.16)+flat_aim().cross(UP)*k*0.12*sin(t*5.7+seed+i)
		Ink.line(out,tip,tip+UP*k*0.11,k*0.068,WINE if i%2 else MINT,0.82)


func _details(out: Array,t: float) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,RED if filament%3==1 else Color("ffddb4"),1.09)
	super(out,t)
	for q: Dictionary in fronts:
		if not q.has("tint_at"):
			continue
		for i in 18:
			var u := i/17.0
			var dir: Vector3 = flat_aim().rotated(UP,u*TAU) if q.ring else q.dir
			var a: Vector3 = q.from+dir*float(q.radius) if q.ring else q.at+dir.cross(UP)*(u-0.5)*float(cfg.front_m)*1.82
			a += UP*0.13*sin(i*0.73+t*5.0)
			Ink.line(out,a,a-dir*0.23-UP*0.21,0.083,WINE,0.83)
			out.append(VoxelShape.cube(a,0.104,RED,0.79))
	for row: Dictionary in splashes:
		var u := clampf((age-float(row.born))/0.34,0.0,1.0)
		if row.get("fall",false):
			for j in 13:
				var d := Vector3.RIGHT.rotated(UP,j*2.399)
				var r := 0.08+0.057*(j%6)
				var top: Vector3 = row.at+UP*(0.08+0.086*(j%4))
				var a := top.lerp(row.to,u*u)+d*r*sin(0.5*PI*u)
				Ink.line(out,a,a+UP*(0.226-0.16*u),0.073,WINE if j%3 else RED,0.77)
			continue
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/5.0+u*2.3)
			var a: Vector3 = row.at.lerp(row.to,u)+d*0.18*sin(PI*u)
			Ink.line(out,a,a+UP*0.13,0.071,RED if i==1 else WINE,0.78)
	for q: Dictionary in stains.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.lp)
		for i in range(-2,3):
			var side: Vector3 = q.p.global_basis.x*i*0.049
			var bleed := 0.13+0.057*cos(i*1.42+t)
			Ink.line(out,a+side,a+side-UP*bleed,0.063,WINE,0.68)
