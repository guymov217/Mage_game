extends RefCounted
## The scripted player's body in a boss fight: it walks and dashes while his hand draws (tests/living_bosses.gd). It sees what
## a player sees, a third of a second late: the shapes on the floor and where the boss hides its weak place. It knows nothing
## of what comes next. Real key events only (campaign_hand._move, Shift).
const Ground := preload("res://scripts/creatures/boss_ground.gd")
var react := 0.3
var late := []             # the learner: how late he sees an attack the first times he meets it (living_bosses.gd)
var _met := {}
var sure := 1.0            # how often he thinks of the dash in time
var dice := RandomNumberGenerator.new()
var naive := false         # he knows nothing of the trick (living_bosses.gd PLAYER=naive)
const REACT := 0.3          # how long after a danger opens before he acts on it
const WAYS := 16
const EDGE := 9.4           # he keeps this far inside the arena
var on := false
var host
var d: CreatureDirector
var boss: Creature
var post := Vector3.INF     # where he wants to stand
var dashes := 0
var worst_need := 0.0       # the hardest way out a danger ever left him, m/s (what he would have had to walk at)
var no_way := 0             # dangers a walking man could not have left in time
var _tick := Callable()
var _keep := Vector3.ZERO
var _dash_at := -INF
var _was := Vector3.ZERO
var _was_at := 0.0
var _blocked := Vector3.ZERO
var Course: Dictionary = Ground.cfg("fights")
var _blocked_till := -INF


func begin(h, director: CreatureDirector, moving: bool) -> void:
	host = h
	d = director
	on = moving
	dashes = 0
	worst_need = 0.0
	no_way = 0
	boss = d.active[0]
	# (every fight has a clock of its own: nothing of the last one's may reach into it)
	_dash_at = -INF
	_lead_till = -INF
	_spot_till = -INF
	guesses = {}
	_way_seen = -1.0
	_blocked_till = -INF
	_was_at = 0.0
	_was = Vector3.ZERO
	_keep = Vector3.ZERO
	post = Vector3.INF
	_tick = _step
	h.get_tree().physics_frame.connect(_tick)
	_met = {}
	_known = []
	_meet(Ground.of(boss))


var _known := []
## In a fight of several each has a ground of its own (docs/bestiary/living_fights.md): he sees them all.
func _meet(g) -> void:
	_known.append(g)
	if host.has_method("_struck"):
		g.struck.connect(host._struck)
	g.opened.connect(_judge.bind(g))
	g.opened.connect(func(h: Dictionary) -> void:
		var met: Dictionary = _met.get_or_add(h.name,{"n":0,"at":-INF})
		if d.clock-float(met.at) > 1.0:
			met.n += 1   # (one volley is one meeting)
		met.at = d.clock)


func grounds() -> Array:
	_known = _known.filter(func(g) -> bool: return is_instance_valid(g))
	for a: Creature in d.active:
		var g = a.memory.get("ground")
		if is_instance_valid(g) and not g in _known:
			_meet(g)
	return _known


func end() -> void:
	if _tick.is_valid() and host.get_tree().physics_frame.is_connected(_tick):
		host.get_tree().physics_frame.disconnect(_tick)
	on = false


func busy() -> bool:
	return false


func _late(name_: String) -> float:
	return react if late.is_empty() else float(late[clampi(int(_met.get(name_,{"n":1}).n)-1,0,late.size()-1)])


## The first place on the way to `to` when something solid stands between.
func _round(to: Vector3) -> Vector3:
	var from := Ground._flat(d.player())
	if not to.is_finite() or from.distance_to(to) < 0.4 or _open_way(from,to):
		return to
	if d.clock-_way_seen < 0.1 and to.distance_to(_way_to) < 0.4:
		return _way_by   # (he looks for the way round ten times a second, not at every step)
	_way_seen = d.clock
	_way_to = to
	_way_by = _way_round(from,to)
	return _way_by


var _way_seen := -1.0
var _way_to := Vector3.ZERO
var _way_by := Vector3.ZERO
func _way_round(from: Vector3, to: Vector3) -> Vector3:
	var best := to
	var least := INF
	for i in 24:
		for far: float in [1.2,2.2,3.4]:
			var at := from+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/24.0)*far
			var way := far+at.distance_to(to)
			if way < least and maxf(absf(at.x),absf(at.z)) < EDGE+1.5 and _open_way(from,at) and _open_way(at,to):
				least = way
				best = at
	return best


func _open_way(from: Vector3, to: Vector3) -> bool:
	var side := from.direction_to(to).cross(Vector3.UP)*0.28
	return d.projectiles._ray(from+side+Vector3.UP*0.6,to+side+Vector3.UP*0.6).is_empty() and d.projectiles._ray(from-side+Vector3.UP*0.6,to-side+Vector3.UP*0.6).is_empty()


## A column, a bench: not a body, which moves or lets him through.
func _shut(from: Vector3, to: Vector3) -> bool:
	var r: Dictionary = d.projectiles._ray(from+Vector3.UP*0.6,to+Vector3.UP*0.6)
	return not r.is_empty() and not r.collider is VoxelPart


