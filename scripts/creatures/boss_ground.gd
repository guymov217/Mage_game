extends Node3D
## What a boss does to the ground (docs/bestiary/living_bosses.md, "The ground"). Every danger is a flat shape on the floor
## with one life: a tell that shows exactly where it will be (its aim may follow the player until it locks), a strike, and
## what it leaves. The same shapes are drawn, hit with and asked about (`inside`), so what the eye reads is what hurts.
## The clock is the fight's own (CreatureDirector.clock): a staggered boss does not take back what is already coming.
##   lane    a strip from `at` along `dir`, `r0`..`r1` long, `half` to each side
##   disc    a circle round `at`, `r1` wide
##   ring    a band round `at` between `r0` and `r1` (safe inside and outside)
##   wedge   a slice round `at`: within `half` radians of `dir`, `r0`..`r1`
##   arm     a strip that turns round `at` at `spin` rad/s while it is live
## `cover` (metres): it is a glare from that high over `at`, and whoever stands behind something solid is safe from it.
## `J` 0: no danger, a mark. `shove`: its push on him, as KnockbackModel.set_push takes it (0: what its school pushes).
const Look := preload("res://scripts/creatures/boss_ground_look.gd")
const TABLES := ["res://data/creatures/living_bosses.json","res://data/creatures/living_fights.json"]
const PAINT_HZ := 30.0
static var _data := {}
var d
var a: Creature
var list: Array[Dictionary] = []
var _landed := 0          # blows that have met his trunk (each lands beside the last: _spot)
var lumps                    # what his blows knocked out of him (boss_lump.gd; the first ground of a fight steps it)
var _wedged := false               # part of him is in the bound of the hall (_off_the_wall)
var last_blow := -INF        # when the ground last hit him (the mercy after a blow)
var fed := 0                 # how many blows of the ground he took since he last stepped out of one (`drink` in `story`)
var _clock := 0.0
var _n := 0
signal opened(hazard: Dictionary)
signal struck(hazard: Dictionary, landed: bool)


static func cfg(id: String) -> Dictionary:
	if _data.is_empty():
		for table: String in TABLES:
			var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(table))
			for key: String in raw:
				if not key.begins_with("_"):
					_data[key] = _plain(raw[key])
	return _data[id]


static func _plain(row: Variant) -> Variant:
	if row is Dictionary:
		if row.has("value"):
			return row.value
		var out := {}
		for key in row:
			if not String(key).begins_with("_"):
				out[key] = _plain(row[key])
		return out
	return row


## The ground of `boss`, made on first use.
static func of(boss: Creature) -> Node3D:
	var g = boss.memory.get("ground")
	if not is_instance_valid(g):
		g = new()
		g.name = "BossGround"
		g.a = boss
		g.d = boss.director
		g._clock = boss.director.clock
		boss.director.add_child(g)
		if not is_instance_valid(boss.director.get_node_or_null("BossLumps")):
			g.lumps = load("res://scripts/creatures/boss_lump.gd").new()
			g.lumps.name = "BossLumps"
			boss.director.add_child(g.lumps)
			g.lumps.begin(boss.director,boss.director.wizard.f)
		boss.memory.ground = g
		if not boss.director.yard.headless:
			load("res://scripts/creatures/boss_edge.gd").attach(g)
	return g


## The story plays at the pace of `story`, the Master's trials at `hard` (living_bosses.json tiers).
static func tier(boss: Creature) -> Dictionary:
	var tiers: Dictionary = cfg("tiers")
	return tiers.get("hard" if boss.director.difficulty == "hard" else "story")


## What a boss's own row (`story`) changes of its blows in the story: `J` times their strength, `rest_s` more between them, and
## `drink`: each blow he takes without stepping out of one makes the next `J` stronger, `most` times.
static func gentle(boss: Creature) -> Dictionary:
	return {} if boss.director.difficulty == "hard" else cfg(boss.cid).get("story",{})


