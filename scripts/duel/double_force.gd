extends Node
## Secondary actions for paid, clean, same-school bolts in the offline lab.
## Each field is owned by the current round. It can claim one displacement,
## shares the Lab caps and never re-arms a spent piece as a projectile.
const Art := preload("res://scripts/duel/school_fx.gd")
const Cue := preload("res://scripts/duel/root_quiet_art.gd")
const UP := Vector3.UP
const DELAYED := ["metal","levitation","gravity","nature","animation","necromancy","beasts","time"]
const LIMIT := 5
var fields: Array[Dictionary] = []
var _lab
var _duel: DuelMatch
var _cfg: Dictionary
var _next_sample := 0.0


func _ready() -> void:
	_lab=get_parent()
	_duel=_lab.duel
	_cfg=_lab.cfg
	set_physics_process(false)


func resolve(id: String, caster: Fighter, f: Fighter, part: VoxelPart, at: Vector3, axis: Vector3, k: float, reverse: bool, serial: int) -> Vector3:
	if not _lab._active() or not _lab._live(caster) or k<=0.0:
		return Vector3.ZERO
	var other: Fighter=f if f!=null and _lab.friends!=null else _lab._other(caster,at)
	var strength:=float(_cfg.dv_mps)*k
	var side:=axis.cross(UP)
	if id in DELAYED:
		# One field per school. A second cast replaces the old area rather
		# than stacking a second control timer under the same wizard.
		for previous in fields.duplicate():
			if previous.id==id and previous.owner==caster:
				fields.erase(previous)
		if _lab.friends!=null:
			var own:=fields.filter(func(r): return r.owner==caster)
			if own.size()>=int(Tuning.value("party.magic").fields_each):
				fields.erase(own[0])
		elif fields.size()>=LIMIT:
			fields.pop_front()
		var follow:bool=f!=null and id in ["metal","beasts"]
		fields.append({"id":id,"owner":caster,"target":other,"at":at,"aim":axis,"k":k,
				"begin":_duel.clock,"follow":follow,"contact":f!=null,"spent":false,
				"props":{},"stage":0,"passed":false,"bite":-1})
		set_physics_process(true)
		return Vector3.ZERO
	if id=="chaos":
		# Two independent draws use a single budget and the existing replay
		# seed. Never recurse into another chaos roll or a summons chain.
		var table: Array=_lab.VOLATILE
		var roll:=posmod(serial+int(_duel.opts.get("seed",0)),table.size())
		var second:=posmod(roll+1+posmod(hash([serial,caster.slot]),table.size()-1),table.size())
		var debris:={}
		var delta:=Vector3.ZERO
		for school: String in [table[roll],table[second]]:
			Art.mark(_duel.court,at,school,float(_cfg.echo_s),null,(side if school==table[roll] else -side)*1.8)
			delta+=_lab._reaction(school,caster,f,part,at,axis,k*0.5,debris)
		return delta.limit_length(strength)
	if f==null:
		if id=="arcane" and _lab._live(other):
			# Collapse a gate as normal and vent the discharge away from it.
			var offset:=other.torso.global_position-at
			if offset.length()<float(_cfg.radius_m) and _lab._clear(at,other.torso.global_position):
				return offset.normalized()*strength*(1.0-offset.length()/float(_cfg.radius_m))
		return Vector3.ZERO
	var v:=Knockback.com_velocity(f)
	var flat:=Vector3(v.x,0.0,v.z)
	match id:
		"size":
			# A strong pop above cover or a crouching rebound. Never scale
			# the shared skeleton, camera or physical collision capsule.
			return (UP if not reverse else Vector3.DOWN)*strength
		"alchemy":
			# Lead weighs down horizontal travel; a reversed cast sheds
			# water and turns that lost momentum into a light upward push.
			if reverse:
				_duel.court.matter.add_part(part,"wet",-k)
				return UP*strength*0.75-side*strength*0.24
			_duel.court.matter.wet_part(part,k)
			return (-flat.limit_length(strength)-UP*strength*0.7).limit_length(strength)
		"arcane":
			return (axis*0.91+UP*0.37)*strength
		"space":
			# The world branch already made the actual two-way shortcut.
			return (side*strength-flat.limit_length(strength*0.5)).limit_length(strength)
	return Vector3.ZERO