## A lump of himself lies on the floor: he fetches it when nothing better calls him.
func _errand(there: Vector3) -> Vector3:
	var lost = d.get_node_or_null("BossLumps")
	if lost == null or _urgent():
		return there
	var best := INF
	for lump: Dictionary in lost.list:
		var gap: float = (lump.at as Vector3).distance_to(Ground._flat(d.player()))
		if lump.phase == "lie" and gap < best and gap < (9.0-float(lump.age))*2.0:
			best = gap
			there = lump.at
	return there


## Whether this moment asks for the place the boss's own rule names, and nothing else.
func _urgent() -> bool:
	var m := boss.memory
	if d.yard.caster.charged() or d.drawing():
		return true
	match boss.cid:
		"moth_mother":
			return not (m.orbit as Dictionary).is_empty() or d.Boss.Mother.low(boss) or not Ground.of(boss).find("lamp_glare").is_empty()
		"mirror_double":
			return d.Boss.Prism.stuck(boss)
		"ink_whale":
			return d.Boss.Whale.dazed(boss)
		"devouring_cloud":
			return not Ground.of(boss).find("hail_wall").is_empty()
		"forgotten_lecturer":
			return m.move == "lesson"
		"open_tome":
			return not Ground.of(boss).find("page_turn").is_empty() or d.Boss.Atlas.ribbon_out(boss)
	return false


## Is there a way out of what just opened, for a man at a walk who sees it REACT late? Asked at the place its aim locks.
func _judge(h: Dictionary, of = null) -> void:
	var wait := float(h.tell)-float(h.lock) if (h.track as Callable).is_valid() else 0.0
	var until: float = d.clock+wait
	await host.get_tree().physics_frame   # (what the boss still settles as it opens: a longer warning, a screen let down)
	while is_instance_valid(d) and d.clock < until and h.phase == "tell":
		await host.get_tree().physics_frame
	if not is_instance_valid(d) or d.finished or h.phase != "tell":
		return
	var left := Ground.eta(h)-(REACT if wait < REACT else 0.0)
	var p := d.player()
	var g = of if is_instance_valid(of) else Ground.of(boss)
	if not Ground.inside(h,p,0.12):
		return
	var best := INF
	for i in 32:
		var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/32)
		for k in range(1,28):
			var at := p+way*0.2*k
			if maxf(absf(at.x),absf(at.z)) > EDGE+2.6:
				break
			if d.projectiles._ray(p+Vector3.UP*0.2,at+Vector3.UP*0.8).is_empty() and not grounds().any(func(o) -> bool: return o.threatens(at,Ground.eta(h)+0.1,0.15)):
				best = minf(best,0.2*k)
				break
	if float(h.cover) > 0.0:
		# The way into the shade goes round the screen: to the spot behind it, and half its width more.
		for screen in boss.memory.get("screens",[]):
			if is_instance_valid(screen):
				var spot: Vector3 = d.Boss.Mother.shade_spot(boss,h,screen)
				if g.sheltered(h,spot):
					best = minf(best,spot.distance_to(Ground._flat(p))+0.6)
	var need := best/maxf(0.05,left)
	worst_need = maxf(worst_need,need)
	if need > 2.1:
		no_way += 1
		print("LIVING_TIGHT ",h.name," need ",snappedf(need,0.01)," m/s, way ",best," left ",snappedf(left,0.01))