## One danger. `row` is an attack of living_bosses.json; `where` overrides its shape (at, dir, r0, r1, half, spin, track).
func open(row: Dictionary, where: Dictionary) -> Dictionary:
	var k := tier(a)
	var h := {"id":_n,"name":"","shape":"disc","at":_flat(a.pos()),"dir":Vector3.FORWARD,"r0":0.0,"r1":1.0,"half":0.5,"spin":0.0,
		"tell":0.9,"lock":0.0,"active":0.3,"stay":0.0,"every":0.0,"J":20.0,"push":"up","school":"","look":"root","low":false,
		"slow":0.0,"hits":1,"wait":0.0,"cover":0.0,"spared":false,"sweeps":false,"track":Callable(),"when":Callable(),"cue":"","sound":"","shove":0.0,"fed":0.0,"meant":false}
	h.merge(row,true)
	h.merge(where,true)
	# (whoever limps is warned earlier by as much as he is slower: a hurt leg is a trouble, not a sentence)
	var limp := 1.0/legs(d)
	h.tell = maxf(float(h.tell)*float(k.tell_k),float(cfg("rules").tell_floor_s))*limp+float(h.wait)
	h.lock = float(h.lock)*limp
	h.J = float(h.J)*float(k.damage_k)*float(gentle(a).get("J",1.0))
	# What its last blows drank from him makes the next one higher, redder and harder. Stepping off one danger empties it.
	var drink: Dictionary = gentle(a).get("drink",{})
	if not drink.is_empty() and float(h.J) > 0.0:
		h.fed = clampf(float(fed)/float(drink.most),0.0,1.0)
		h.J = float(h.J)*(1.0+float(drink.J)*float(mini(fed,int(drink.most))))
	h.born = _clock
	h.age = 0.0
	h.phase = "tell"
	h.next = 0.0
	h.landed = 0
	h.turn = 0.0
	_n += 1
	list.append(h)
	if not d.yard.headless:
		h.art = Look.make(self,h)
	if float(h.J) > 0.0 and SoundDirector.current != null:
		# It is heard coming, from the side it comes from.
		var rules := cfg("rules")
		var off := _flat(d.player()-(h.at as Vector3)).limit_length(float(h.r1)*0.7)
		SoundDirector.current.play(rules.warn_sound.get(h.look,rules.warn_sound.other),(h.at as Vector3)+off+Vector3.UP*0.3,"warn",float(rules.warn_db))
	if String(h.cue) != "":
		d.cue(a,h.cue)
	opened.emit(h)
	return h


static func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x,0.0,p.z)


## The seconds he needs to see a warning and walk `metres` out of it: with hurt legs he needs longer, and gets it.
static func walk_s(d_, metres: float) -> float:
	var rules: Dictionary = cfg("rules")
	return metres/(float(rules.walk_mps)*float(rules.walk_share)*legs(d_))+float(rules.react_s)


## What is left of his walk (1: whole): his legs, and whatever slows them now (cold, a ringing head, a stagger).
static func legs(d_) -> float:
	var f = d_.wizard.f
	return clampf(minf((f.leg_func("L")+f.leg_func("R"))*0.5,float(f.pace_now)),float(cfg("rules").lame),1.0)


## How long until it strikes (0 while it is live, INF when it is over).
static func eta(h: Dictionary) -> float:
	return maxf(0.0,float(h.tell)-float(h.age)) if h.phase == "tell" else (0.0 if h.phase == "live" else INF)


## Whether the floor at `p` is under it, `ahead` seconds from now (an arm turns meanwhile), widened by `margin`.
static func inside(h: Dictionary, p: Vector3, margin := 0.0, ahead := 0.0) -> bool:
	var v := _flat(p)-(h.at as Vector3)
	var r := v.length()
	match String(h.shape):
		"disc":
			return r < float(h.r1)+margin
		"ring":
			return r > float(h.r0)-margin and r < float(h.r1)+margin
		"wedge":
			if r < float(h.r0)-margin or r > float(h.r1)+margin:
				return false
			return r < margin or absf((h.dir as Vector3).signed_angle_to(v,Vector3.UP)) < float(h.half)+margin/maxf(r,0.5)
		_:
			var dir: Vector3 = h.dir
			if String(h.shape) == "arm" and ahead > 0.0:
				dir = dir.rotated(Vector3.UP,float(h.spin)*maxf(0.0,ahead-eta(h)))
			var along := v.dot(dir)
			var side := absf(v.dot(dir.cross(Vector3.UP)))
			return along > float(h.r0)-margin and along < float(h.r1)+margin and side < float(h.half)+margin


## Whether a wizard who stands at `p` would be struck within `within` seconds.
func threatens(p: Vector3, within: float, margin := 0.0) -> bool:
	for h: Dictionary in list:
		if h.phase in ["tell","live"] and float(h.J) > 0.0 and eta(h) <= within and inside(h,p,margin,within) and not (float(h.cover) > 0.0 and sheltered(h,p)):
			return true
	return false