func _physics_process(_dt:float) -> void:
	if not _lab._active():
		fields.clear()
		set_physics_process(false)
		return
	if _duel.clock<_next_sample:
		return
	_next_sample=_duel.clock+0.033
	for i in range(fields.size()-1,-1,-1):
		var row:=fields[i]
		if _lab.friends!=null and not _seek(row):
			fields.remove_at(i)
			continue
		if _lab.friends==null and (not _lab._live(row.owner) or not _lab._live(row.target)) or _duel.clock-row.begin>=_cfg.max_s:
			fields.remove_at(i)
			continue
		_tick(row,_duel.clock-row.begin)
	if fields.is_empty():
		set_physics_process(false)


## A friends' room has more than one foe: a field takes the first one who is in it and keeps to him. Until then it waits.
## False: whoever laid it is out, or the one it had is.
func _seek(row:Dictionary) -> bool:
	if not is_instance_valid(row.owner) or not _lab._live(row.owner):
		return false
	if row.target!=null and (not is_instance_valid(row.target) or not _lab._live(row.target)):
		if row.spent or row.follow:
			return false
		row.target=null
	if row.target==null and not row.spent:
		row.target=_lab.friends.nearest(row.owner.slot,row.at)
	return true


func _tick(row:Dictionary,age:float) -> void:
	if row.target==null:
		# Nobody in it yet. The stones still answer, and what strikes once has struck the air.
		if not row.passed and row.id in ["metal","animation","necromancy","gravity","levitation"]:
			_props(row,row.at,row.at+row.aim*2.0,age)
		if age>=0.43 and row.id in ["metal","gravity","animation"]:
			row.spent=true
		return
	var victim:Fighter=row.target
	var p:=victim.torso.global_position
	var centre:Vector3=row.at
	if row.follow:
		if p.distance_to(row.at)>float(_cfg.radius_m) or not _lab._clear(row.at,p):
			return
		centre=p
	var delta:=p-centre
	var axis:Vector3=row.aim
	var k:float=row.k
	var rad:=float(_cfg.radius_m)
	var inside:bool=delta.length()<rad and _lab._clear(centre,p)
	var ward:=Knockback.guarded(victim) or Knockback.rune_ward_k(victim)<1.0
	var strength:=float(_cfg.dv_mps)*k
	var v:=Knockback.com_velocity(victim)
	var flat:=Vector3(v.x,0.0,v.z)
	if row.follow and ward:
		row.spent=true
		row.passed=true
		return
	if not row.passed and row.id in ["metal","animation","necromancy","gravity","levitation"]:
		_props(row,centre,p,age)
	if row.spent:
		return
	var wish:=Vector3.ZERO
	match row.id:
		"metal":
			# A clear ward or quick exit defeats the pull. Even a bare
			# arena offers a magnet: a delayed pull toward the caster.
			if age<0.32:
				return
			row.spent=true
			if not inside or not _lab._clear(p,row.owner.torso.global_position):
				return
			var pull:=p.direction_to(row.owner.torso.global_position) if row.contact else -delta.normalized()
			wish=(pull+UP*0.25).normalized()*strength*0.72
		"levitation":
			if age<0.18 or not inside:
				return
			wish=UP*strength
		"gravity":
			if age<0.43:
				return
			row.spent=true
			if not inside:
				return
			wish=(-delta.normalized()-UP*0.46).normalized()*strength
		"nature":
			if not inside or flat.length()<0.7 or absf(delta.y)>1.55 or absf(v.y)>1.2:
				return
			wish=-flat.limit_length(strength)
		"animation":
			if age<0.4:
				return
			row.spent=true
			if not inside or not row.props.is_empty():
				return
			wish=(axis+axis.cross(UP)*0.64+UP*0.28).normalized()*strength*0.75
		"necromancy":
			if age<0.34 or not inside:
				return
			var inward:=-Vector3(delta.x,0.0,delta.z)
			wish=(inward.normalized()*strength*0.64-flat).limit_length(strength)
		"time":
			if not inside:
				return
			if age<0.50:
				# Capture exactly one travel vector and delay its return.
				# Keep the rest of the fight and the player's pen running.
				if not row.has("travel"):
					row.travel=flat
				return
			row.spent=true
			if not row.has("travel"):
				return
			var before:Vector3=row.travel
			wish=(before-flat).limit_length(strength) if flat.dot(before)<=0 else -flat.limit_length(strength)
		"beasts":
			if inside and not ward:
				_moths(row,victim)
			return
	if inside and not wish.is_zero_approx():
		row.spent=true
		if not ward:
			var moved:bool=_lab._move(victim,wish.limit_length(strength))
			if moved and row.id=="nature":
				Cue.snag(_duel.court,victim,flat)