func _step() -> void:
	if on and is_instance_valid(d) and not d.finished and (not is_instance_valid(boss) or not boss.alive):
		for other: Creature in d.active:   # (one of two is gone: the other goes on)
			if other.alive:
				boss = other
				Ground.of(boss)
				break
	if not on or not is_instance_valid(d) or d.finished or host.stopped or not is_instance_valid(boss) or not boss.alive:
		return
	post = _round(_errand(_post()))
	var p := d.player()
	var g = Ground.of(boss)
	var seen := []
	var all := []
	for o in grounds():
		all.append_array(o.list)
	for h: Dictionary in all:
		if h.phase in ["tell","live"] and d.clock-float(h.born) > _late(h.name) and (float(h.J) > 0.0 or float(h.slow) > 0.0):
			if h.name == "whale_hunt" and (boss.memory.pools.size() == 1 or not boss.memory.get("ices",[]).is_empty()) and Ground.eta(h) > float(h.lock)-0.05:
				continue   # (he wants it under the lid: he waits for its aim to stop)
			seen.append(h)
	# (its cut is wide: he looks a stride farther for the way out of it)
	var far := [0.35,0.8,1.4,2.2,3.1] if boss.cid == "mirror_double" else [0.35,0.8,1.4,2.2]
	var here := 0.0
	for k: float in far:
		here += _cost(seen,p,k/2.1+0.15)
	var want := post-p if post.is_finite() else Vector3.ZERO
	want.y = 0.0
	# It draws back for a blow of its own (seen in its body): he does not wait for it where he stands.
	var blow := _blow() if not _shaded(seen) else 0.0   # (a glare is not stepped aside from: its shade is the answer)
	if blow > 0.0 and blow < 0.8 and want.length() < 1.2:
		var side := (p-boss.pos()).slide(Vector3.UP).cross(Vector3.UP).normalized()
		want += side*(1.5 if side.dot(-p) > 0.0 else -1.5)
	# He holds a charged spell and sees his mark: he stands to send it, unless the floor says otherwise.
	if d.yard.caster.charged() and _sees.is_valid() and _sees.call():
		want = Vector3.ZERO
	# Something in his way (a screen it grew, a bed of stone): he goes round it, as anyone does.
	if d.clock-_was_at > 0.4:
		if _keep != Vector3.ZERO and p.distance_to(_was) < 0.25 and d.wizard.f.state == "stand":
			_blocked = _keep
			_blocked_till = d.clock+1.2
			host.hit_key(KEY_SPACE)   # (rubble round his shins: over it)
		_was = p
		_was_at = d.clock
	var from := Vector3(p.x,0.0,p.z)
	var best := Vector3.ZERO
	var score := here-(0.0 if want.length() > 0.5 else 0.6)
	for i in WAYS:
		var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/WAYS)
		var c := 0.0
		for k: float in far:
			var at := p+way*k
			c += _cost(seen,at,k/2.1+0.15)
			c += 3.0*maxf(0.0,maxf(absf(at.x),absf(at.z))-maxf(EDGE,maxf(absf(p.x),absf(p.z))-k*0.5))
			var body := (at-boss.pos()).slide(Vector3.UP).length()
			c += maxf(0.0,_keep_off()-body)*2.0
		if not seen.is_empty() and Course.has(boss.cid) and _shut(from,from+way*0.9):
			c += 3.0   # (a column, a bench: he sees that nobody goes through there)
		if d.clock < _blocked_till:
			c += maxf(0.0,way.dot(_blocked)-0.2)*4.0
		c -= way.dot(want.limit_length(1.0))*1.2+way.dot(_keep)*0.25
		if c < score:
			score = c
			best = way
	_keep = best
	var cam := d.yard.magister
	if OS.get_environment("TRACE") != "" and Engine.get_physics_frames()%60 == 0:
		if d.wizard.f.state == "down":
			print("LIVING_DOWN can stand ",d.wizard.f.can_stand()," cord ",d.wizard.f.cord_legs," pelvis ",d.wizard.f.pelvis_f," conc ",snappedf(d.wizard.f.concussion,0.01)," L/R ",d.wizard.f.leg_func("L"),"/",d.wizard.f.leg_func("R")," legs ",d.wizard.f.parts.map(func(q): return "%s%d" % [q.name.left(8),roundi(q.hp)] if is_instance_valid(q) else "-"))
		print("TRACE ",snappedf(d.clock,0.1)," wall ",Time.get_ticks_msec()/1000," p ",p.snappedf(0.1)," post ",post.snappedf(0.1)," best ",best.snappedf(0.1)," seen ",seen.size()," state ",d.wizard.f.state,
			" stage ",boss.memory.get("stage")," mode ",boss.memory.get("mode")," move ",boss.memory.get("move")," tele ",snappedf(boss.telegraph,0.1)," doing ",(boss.memory.life.doing() if boss.memory.has("life") else "")," mw ",d.wizard.move_world.length()," draw ",d.drawing()," mana ",roundi(d.caster.pool.mana)," t/h/b ",roundi(d.wizard.f.torso.hp),"/",roundi(d.wizard.f.head.hp),"/",roundi(d.wizard.f.blood) ," legs ",snappedf(d.wizard.f.leg_func("L"),0.01),"/",snappedf(d.wizard.f.leg_func("R"),0.01)," pace ",snappedf(d.wizard.f.pace_now,0.01)," slow ",snappedf(d.wizard.f.slow_timer,0.1)," v ",snappedf(d.wizard.f.torso.linear_velocity.slide(Vector3.UP).length(),0.1)," bleed ",d.wizard.f.parts.filter(func(q): return is_instance_valid(q) and q.bleed+q.artery > 0.3).map(func(q): return "%s %.1f+%.1f" % [q.name,q.bleed,q.artery]))
		if d.wizard.move_world.length() > 0.5 and d.wizard.f.torso.linear_velocity.length() < 0.3:
			var near := PhysicsShapeQueryParameters3D.new()
			near.shape = SphereShape3D.new()
			near.shape.radius = 0.75
			near.transform.origin = p-Vector3.UP*0.3
			near.collision_mask = 0xffffffff
			print("LIVING_WEDGED ",best.snappedf(0.1)," by ",d.get_world_3d().direct_space_state.intersect_shape(near,24).filter(func(r): return not (r.collider is VoxelPart and r.collider.fighter == d.wizard.f)).map(func(r): return "%s l%d m%d" % [r.collider.name,r.collider.collision_layer,r.collider.collision_mask]))
		if want.length() > 0.6 and d.wizard.f.torso.linear_velocity.length() < 0.2:
			print("LIVING_STUCK best ",best," want ",want.snappedf(0.1)," feet ",[0.1,0.3,0.6,1.1].map(func(y): var q := Vector3(p.x,y,p.z); var r: Dictionary = d.projectiles._ray(q,q+want.normalized()*0.8); return r.collider.name if not r.is_empty() else "-"))
	host.stride(Vector2(best.dot(cam.flat_right()),best.dot(cam.flat_forward())))
	# A dash when a walk would not clear it, and not in the middle of a stroke unless it is that or the blow.
	if best != Vector3.ZERO and d.clock-_dash_at > 0.8 and blow > 0.0 and blow < 0.14 and not d.drawing():
		_dash_at = d.clock
		dashes += 1
		host.hit_key(KEY_SHIFT)
	if best != Vector3.ZERO and d.clock-_dash_at > 0.8:
		for h: Dictionary in seen:
			if float(h.cover) > 0.0 and (g.sheltered(h,p) or not g.sheltered(h,p+best*2.6)):
				continue   # (he stands in the shade already, or a dash would not bring him into it)
			if Ground.inside(h,p,0.1) and Ground.eta(h) < 0.32 and h.phase == "tell" and not Ground.inside(h,p+best*2.6,0.2):
				_dash_at = d.clock
				if dice.randf() < sure:
					dashes += 1
					host.hit_key(KEY_SHIFT)
				break
		for h: Dictionary in seen:
			if h.low and (h.phase == "live" or Ground.eta(h) < 0.2) and Ground.inside(h,p,0.35,0.25) and d.clock-_dash_at > 0.8:
				_dash_at = d.clock
				host.hit_key(KEY_SPACE)
				break