## He lies on the floor: nothing of the ground strikes him, and no boss aims a new danger at him until he is on his feet.
## (Who stays down longer than down_s is fair game again: a man who cannot rise has lost.)
static func fallen(d_) -> bool:
	if d_.wizard.f.state == "stand":
		d_.set_meta("down_at",INF)
		return false
	var since: float = minf(d_.get_meta("down_at",INF),d_.clock)
	d_.set_meta("down_at",since)
	return d_.clock-since < float(cfg("rules").down_s)


## Whether something solid stands between the glare and `p`.
func sheltered(h: Dictionary, p: Vector3) -> bool:
	return not behind(h,p).is_empty()


func behind(h: Dictionary, p: Vector3) -> Dictionary:
	return d.projectiles._ray((h.at as Vector3)+Vector3.UP*float(h.cover),Vector3(p.x,1.0,p.z))


func live() -> String:
	for h: Dictionary in list:
		if h.phase in ["tell","live"] and float(h.stay) <= 0.0:
			return h.name
	return ""


func clear() -> void:
	for h: Dictionary in list:
		_drop(h)
	list.clear()


func _drop(h: Dictionary) -> void:
	h.phase = "over"
	if h.has("art") and is_instance_valid(h.art):
		h.art.queue_free()


## Everything that has not struck yet is called off (the boss fell or was thrown): the marks sink back.
func cancel(name_ := "") -> void:
	for h: Dictionary in list:
		if h.phase == "tell" and (name_ == "" or h.name == name_):
			h.phase = "gone"
			h.age = 0.0


## What lasts is over: it sinks back now.
func end(name_: String) -> void:
	for h: Dictionary in list:
		if h.phase in ["tell","live"] and h.name == name_:
			h.phase = "gone"
			h.age = 0.0


## He stands in a danger that is about to strike, and no part of it near him is in his picture (boss_edge.gd warns him then).
func unseen(h: Dictionary) -> bool:
	var p: Vector3 = d.player()
	if not h.phase in ["tell","live"] or float(h.J) <= 0.0 or eta(h) > show_s() or not inside(h,p,0.3,eta(h)):
		return false
	return not (float(h.cover) > 0.0 and sheltered(h,p)) and not in_picture(h)


## How long before the strike the edge of the picture warns him (a boss's `story` may give him longer).
func show_s() -> float:
	return float(gentle(a).get("show_s",cfg("rules").edge.show_s))


## Whether he can see it: at least three spots of it within three steps of him are in the picture (16 to 9, the camera's own height).
func in_picture(h: Dictionary) -> bool:
	var p := _flat(d.player())
	var view: Transform3D = d.yard.magister.global_transform.affine_inverse()
	var half := tan(deg_to_rad(Tuning.f("camera.fov_deg")*0.5))*0.97
	var n := 0
	for i in 24:
		var at := p+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/8.0)*(floorf(i/8.0)+0.4)
		var v := view*(at+Vector3.UP*0.05)
		if v.z < -0.2 and absf(v.y/v.z) < half and absf(v.x/v.z) < half*16.0/9.0 and inside(h,at):
			n += 1
	return n >= 3


func find(name_: String) -> Dictionary:
	for h: Dictionary in list:
		if h.phase in ["tell","live"] and h.name == name_:
			return h
	return {}


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(d) or not is_instance_valid(a):
		queue_free()
		return
	var now: float = d.clock
	var dt := now-_clock
	_clock = now
	# Reading a clue can stop the combat clock while the wizard still walks.
	# The boundary follows the same physics ticks as the moving body.
	_off_the_wall(_dt)
	if dt <= 0.0:
		if a.alive and not d.finished:
			return   # (the room waits for a reader, or this step belongs to no fight time)
		dt = _dt     # (the fight is over: what is still on the floor sinks back)
	if d.difficulty != "hard" and d.wizard.f.alive:
		# In the story a boss beats him down blow by blow. It never opens one wound he bleeds to death from with the fight
		# still in his hands.
		var trunk: VoxelPart = d.wizard.f.torso
		trunk.artery = 0.0
		trunk.bleed = minf(trunk.bleed,float(cfg("rules").bleed_most))
		# A cut cord never heals and a leg broken through carries nothing: he would crawl through the rest of a fight he can no
		# longer answer. The one leaves him cord_least of his legs, the other a cracked bone: he limps to the end.
		d.wizard.f.cord_legs = maxf(d.wizard.f.cord_legs,float(cfg("rules").cord_least))
		for id: String in ["thighL","shinL","thighR","shinR"]:
			var leg: VoxelPart = d.wizard.f.by_name.get(id)
			if is_instance_valid(leg) and leg.fractured and not leg.severed:
				d.wizard.f._unbreak(leg)
				leg.fracture = 1
	if is_instance_valid(lumps):
		lumps.step(dt)
	for h: Dictionary in list.duplicate():
		_step(h,dt)
		if h.phase == "over":
			_drop(h)
			list.erase(h)