func _moths(row:Dictionary,f:Fighter) -> void:
	var ci:CasterInput=_duel.inputs[f.slot]
	if not ci.drawing or ci.stroke==null:
		return
	var age:=ci.stroke_time()
	if age>=0.46 and row.bite!=ci.strokes_begun:
		row.bite=ci.strokes_begun
		row.warned=_duel.clock
		Art.mark(_duel.court,ci.wizard.tip(),"beasts",0.52)
	if age>=1.0 and row.bite==ci.strokes_begun and _duel.clock-row.warned>=0.5 and not DuelDodge.passing(f):
		row.spent=true
		ci.release()
		if _lab.friends!=null:
			_lab.friends.told.emit(["pen",f.slot])


# Keep the contacted masses in the ordinary world sweep for the whole
# effect. Each one retains collision, trajectory and floor response.
func _props(row:Dictionary, centre:Vector3, target:Vector3, age:float) -> void:
	var id:String=row.id
	var axis:Vector3=row.aim
	var radius:=float(_cfg.radius_m)
	var top:=float(_cfg.dv_mps)*float(row.k)
	var speed:=minf(top,float(_cfg.lift_mps))
	var ramp:=0.34 if id=="gravity" else 0.12
	if age<ramp:
		return
	var pieces:=_duel.court.solid.pieces
	if row.stage==0:
		for p:SolidPieces.Piece in pieces:
			if row.props.size()>=int(_cfg.max_props):
				break
			if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.energy or p.pos.distance_to(centre)>radius:
				continue
			if id=="metal" and p.cls not in ["metal","edge"]:
				continue
			if id=="necromancy" and p.cls!="bone":
				continue
			if not _lab._clear(p.pos,centre):
				continue
			row.props[p.id]=p
		row.stage=1
	if row.props.is_empty() or age>1.14:
		row.passed=true
		return
	var i:=0
	for p:SolidPieces.Piece in row.props.values():
		i+=1
		if p not in pieces or p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.energy:
			continue
		if p.pos.distance_to(centre)>radius+0.45 or not _lab._clear(centre,p.pos):
			continue
		var goal:=centre
		match id:
			"levitation":
				if age>0.69:
					continue
				goal=p.pos+UP*0.45
			"necromancy":
				# Bone splinters trace a cage at the point of impact.
				goal+=Vector3.RIGHT.rotated(UP,TAU*i/row.props.size())*0.91+UP*0.47
			"metal":
				goal+=UP*0.23
			"animation":
				# A visible hop, then one straight run. Use the original
				# direction even when the defender dodges.
				if row.stage==1:
					goal=p.pos+UP*0.9
				elif row.stage==2 and age>=0.35:
					var line:Vector3=row.lock-p.pos
					goal=p.pos+Vector3(line.x,0.38,line.z)
				else:
					continue
			"gravity":
				goal+=UP*0.25+axis.cross(UP)*0.27
		var wish:=(goal-p.pos)*5.0+UP*0.26
		var next:=p.pos+wish.limit_length(speed)*0.05
		if not _lab._clear(p.pos,next):
			continue
		p.ground=false
		p.hits=maxi(p.hits,1)
		p.state=SolidPieces.LOOSE
		p.vel=wish.limit_length(speed)
		p.rest_t=0.0
	if id=="animation":
		if row.stage==1:
			row.lock=target if _lab._clear(centre,target) else centre+axis
			row.stage=2
		elif age>=0.35:
			row.passed=true


func dispel(at:Vector3, id:String) -> void:
	for row in fields.duplicate():
		var cancels:bool=(row.id=="metal" and id=="lightning") or (row.id=="nature" and id=="fire") \
				or (row.id=="beasts" and id in ["air","light"]) or (row.id=="necromancy" and id=="life")
		if cancels and at.distance_to(row.at)<float(_cfg.radius_m) and _lab._clear(at,row.at):
			fields.erase(row)