func _shaded(seen: Array) -> bool:
	return seen.any(func(h: Dictionary) -> bool: return float(h.cover) > 0.0)


## How long until the nearest blow that is not the ground's (INF: none is on its way).
func _blow() -> float:
	var out := INF
	for other: Creature in d.active:
		if other.alive and other.telegraph > 0.0:
			out = minf(out,other.telegraph)
	return out


func _cost(seen: Array, at: Vector3, ahead: float) -> float:
	var c := 0.0
	for h: Dictionary in seen:
		if Ground.inside(h,at,0.32,ahead) and not (float(h.cover) > 0.0 and Ground.of(boss).sheltered(h,at)) and Ground.eta(h) < ahead+1.1:
			c += 4.0 if Ground.eta(h) < 0.7 else 2.0
	return c


func _keep_off() -> float:
	if boss.cid == "moth_mother" and not (boss.memory.orbit as Dictionary).is_empty():
		return 0.0   # (she flies overhead)
	return {"pot_heart":3.6,"devouring_cloud":0.0,"open_tome":3.0,"mirror_double":3.2,"ink_whale":0.0,
		"foldling_crane":3.1,"mana_leech":0.0,"glyph_moth":0.0,"wandering_echo":2.6,"mirror_shard":2.4,"alchemy_toad":2.4,"living_bell":3.0}.get(boss.cid,2.0)


# ------------------------------------------------------------------------------------------------------ boss by boss

## Where a sensible man stands now.
# ---------------------------------------------------------------------------------------------------- he who does not know
# He aims at the brightest thing he sees, and that is the ring of light if there is one, else at its body. He throws whatever
# spell comes to his mind. He goes where a thread of light leads, and otherwise wanders round it when nothing helps.
var _lead := Vector3.INF
var _lead_till := -INF
var _spot := Vector3.INF
var _spot_till := -INF
var guesses := {}


func _ring_seen() -> bool:
	var at: Vector3 = d.clue.focus()
	if not at.is_finite() or d.clue.step.get("shut",false):
		return false
	var cam := d.yard.magister
	if cam.is_position_behind(at) or not get_rect().has_point(cam.unproject_position(at)):
		return false
	var hit: Dictionary = d.projectiles.raycast(d.hand(),at)
	return hit.is_empty() or (hit.position as Vector3).distance_to(at) < 0.8


func get_rect() -> Rect2:
	return host.get_viewport().get_visible_rect()


func _led() -> Vector3:
	var p := Ground._flat(d.player())
	if not d.clue.thread.is_empty() and d.clock-_lead_till > -5.0:
		_lead = d.clue.thread.to
		_lead_till = d.clock+7.0
	var foe := Ground._flat(boss.pos())
	if d.clock < _lead_till and not _ring_seen():
		# To the side of it from which its end can be seen.
		var to := Ground._flat(_lead)
		var out := (to-foe).normalized() if to.distance_to(foe) > 0.4 else (p-foe).normalized()
		return foe+out*maxf(to.distance_to(foe)+2.4,5.2)
	if d.clock > _spot_till:
		_spot_till = d.clock+dice.randf_range(4.0,8.0)
		var way := (p-foe).normalized().rotated(Vector3.UP,dice.randf_range(-1.2,1.2) if d.clue.stuck > 8.0 else dice.randf_range(-0.3,0.3))
		_spot = foe+way*dice.randf_range(5.0,7.0)
	return _spot


func _guess() -> Dictionary:
	var can := []
	for row: Dictionary in CreatureDirector.encounters():   # (the schools that the rooms up to this one have shown him)
		for school: String in row.get("hints",[]):
			if not school in can and not school in ["life","time"]:   # (a cure, a wait: nobody throws those)
				can.append(school)
		if row.id == boss.cid:
			break
	var with: String = can[dice.randi()%can.size()]
	guesses[with] = int(guesses.get(with,0))+1
	return {"school":with,"size":0.25,"delay":dice.randf_range(0.2,0.8),"mana":20.0,"aim":func() -> Vector3:
		if not is_instance_valid(boss) or not boss.alive:
			return Vector3.INF
		return d.clue.focus() if _ring_seen() else boss.pos()}