## A dash at the bound of the hall can carry his chest into it, and there its own solidity holds him for good (his legs do not
## meet walls). No boss fight may end like that: while he is in it, it lets him through, and he is pressed back into the hall.
func _off_the_wall(dt: float) -> void:
	var bound = d.yard.get("ward")
	if not is_instance_valid(bound):
		return
	var rules := cfg("rules")
	var m := float(rules.wall_m) if _wedged else float(rules.wall_in_m)
	var way := Vector3.ZERO
	for part: VoxelPart in [d.wizard.f.torso,d.wizard.f.head]:   # (a hand may reach into it, his chest may not)
		if is_instance_valid(part) and not part.severed and not part.missing:
			var p := part.global_position
			way.x += float(p.x < bound.x0+m)-float(p.x > bound.x1-m)
			way.z += float(p.z < bound.z0+m)-float(p.z > bound.z1-m)
	if _wedged != (way != Vector3.ZERO):
		_wedged = not _wedged
		for part: VoxelPart in d.wizard.f.parts:
			if is_instance_valid(part):
				if _wedged:
					part.add_collision_exception_with(bound)
				else:
					part.remove_collision_exception_with(bound)
	if not _wedged:
		return
	var push := way.sign().normalized()*float(rules.wall_mps2)*dt
	for part: VoxelPart in d.wizard.f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			# While collision is disabled, replace only the wall's normal
			# reaction. Keep jumps, sliding and motion back into the room.
			var v := part.linear_velocity
			if v.x*way.x < 0.0:
				v.x = 0.0
			if v.z*way.z < 0.0:
				v.z = 0.0
			if v != part.linear_velocity:
				part.linear_velocity = v
			part.apply_central_impulse(push*part.mass)


func _step(h: Dictionary, dt: float) -> void:
	h.age += dt
	var over: bool = d.finished or not a.alive
	match String(h.phase):
		"tell":
			if over:
				h.phase = "gone"
				h.age = 0.0
			else:
				h.meant = h.meant or float(h.J) > 0.0 and inside(h,d.player(),float(cfg("rules").body_m))
				if (h.track as Callable).is_valid() and float(h.tell)-float(h.age) > float(h.lock):
					(h.track as Callable).call(h)
				if float(h.get("ward_k",1.0)) > 1.0:
					_thin(h,dt)
				if h.age >= h.tell:
					h.phase = "live"
					h.age = 0.0
					_sound(h)
					_break_screens(h)
					# Behind something as it strikes: the whole flash spares him, though what saved him burns in it.
					h.spared = float(h.cover) > 0.0 and not h.sweeps and sheltered(h,d.player())
					if (h.when as Callable).is_valid():
						(h.when as Callable).call(h)
		"live":
			if String(h.shape) == "arm":
				h.dir = (h.dir as Vector3).rotated(Vector3.UP,float(h.spin)*dt)
			if not over:
				_touch(h)
			if over or h.age >= float(h.active)+float(h.stay):
				if h.meant and h.landed == 0 and _clock-last_blow > float(cfg("rules").mercy_s) and not inside(h,d.player(),float(cfg("rules").body_m)):
					fed = 0   # (it was meant for him, and he stepped out of it)
				h.phase = "gone"
				h.age = 0.0
		"gone":
			if h.age >= float(cfg("rules").sink_s):
				h.phase = "over"
	if h.has("art") and h.phase != "over":
		h.turn += dt
		if h.turn >= 1.0/PAINT_HZ:
			h.turn = 0.0
			if h.sweeps and h.phase in ["tell","live"] and h.age-float(h.get("cast",-1.0)) > 0.09:
				h.cast = h.age
				Look.recast(self,h)   # (its lamp moves, so the shadows do)
			Look.paint(h)


## A blow that a ward does not hold says so from the moment it is announced: the ward he holds up in its way runs out before
## his eyes and sheds splinters, so there is time to step out of it instead.
func _thin(h: Dictionary, dt: float) -> void:
	if not d.warded() or not inside(h,d.player(),0.3):
		return
	var whole := Tuning.f("defense.ward_durability")
	d.ward_strength = minf(d.ward_strength,maxf(whole*float(cfg("rules").ward_left),d.ward_strength-whole*dt/maxf(0.4,float(h.tell)*0.8)))
	if _clock-float(h.get("shed",-1.0)) > 0.16:
		h.shed = _clock
		var front: Vector3 = d.player()+d.aim()*0.9
		d.flash(front+Vector3(sin(_clock*31.0)*0.45,cos(_clock*23.0)*0.5,0.0),Color("ff7a5a"),0.22+0.3*float(h.age)/float(h.tell))