func _post() -> Vector3:
	if naive:
		return _led()
	match boss.cid:
		"mana_leech":
			return _dry()
		"wandering_echo":
			if d.course and not d.course.walk.is_empty():
				# (he keeps walking, and never back into his own way)
				var at := Ground._flat(d.player())
				var out := at.normalized() if at.length() > 0.5 else Vector3.RIGHT
				return out.rotated(Vector3.UP,0.55)*5.2
			return Vector3.INF
		"pot_heart":
			return _round_the_tree()
		"devouring_cloud":
			var wall: Dictionary = Ground.of(boss).find("hail_wall")
			if not wall.is_empty():
				return (wall.at as Vector3)+(d.player()-(wall.at as Vector3)).slide(Vector3.UP).limit_length(1.4)
			return Ground._flat(boss.pos())+Ground._flat(d.player()-boss.pos()).normalized()*5.0
		"open_tome":
			if d.Boss.Atlas.folded(boss):
				return Ground._flat(boss.memory.fold.safest_side())
			var turn: Dictionary = Ground.of(boss).find("page_turn")
			var at := Ground._flat(d.player())
			if not turn.is_empty() and d.clock-float(turn.born) > _late(turn.name):
				return Vector3(at.x,0.0,-signf(turn.at.z)*1.6)
			return Vector3(clampf(at.x,-4.5,-1.5),0.0,clampf(at.z,-2.4,2.4))
		"ink_whale":
			return _bait()
		"moth_mother":
			var glare: Dictionary = Ground.of(boss).find("lamp_glare")
			if not glare.is_empty() and d.clock-float(glare.born) > _late(glare.name):
				var best := INF
				var spot := Vector3.INF
				for screen in boss.memory.screens:
					if is_instance_valid(screen):
						var at: Vector3 = d.Boss.Mother.shade_spot(boss,glare,screen)
						var gap := at.distance_to(Ground._flat(d.player()))
						if gap < best:
							best = gap
							spot = at
				return spot
			if not (boss.memory.orbit as Dictionary).is_empty() and not boss.memory.screens.is_empty():
				# He walks with the shadow, a little ahead of it.
				var o: Dictionary = boss.memory.orbit
				var mid: Vector3 = o.mid
				var spot: Vector3 = d.Boss.Mother.shade_spot(boss,o.h,boss.memory.screens[0])
				return mid+(spot-mid).rotated(Vector3.UP,float(o.spin)*0.25)
			if d.Boss.Mother.Acts.act(boss) == 2:
				var c := _candle()
				if c != null and not _candle_seen(c):
					var foot := Ground._flat(c.global_position)
					var spot := foot*0.6
					var gap := INF
					for i in 16:
						var at := foot+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/16.0)*3.0
						var away := at.distance_to(Ground._flat(d.player()))
						if maxf(absf(at.x),absf(at.z)) < EDGE and away < gap and d.projectiles._ray(at+Vector3.UP*1.4,c.global_position+Vector3.UP*0.5).is_empty():
							gap = away
							spot = at
					return spot
			return _ring_post(6.0)
		"mirror_double":
			# While its glass stands he waits with his back to a pane and steps aside at the last moment.
			var near: StaticBody3D = null
			for pane: StaticBody3D in boss.memory.panes:
				if is_instance_valid(pane) and (near == null or pane.global_position.distance_to(d.player()) < near.global_position.distance_to(d.player())):
					near = pane
			if near != null:
				var out := Ground._flat(near.global_position-boss.pos()).normalized()
				return Ground._flat(near.global_position)-out*1.8
			return _ring_post(5.6)
		"forgotten_lecturer":
			var m := boss.memory
			if m.move in ["last_chalk","last_flight"]:
				var side: Vector3 = m.origin.direction_to(m.target).cross(Vector3.UP).normalized()
				if side.z*m.target.z > 0.0:
					side = -side
				return Ground._flat(m.target)+side*2.2
			if (m.seat as Vector3).is_finite():
				return m.seat
			return Vector3(-4.0,0.0,0.0)
	return Vector3.INF


## So far from it, on his own side, drawn toward the middle of the hall when his back is to a wall.
## The torn page nearest to him that he can see and that does not burn yet.
func _leaf() -> Dictionary:
	var out := {}
	var best := INF
	for leaf: Dictionary in boss.memory.leaves:
		if float(leaf.lit) >= 0.0 or boss.age-float(leaf.born) < 0.5:
			continue
		var hit: Dictionary = d.projectiles.raycast(d.hand(),leaf.at+Vector3.UP*0.2)
		var gap: float = leaf.at.distance_to(Ground._flat(d.player()))
		if gap < best and (hit.is_empty() or hit.get("collider") == leaf.node):
			best = gap
			out = leaf
	return out


## The nearest place the ink has left dry.
func _dry() -> Vector3:
	if d.course == null or d.course.tide.is_empty():
		return Vector3.INF
	var at := Ground._flat(d.player())
	if not d.course._wet(at):
		return at
	var best := Vector3.INF
	var least := INF
	for i in 24:
		for far: float in [1.0,2.0,3.0,4.0,5.5,7.0]:
			var spot := at+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/24.0)*far
			if far < least and maxf(absf(spot.x),absf(spot.z)) < EDGE-0.8 and not d.course._wet(spot+(spot-at).normalized()*0.4):
				least = far
				best = spot+(spot-at).normalized()*0.4
	return best


func _candle() -> Area3D:
	var best: Area3D = null
	for c: Area3D in d.Boss.Mother.Acts.lit(boss):
		if best == null or c.global_position.distance_to(d.player()) < best.global_position.distance_to(d.player()):
			best = c
	return best


func _candle_seen(c: Area3D) -> bool:
	var to := c.global_position+Vector3.UP*0.1
	var hit: Dictionary = d.projectiles.raycast(d.hand(),to)
	return hit.is_empty() or hit.get("collider") == c


func _ring_post(far: float) -> Vector3:
	var c := Ground._flat(boss.pos())
	var out := Ground._flat(d.player())-c
	var at := c+out.normalized()*far
	if maxf(absf(at.x),absf(at.z)) > 7.6:
		at = c+out.normalized().slerp((-c).normalized() if c.length() > 0.5 else Vector3.LEFT,0.55).normalized()*far
	return at


## The lid he baits the whale under: once its shadow has stopped he is gone from there.
func _bait() -> Vector3:
	var m := boss.memory
	var Whale = d.Boss.Whale.Acts
	match Whale.act(boss):
		Whale.LEAP:
			if m.mode == "breach":
				# (five steps from it, on the side where the hall is open)
				var lies: Vector3 = Ground._flat(boss.pos())
				var side: Vector3 = lies+(Ground._flat(d.player())-lies).normalized()*5.0
				if absf(side.x) > 10.5 or absf(side.z) > 6.6:
					side = lies+Vector3(-signf(lies.x) if absf(lies.x) > 0.1 else 1.0,0.0,0.35*signf(d.player().z))*5.0
				return side
			# (his back to the wall, five steps from the mouth it comes out of)
			var from: Vector3 = Ground._flat(m.current.global_position)
			var best := Vector3(-4.6,0.0,0.0)
			var gain := -INF
			for i in 24:
				var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/24)
				var wall: Dictionary = d.projectiles._ray(from+Vector3.UP*1.3,from+way*13.0+Vector3.UP*1.3)
				if wall.is_empty():
					continue
				var at: Vector3 = Ground._flat(wall.position)-way*2.2
				var k := -at.distance_to(Ground._flat(d.player()))
				if at.distance_to(from) > 2.6 and k > gain:
					gain = k
					best = at
			return best
		Whale.FLOOD,Whale.CIRCLE:
			if not m.get("flooded",false):
				return Vector3(-4.6,0.0,0.0)
			var isle: Vector3 = m.islands[0].at
			for island: Dictionary in m.islands:
				if (island.at as Vector3).distance_to(d.player()) < isle.distance_to(d.player()):
					isle = island.at
			var after: Dictionary = Ground.of(boss).find("whale_hunt")
			if Whale.act(boss) == Whale.CIRCLE or m.mode == "breach" or m.ices.is_empty() or not after.is_empty() and Ground.eta(after) <= float(after.lock)-0.05:
				return isle
			return m.ices.back().at
	if m.pools.size() > 1:
		return Vector3(-4.6,0.0,0.0)
	var hunt: Dictionary = Ground.of(boss).find("whale_hunt")
	var lid := Vector3.INF
	for pool: Area3D in m.all_pools:
		if not pool in m.pools and (not lid.is_finite() or Ground._flat(pool.global_position).distance_to(d.player()) < lid.distance_to(d.player())):
			lid = Ground._flat(pool.global_position)
	if not hunt.is_empty() and Ground.eta(hunt) <= float(hunt.lock)-0.05:
		return Vector3(-4.6,0.0,0.0)
	return lid


func clear_shot(at: Vector3) -> bool:
	var hit: Dictionary = d.projectiles.raycast(d.hand(),at)
	return hit.is_empty() or hit.get("actor") == boss and String(hit.get("part","")) in ["glass_pot","heart"]


func _round_the_tree() -> Vector3:
	var m := boss.memory
	var c := Vector3(m.crown.x,0,m.crown.z)
	if m.stage == 0:
		# In front of the root that the light shows, by the way round the tree.
		var from := (d.player()-c).slide(Vector3.UP).normalized()
		var at: Vector3 = d.clue.focus()
		var turn := from.signed_angle_to((at-c).slide(Vector3.UP).normalized(),Vector3.UP) if at.is_finite() else 0.0
		return c+from.rotated(Vector3.UP,0.0 if absf(turn) < 0.35 else signf(turn)*minf(absf(turn),0.6))*6.4
	# On the side where the jar hangs, by the shorter way round.
	var jar := (boss.part_target("glass_pot")-c).slide(Vector3.UP).normalized()
	var me := (d.player()-c).slide(Vector3.UP)
	var ang := me.normalized().signed_angle_to(jar,Vector3.UP)
	if absf(ang) < 0.75:
		return c+me.normalized()*5.4
	return c+me.normalized().rotated(Vector3.UP,signf(ang)*0.5)*5.0