## Its own screens do not stop it: what it has grown in the way bursts with the floor, so no wall hides it from him for long.
func _break_screens(h: Dictionary) -> void:
	if float(h.J) <= 0.0:
		return
	for wall in a.memory.get("seeds",[]).duplicate():
		if is_instance_valid(wall) and wall is Breakable and not wall.broken and inside(h,wall.global_position,0.9):
			wall.burst_now(wall.global_position+Vector3.UP,(h.dir as Vector3)+Vector3.UP*0.4,120.0)


func _sound(h: Dictionary) -> void:
	if SoundDirector.current != null and String(h.sound) != "":
		SoundDirector.current.play(h.sound,h.at+(h.dir as Vector3)*minf(3.0,float(h.r1)*0.5)+Vector3.UP*0.3)


func _touch(h: Dictionary) -> void:
	var lingering: bool = h.age > h.active
	if lingering and float(h.every) <= 0.0 and float(h.slow) <= 0.0:
		return
	var p: Vector3 = d.player()
	if not inside(h,p,float(cfg("rules").body_m)):
		return
	if float(h.cover) > 0.0 and (h.spared or sheltered(h,p)):
		return
	if h.low and CastBody.stance(d.wizard) == CastContext.AIRBORNE:
		return
	if float(h.slow) > 0.0:
		d.disrupt("slow",0.12,float(h.slow))
	if float(h.J) <= 0.0:
		return
	if _clock < float(h.next) or (int(h.hits) > 0 and h.landed >= int(h.hits)):
		return
	if _clock-last_blow < float(cfg("rules").mercy_s) or fallen(d):
		return
	var landed := blow(h,p)
	h.landed += 1
	h.next = _clock+maxf(float(h.every),0.05)
	last_blow = _clock
	fed += int(landed)
	struck.emit(h,landed)


## The blow itself goes the way every blow goes (HitQueue: it pushes him and takes voxels where it landed).
func blow(h: Dictionary, p: Vector3) -> bool:
	var j := float(h.J)
	if j <= 0.0:
		return false
	var out := _flat(p-(h.at as Vector3)).normalized()
	if h.push == "in" and out == Vector3.ZERO:
		out = Vector3.RIGHT
	var way := (out*0.6+Vector3.UP*0.8).normalized()
	match String(h.push):
		"out": way = (out+Vector3.UP*0.25).normalized()
		"in": way = (Vector3.UP*0.2-out).normalized()
		"along": way = ((h.dir as Vector3)+Vector3.UP*0.25).normalized()
		"spin": way = (Vector3.UP.cross(h.dir)*signf(float(h.spin))+Vector3.UP*0.2).normalized()
	# It meets his trunk, not his shins: a blow of the ground throws him, it never takes the legs he needs to answer it.
	var from := p-way*1.1
	if d.warded() and way.dot(d.aim()) < 0.0 and float(h.get("ward_k",1.0)) > 1.0:
		# It cuts the ward he holds, and what the ward did not stop goes on into him: nobody lives behind one.
		d.strike_at(from,String(h.school),j*float(h.ward_k)/float(d._balance.enemy_impulse))
		if not d.warded():
			j *= float(cfg("rules").ward_through)
	var spot := _spot(from,way)
	return d.strike_at(spot.get("from",from),String(h.school),j/float(d._balance.enemy_impulse),"",null,spot,Vector3.ZERO,null,0,float(h.shove))


## Where on his trunk this blow lands. Blows that all met its very middle bored one hole clean through him (the floor strikes him
## again and again, from in front and from behind): each lands beside the last one. {} where nothing of the trunk is met there.
func _spot(from: Vector3, way: Vector3) -> Dictionary:
	var spots: Array = cfg("rules").spots_m
	var off: Array = spots[_landed%spots.size()]
	_landed += 1
	var start := from+way.cross(Vector3.UP).normalized()*float(off[0])+Vector3.UP*float(off[1])
	var skip: Array[RID] = []
	for i in 12:
		var hit: Dictionary = d.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+way*2.0,VoxelPart.LAYER_BODY,skip))
		if hit.is_empty():
			break
		if hit.collider is VoxelPart and hit.collider.fighter == d.wizard.f and d._host_of(hit.collider,int(hit.get("shape",-1))) == d.wizard.f.torso:
			hit.from = start
			return hit
		skip.append(hit.rid)
	return {}