## A spell is sent when its mark can be seen, not into whatever stands between.
var _sees := Callable()
func plan(director: CreatureDirector) -> Dictionary:
	_sees = Callable()
	if naive:
		return _guess() if boss != null and is_instance_valid(boss) and boss.alive else {}
	var out := _plan(director)
	if out.has("aim") and out.has("school"):
		var aim: Callable = out.aim
		_sees = func() -> bool:
			if not is_instance_valid(boss) or not boss.alive:
				return true
			var at: Vector3 = aim.call()
			if not at.is_finite():
				return false
			var hit: Dictionary = d.projectiles.raycast(d.hand(),at+d.hand().direction_to(at)*0.3)
			return hit.is_empty() or (hit.position as Vector3).distance_to(at) < 0.9 or hit.get("actor") != null
		if boss.cid == "pot_heart" and boss.memory.stage > 0:
			_sees = func() -> bool: return not is_instance_valid(boss) or not boss.alive or clear_shot(boss.part_target("glass_pot" if boss.memory.stage == 1 else "heart"))
		out.release_when = _sees
	return out


## What he draws now ({}: what the old lesson plan says).
func _plan(_d: CreatureDirector) -> Dictionary:
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		return {}
	match boss.cid:
		"pot_heart":
			var m := boss.memory
			if m.stage == 0:
				if boss.age < float(m.reel_until):
					return {"wait":0.05}
				# (the nearest one that still drinks: what the light shows him)
				var tip := func() -> Vector3: return d.clue.focus() if is_instance_valid(boss) and boss.memory.stage == 0 else Vector3.INF
				if not m.get("loose",[]).is_empty():
					return {"school":"earth","aim":tip,"delay":0.1,"size":0.25,"mana":18.0}
				return {"school":"telekinesis","aim":tip,"delay":0.2,"size":0.25,"mana":56.0}
			var part := "glass_pot" if m.stage == 1 else "heart"
			var c0 := Vector3(m.crown.x,0,m.crown.z)
			if absf((d.player()-c0).slide(Vector3.UP).signed_angle_to((boss.part_target("glass_pot")-c0).slide(Vector3.UP),Vector3.UP)) > 1.0:
				return {"wait":0.03}
			if (boss.memory.life.doing() if boss.memory.has("life") else "") == "turning" or float(m.guard_at)-boss.age < 0.9 or not clear_shot(boss.part_target("glass_pot" if m.stage == 1 else "heart")):
				return {"wait":0.03}
			return {"school":"earth" if m.stage == 1 else "fire","size":0.25,"delay":0.15,"mana":16.0,
				"aim":func(): return boss.part_target(part) if is_instance_valid(boss) and boss.alive else Vector3.INF}
		"devouring_cloud":
			var Storm = d.Boss.Storm.Acts
			var part: int = Storm.act(boss)
			if part != Storm.EYE:
				var mark := boss
				for other: Creature in d.active:
					if other.alive and other.memory.hungry:
						mark = other
				if boss.age < float(boss.memory.recover_until):
					return {"wait":0.05}
				var with := "earth"
				if mark.memory.hungry and part == Storm.HEAVY:
					with = "fire"
				elif mark.memory.hungry and part == Storm.TWINS:
					with = "fire" if mark.memory.ate != "fire" else "earth"
				elif part == Storm.LAST:
					var calm: Dictionary = Ground.of(mark).find("hail_wall")
					if calm.is_empty() or Ground._flat(d.player()).distance_to(calm.at) > float(calm.r0)-0.1:
						return {"wait":0.05}
				return {"school":with,"size":0.23,"delay":0.1,"mana":17.0 if mark.memory.hungry else 36.0,
					"aim":func(): return mark.pos() if is_instance_valid(mark) and mark.alive else Vector3.INF}
			var c := boss
			for other: Creature in d.active:
				if other.alive and other.memory.hungry:
					c = other
			if not c.memory.hungry:
				return {"wait":0.05}
			var wall: Dictionary = Ground.of(c).find("hail_wall")
			if not wall.is_empty() and Ground._flat(d.player()).distance_to(wall.at) > float(wall.r0)-0.3:
				return {"wait":0.05}
			var action: Dictionary = {"seed":17,"comma_s":0.55,"size":0.23,"speed":1.20,"noise":0.25,"mana":41.0}
			action.merge({"school":"fire","payload":"water","aim":c.pos,"delay":0.1})
			return action
		"open_tome":
			var m := boss.memory
			var Tome = d.Boss.Atlas.Acts
			if m.stage == 0 and m.burn_until <= 0.0 and (Tome.act(boss) == Tome.PAGES or Tome.act(boss) == Tome.LAST and not d.Boss.Atlas.ribbon_out(boss) and m.leaves.size() > int(Tome.cfg().bare)) and not d.Boss.Atlas.folded(boss):
				var leaf := _leaf()
				if leaf.is_empty():
					return {"wait":0.04}
				return {"school":"fire","aim":func(): return leaf.node.global_position+Vector3.UP*0.2 if is_instance_valid(leaf.node) else Vector3.INF,"delay":0.05,"size":0.25,"mana":18.0}
			if m.stage == 0 and Tome.act(boss) in [Tome.CLAP,Tome.CLOSING] and not d.Boss.Atlas.folded(boss):
				if Tome.clapping(boss) and float(m.clap.age) > _late("board_clap")*0.5:
					return {"school":"earth","aim":func(): return boss.pos() if is_instance_valid(boss) and Tome.clapping(boss) else Vector3.INF,"delay":0.02,"size":0.25,"mana":18.0}
				return {"wait":0.03}
			if d.Boss.Atlas.folded(boss) or m.stage == 0 and (m.burn_until > 0.0 or not d.Boss.Atlas.ribbon_out(boss)):
				return {"wait":0.04}
			if m.stage == 0:
				return {"school":"fire","aim":func(): return d.Boss.Atlas.ribbon(boss),"delay":0.1,"size":0.25,"mana":18.0}
			return {"school":"earth","aim":func(): return d.Boss.Atlas.cover(boss),"size":0.28,"delay":0.1,"mana":20.0}
		"ink_whale":
			var m := boss.memory
			var mark := func() -> Vector3:
				return d.Boss.Whale.aim(boss) if is_instance_valid(boss) and boss.alive else Vector3.INF
			var Whale = d.Boss.Whale.Acts
			var part: int = Whale.act(boss)
			if part != Whale.LID:
				if Whale.helpless(boss) and not m.scored:
					return {"school":"earth","aim":mark,"delay":0.1,"size":0.27,"mana":20.0}
				if not m.get("flooded",false) or part == Whale.LEAP or m.mode == "breach":
					return {"wait":0.04}
				if part == Whale.FLOOD and m.ices.is_empty():
					return {"school":"ice","delay":0.1,"size":0.27,"mana":20.0,"aim":func() -> Vector3:
						if not is_instance_valid(boss) or not boss.alive or m.islands.is_empty():
							return Vector3.INF
						var isle: Dictionary = m.islands[0]
						for island: Dictionary in m.islands:
							if (island.at as Vector3).distance_to(d.player()) < (isle.at as Vector3).distance_to(d.player()):
								isle = island
						return (isle.at as Vector3)+Vector3(float(isle.r)+1.1,0.05,0.0)}
				if part == Whale.CIRCLE and m.ices.is_empty():
					return {"school":"ice","delay":0.05,"size":0.27,"mana":20.0,"aim":func() -> Vector3:
						return Whale.ring_at(boss,float(m.ring)+float(m.way)*1.1)+Vector3.UP*0.05 if is_instance_valid(boss) and boss.alive and m.has("ring") else Vector3.INF}
				return {"wait":0.04}
			if m.pools.size() > 1:
				return {"school":"ice","aim":mark,"delay":0.1,"size":0.27,"mana":20.0}
			if d.Boss.Whale.dazed(boss) and not m.scored:
				return {"school":"earth","aim":mark,"delay":0.1,"size":0.27,"mana":20.0}
			return {"wait":0.04}
		"moth_mother":
			var act: int = d.Boss.Mother.Acts.act(boss)
			if act == 2:
				var c := _candle()
				if c != null and _candle_seen(c) and Ground.of(boss).find("lamp_glare").is_empty():
					return {"school":"water","aim":func(): return c.global_position+Vector3.UP*0.1 if is_instance_valid(c) else Vector3.INF,"delay":0.05,"size":0.25,"mana":18.0}
				return {"wait":0.04}
			if act == 0:
				if d.Boss.Mother.low(boss) and boss.age >= boss.memory.guard_until:
					return {"school":"earth","aim":func(): return d.Boss.Mother.aim(boss),"delay":0.05,"size":0.25,"mana":18.0}
				return {"wait":0.04}
			if d.Boss.Mother.opening(boss) and d.Boss.Mother.low(boss) and boss.age >= boss.memory.guard_until:
				return {"school":"water","aim":func(): return d.Boss.Mother.aim(boss),"delay":0.05,"size":0.25,"mana":18.0}
			return {"wait":0.04}
		"mirror_double":
			if d.Boss.Prism.stuck(boss) and boss.age >= boss.memory.cool_until:
				var school := "earth"
				if d.Boss.Prism.Acts.wears(boss):
					for other: String in ["earth","fire","ice","lightning"]:
						if not other in d.Boss.Prism.Acts.worn(boss):
							school = other
							break
				return {"school":school,"aim":func(): return d.Boss.Prism.aim(boss),"delay":0.05,"size":0.27,"mana":18.0}
			return {"wait":0.04}
		"forgotten_lecturer":
			var m := boss.memory
			if m.move != "lesson" or not d.Boss.Lecturer.seated(boss,d.player()):
				return {"wait":0.04}
			return {"school":m.lesson,"payload":m.payload,"size":0.25,"delay":0.05,"mana":18.0,
				"aim":func(): return d.Boss.Lecturer.aim(boss)}
	return {}
