extends RefCounted
## The Heart of the Pot is opened three times (docs/tech/boss_fights.md; numbers in living_bosses.json pot_heart.acts). One law
## for all of it: strike what glows.
##   1  one root torn out lets it thirst: break its jar, hit its heart. It holds still and nothing hides.
##   2  it drinks through two roots, and turns its heart behind its trunk: go round it.
##   3  its last stand: it closes a crown of thorns over its bare heart while its roots sweep. Burn the crown open.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const UP := Vector3.UP
const THORN := Color("5a2a4a")
const TIP := Color("c8f05a")
const EMBER := Color("ff8a32")
const SEAM := Color("ffb23e")
const GOLD := Color("ffc24a")


static func cfg() -> Dictionary:
	return Ground.cfg("pot_heart").acts


## Only the story's own tree (tests of its body hold its will, or set memory.plain).
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and a.memory.has("beat") and is_finite(float(a.memory.beat_at)) \
		and a.director.difficulty != "hard" and not a.memory.get("plain",false)


## Roots it can still drink through once this one is out: 0, and it thirsts.
static func drinks(a: Creature, slot: int) -> bool:
	if not on(a):
		return false
	var need: Array = cfg().roots
	a.memory.torn = int(a.memory.get("torn",0))+1
	if int(a.memory.torn) >= int(need[mini(int(a.memory.heart_hits),need.size()-1)]):
		a.memory.torn = int(a.memory.torn)-1   # (the last one may still find its way back into the floor)
		return false
	# It clutches at the floor with the rest, and tears two of them half out itself, on its other sides: any bolt does for those.
	a.memory.loose = (a.memory.get("loose",[]) as Array).filter(func(i: int) -> bool: return i != slot)
	for off: int in [2,4,3,1,5]:
		var other := (slot+off)%(a.memory.anchors as Array).size()
		if not other in a.memory.spent and not other in a.memory.loose and a.memory.loose.size() < int(cfg().loosened):
			a.memory.loose.append(other)
	return true


## What burns its thorns.
static func burns(school: String, payload: String) -> bool:
	return (cfg().burn_with as Array).any(func(s: String) -> bool: return s in [school,payload])


# ------------------------------------------------------------------------------------------------------------- the one law
# Strike what glows. The right school does it in one blow, any other one in two, and the first of the two is seen: a root hangs
# half out of the floor, the glass has cracks, half of the thorns are gone. Nothing that he has begun is taken back.

## What lifts a root out in one blow.
static func lifts(school: String, payload: String, form: String) -> bool:
	return "levitation" in [school,payload] or "telekinesis" in [school,payload] or "air" in [school,payload] and form == "burst"


## A blow of any spell on a root. `serial`: the cast; the rest of the same cast is not a second blow.
static func root_blow(a: Creature, slot: int, spec: SpellSpec, serial := 0) -> void:
	var m := a.memory
	if m.stage != 0 or slot in m.spent:
		return
	if lifts(spec.subject,spec.payload,spec.form) or slot in m.get("loose",[]) and (serial <= 0 or serial != int(m.get("loose_by",-1))):
		a.director.Boss.Green._lift(a,slot)
	elif not slot in m.get("loose",[]):
		m.loose = m.get("loose",[])+[slot]
		m.loose_by = serial
		a.director.flash(m.anchors[slot].global_position,GOLD,0.5)
		a.director.cue(a,"hit")
		_crack(a,"world.wood_hit")


## It thirsts: the others that hung half out sink back, and are whole again when it drinks.
static func sunk(a: Creature) -> void:
	for slot: int in a.memory.get("loose",[]):
		if slot != int(a.memory.lifted):
			a.director.Boss.Green._set_lift(a.memory.anchors[slot],0.0)
	a.memory.loose = []


static func _crack(a: Creature, name_: String) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(name_,a.pos())


## The jar has taken one blow of the wrong school: it is cracked, and stays so.
static func cracked(a: Creature) -> void:
	a.memory.thin = true
	_seams(a)
	a.director.cue(a,"hit")


# ---------------------------------------------------------------------------------------------------------- the next step

## The way round the trunk from `from` to where `at` can be struck: floor points, and none when nothing stands between.
static func way(a: Creature, from: Vector3, at: Vector3, root := false) -> Array:
	var row: Dictionary = cfg().way
	var c := Ground._flat(a.memory.crown)
	var me := Ground._flat(from)-c
	var to := Ground._flat(at)-c
	var turn := me.signed_angle_to(to,UP)
	if open_line(a,at) and Ground._flat(from).distance_to(Ground._flat(at)) > float(row.near_m):
		return []
	# Where he has it before him: in front of the glass, or a few steps out from the root (beside it, by the wall).
	var stand := _stand(a,c,at) if root else _fore(a,c,at)
	if Ground._flat(from).distance_to(stand) < float(row.off_m):
		a.memory.there = a.age   # (there is no better place: whatever can pass from here is a shot)
	var points := []
	var steps := ceili(absf(turn)/deg_to_rad(float(row.step_deg)))
	for i in range(1,steps):
		points.append(c+me.normalized().rotated(UP,turn*i/steps)*lerpf(maxf(me.length(),float(row.ring_m)),float(row.ring_m),float(i)/steps))
	points.append(stand)
	return _round(a,Ground._flat(from),points)


## The place before its glass or its heart. The root it lifted, or a bench, may lie right there: his wand would be inside it and
## the spell would end where it began. Then it is a few steps beside that, where a wand held low has the heart before it.
static func _fore(a: Creature, c: Vector3, at: Vector3) -> Vector3:
	var m := a.memory
	var was: Array = m.get("fore",[-INF,Vector3.INF,0.0])
	var row: Dictionary = cfg().way
	var out := (Ground._flat(at)-c).normalized()
	var turn := float(was[2])
	if a.age-float(was[0]) >= 0.5 or a.age < float(was[0]) or at.distance_to(was[1]) >= 0.3:
		var spells = a.director.projectiles
		for deg: float in [turn]+(row.fore_deg as Array):
			var side := out.rotated(UP,deg_to_rad(deg))
			var wand := c+side*(float(row.ring_m)-0.9)+UP*0.6
			if _meets(a,spells._sweep(wand,at-wand,float(row.fist_m),spells._parts(a.director.wizard.f),false)):
				turn = deg
				break
		m.fore = [a.age,at,turn]
	return c+out.rotated(UP,deg_to_rad(turn))*float(row.ring_m)


## A bench or a thorn hedge stands in the first steps of that way: the arrow leads past its end, not into it.
static func _round(a: Creature, from: Vector3, points: Array) -> Array:
	var m := a.memory
	var was: Array = m.get("detour",[-INF,Vector3.INF,Vector3.INF])
	var side: Vector3 = was[1]
	if a.age < float(was[0]) or a.age-float(was[0]) > float(cfg().way.detour_s) or from.distance_to(was[2]) > 0.5 \
			or side.is_finite() and from.distance_to(side) < 0.35:
		side = Vector3.INF
		if not _walks(a,from,points[0]):
			var least := INF
			for i in 16:
				for far: float in [1.0,1.8,2.8,3.8]:
					var p := from+Vector3.FORWARD.rotated(UP,TAU*i/16.0)*far
					var long := far+p.distance_to(points[0])
					if long < least and maxf(absf(p.x),absf(p.z)) < float(cfg().way.edge_m)+0.3 and _walks(a,from,p) and _walks(a,p,points[0]):
						least = long
						side = p
		m.detour = [a.age,side,from]
	return [side]+points if side.is_finite() else points


static func _walks(a: Creature, from: Vector3, to: Vector3) -> bool:
	var beside := from.direction_to(to).cross(UP)*0.3
	return [beside,-beside].all(func(o: Vector3) -> bool: return a.director.projectiles._ray(from+o+UP*0.5,to+o+UP*0.5).is_empty())


## A place a few steps from a root from which nothing hides it (the greenhouse has beds and benches): outside it first, then
## beside it.
static func _stand(a: Creature, c: Vector3, at: Vector3) -> Vector3:
	var m := a.memory
	var was: Array = m.get("stand",[-INF,Vector3.INF,Vector3.INF])
	if a.age-float(was[0]) < 0.5 and a.age >= float(was[0]) and at.distance_to(was[1]) < 0.3:
		return was[2]
	var out := (Ground._flat(at)-c).normalized()
	var best := Vector3.INF
	for deg: float in [0.0,45.0,-45.0,90.0,-90.0,130.0,-130.0]:
		var p := Ground._flat(at)+out.rotated(UP,deg_to_rad(deg))*float(cfg().way.root_m)
		if maxf(absf(p.x),absf(p.z)) > float(cfg().way.edge_m):
			continue
		# (a spell is as wide as a fist: a bench close to the line would take it)
		var side := (at-p).cross(UP).normalized()*float(cfg().way.wide_m)
		if [Vector3.ZERO,side,-side].all(func(o: Vector3) -> bool:
				var hit: Dictionary = a.director.projectiles.raycast(p+o+UP*1.2,at+o*0.5)
				return _reaches_root(m,hit)):
			best = p
			break
	if not best.is_finite():
		best = Ground._flat(at)+out*float(cfg().way.root_m)
	m.stand = [a.age,at,best]
	return best


## Use the same shot for the trellis and the way round the tree. Recheck
## immediately on an opening, a new target or a quick move of the wand.
static func _contact(a: Creature, at: Vector3, spare := 0.0) -> Dictionary:
	var m := a.memory
	var hand: Vector3 = a.director.hand()
	var kept := "clear" if spare == 0.0 else "clear_room"   # (both are asked in the same step, by the vines and by the words)
	var was: Array = m.get(kept,[])
	if not was.is_empty() and was[3] == m.stage and a.age >= float(was[0]) and a.age-float(was[0]) < float(cfg().way.look_s) \
			and at.distance_to(was[1]) < 0.3 and hand.distance_to(was[4]) < 0.3:
		return was[2]
	var wand := hand
	if m.stage == 0:
		wand.y = minf(hand.y,a.director.player().y-0.3)   # (pointed at a root by his feet it hangs much lower than when he rests it)
	var hit: Dictionary = line(a,wand,at,float(cfg().way.root_fist_m if m.stage == 0 else cfg().way.fist_m),spare).hit
	m[kept] = [a.age,at,hit,m.stage,hand]
	return hit


## The way of a spell as wide as `r` from his hand to the marked place: it has a body, a bench close beside the line takes it
## where a thin ray would pass. Straight if it can; else a lob over what lies low between them (`over`: the highest it goes above
## the straight line). A wand pointed at a low root hangs a hand above the floor among the chips he has just made, so the way
## may begin lift_m higher. {from, to, over, hit, open}; boss_clue.gd sends what he lets go inside the ring along it.
## `spare`: room it must leave on every side besides (the tree leans and sways while the spell is on its way).
static func line(a: Creature, hand: Vector3, at: Vector3, r: float, spare := 0.0) -> Dictionary:
	var spells = a.director.projectiles
	var own: Array = spells._parts(a.director.wizard.f)
	var to := Vector3(at.x,maxf(at.y,r+0.1),at.z)
	var low := Vector3(hand.x,maxf(hand.y,r+0.25),hand.z)
	var first := {}
	for go: Array in [[0.0,0.0],[1.0,0.0],[1.0,0.35],[1.0,0.7],[1.0,1.0]]:
		var from := low+UP*float(cfg().way.lift_m)*float(go[0])
		var over := float(cfg().way.over_m)*float(go[1])
		if over > 0.0 and a.memory.stage > 0:
			break   # (over a dead root, not over the tree: to its heart he has to come round)
		var legs := 1 if over == 0.0 else 8
		var hit := {}
		var was := from
		for k in legs:
			var u := float(k+1)/legs
			var p := from.lerp(to,u)+UP*4.0*over*u*(1.0-u)
			var clear := UP*spare if a.memory.stage == 0 else Vector3.ZERO   # (the room is over the floor, not in it)
			hit = spells._sweep(was+clear,p-was,r+spare,own,false)
			if not hit.is_empty():
				break
			was = p
		var out := {"from":from,"to":to,"over":over,"hit":hit,"open":_meets(a,hit)}
		if out.open:
			return out
		if first.is_empty():
			first = out
	return first


static func _reaches_root(m: Dictionary, hit: Dictionary) -> bool:
	var slot := int(m.get("clue_slot",-1))
	return hit.is_empty() or (slot >= 0 and hit.get("collider") == m.anchors[slot])


static func _clear(a: Creature, at: Vector3, spare := 0.0) -> bool:
	return _meets(a,_contact(a,at,spare))


static func _meets(a: Creature, hit: Dictionary) -> bool:
	if hit.is_empty():
		return true
	# A long shaft may catch the shot well before its tip. A bench, dead
	# root or trunk can catch it right next to the mark and still block it.
	var m := a.memory
	if m.stage == 0:
		return _reaches_root(m,hit)
	return hit.get("actor") == a and (hit.get("part") == "heart" or (m.stage == 1 and hit.get("part") == "glass_pot"))


## The same, held steady: the jar swings in and out behind the edge of the trunk, and words that change with every swing
## cannot be followed. A new target or a new state is judged at once, and while
## it swings its heart away from him what closes stays closed: the words say so in the same moment.
## A shot that would graze the trunk is not promised: the words come only when it has room_m to spare on every side, because the
## tree leans while the spell flies. Once it has turned its heart away he is led on until he has it
## well before him (clear_deg), not told to strike at the first gap beside the trunk and to walk on again a moment later; and as
## long as it is turning, what has closed stays closed. Once they have come they hold as long as a shot can still pass.
## (He is never led on past a shot that stays free: _long_free.) From
## farther than far_m nothing is promised: half a second later, when the spell arrives, the jar is somewhere else.
static func open_line(a: Creature, at: Vector3) -> bool:
	var m := a.memory
	var key := [int(m.stage),int(m.get("clue_slot",-1)) if m.stage == 0 else -1,String(m.get("guard","")) == "turn"]
	var s: Dictionary = m.get("sight",{})
	var kept: bool = s.get("key") == key and s.open or a.age-float(m.get("there",-INF)) < 0.5
	var far := Ground._flat(a.director.player()).distance_to(Ground._flat(at))
	kept = kept or _long_free(a,at,far,key)
	var now: bool = far < float(cfg().way.far_m)+(1.5 if kept else 0.0) and _clear(a,at,0.0 if kept else float(cfg().way.room_m)) and (kept or int(m.get("turns",0)) == 0 or m.stage == 0 or _before(a,at))
	if key[2] and s.get("key") == key and not s.open:
		now = false
	if s.get("key") != key or a.age < float(s.at) or now == s.open:
		m.sight = {"key":key,"open":now,"at":a.age}
	elif s.open and key[2] or a.age-float(s.at) >= float(cfg().way.lose_s if s.open else cfg().way.gain_s):
		m.sight = {"key":key,"open":now,"at":a.age}
	return m.sight.open


## He is led on to a better place only as long as he needs it: a shot that has had its full room for give_s without a break is a
## shot, though the heart is still half round the trunk from him. Not while the tree is turning it away.
static func _long_free(a: Creature, at: Vector3, far: float, key: Array) -> bool:
	var m := a.memory
	var was: Dictionary = m.get("free",{})
	if key[2] or far >= float(cfg().way.far_m) or not _clear(a,at,float(cfg().way.room_m)):
		m.free = {}
		return false
	var what := int(key[1])   # (the jar, the thorns over its heart and the heart hang in one place: one clock for the three)
	if was.get("key") != what or a.age < float(was.at):
		m.free = {"key":what,"at":a.age}
		return false
	return a.age-float(was.at) >= float(cfg().way.give_s)


static func _before(a: Creature, at: Vector3) -> bool:
	var c := Ground._flat(a.memory.crown)
	return absf((Ground._flat(a.director.player())-c).signed_angle_to(Ground._flat(at)-c,UP)) < deg_to_rad(float(cfg().way.clear_deg))


## It has hidden its heart from him and he has to run: that is his time, not its. The opening waits for him, up to a bound.
static func waits(a: Creature, dt: float) -> void:
	var m := a.memory
	if not on(a) or m.stage == 0 or float(m.get("owed",0.0)) <= 0.0 or open_line(a,a.part_target("heart")):
		return
	m.owed = float(m.owed)-dt
	if m.lifted >= 0:
		m.thirst_until += dt
	if m.stage == 2:
		m.regrow_until += dt


## The root that is nearest to him on his way round, of those that still drink. One that hangs half out comes first.
static func root_next(a: Creature) -> int:
	var m := a.memory
	var c := Ground._flat(m.crown)
	var me := Ground._flat(a.director.player())-c
	var best := INF
	var slot := -1
	for i in (m.anchors as Array).size():
		if i in m.spent:
			continue
		var cost := absf(me.signed_angle_to(Ground._flat(m.anchors[i].global_position)-c,UP))
		if i in m.get("loose",[]):
			cost -= float(cfg().way.loose_first)
		if i == int(m.get("clue_slot",-1)):
			cost -= 0.12   # (the light does not jump between two of them)
		if cost < best:
			best = cost
			slot = i
	m.clue_slot = slot
	return slot


static func root_at(a: Creature, slot: int) -> Vector3:
	var p: Vector3 = a.memory.anchors[slot].global_position
	var up := float(cfg().loose_m) if slot in a.memory.get("loose",[]) else 0.0
	return p+Ground._flat(Vector3(a.memory.crown)-p).normalized()*0.5+UP*(0.12+up*0.8)


## The tree's next step, from its own state (boss_clue.gd). The strip, its glyph, the ring, the thread and the tree's own glow
## read this and nothing else.
static func next(a: Creature) -> Dictionary:
	var m := a.memory
	var d = a.director
	var Clue = d.Clue
	var need: Array = cfg().roots
	var roots := int(need[mini(int(m.heart_hits),need.size()-1)]) if on(a) else 1
	var out := {}
	var pod = m.get("pod")
	if m.stage == 0:
		var slot := root_next(a)
		if slot < 0:
			return {}
		var school: String = Clue.known(d,["telekinesis","levitation","earth","air"])
		if slot in m.get("loose",[]) and Clue.known(d,["earth"]) != "":
			school = "earth"   # a loose shaft only needs an ordinary Bolt
		out = Clue.row("root","Tear out a glowing root.",school if school != "" else "earth",root_at(a,slot),{"any":true,"slot":slot,"wide":0.5})
		if school == "air":
			out.bolt = false
	elif m.stage == 1:
		var frozen: bool = a.age < float(m.frost_until)
		# The nearest cell of the hollow jar can jump across its surface as
		# it swings. Aim through its centre. The intact glass stops the shot.
		out = Clue.row("jar","Earth Bolt: shatter the glass.","earth",a.part_target("heart"),
			{"any":true,"until":float(m.thirst_until),"span":float(m.thirst_until)-float(m.thirst_from),"wide":0.8,"out":0.75,"open":true,"frozen":frozen})
	elif crowned(a):
		out = Clue.row("crown","Burn the thorns off the heart.","fire",a.part_target("heart"),
			{"any":true,"until":float(m.regrow_until),"span":float(m.regrow_until)-float(m.crown_at),"wide":0.75,"out":0.85})
	else:
		out = Clue.row("heart","Strike the open heart with any spell!","earth",a.part_target("heart"),
			{"any":true,"until":float(m.regrow_until),"span":float(m.regrow_until)-float(m.bare_from),"wide":0.6,"out":0.6,"open":true})
	# The trellis can hide the jar while the next root is on this side
	# of it. Ask for a Fire Bolt only if the wood blocks this shot.
	if is_instance_valid(pod) and not pod.airborne and is_instance_valid(pod.screen) \
			and _contact(a,out.at).get("collider") == pod.screen:
		out = Clue.row("vines","Go around the vines or burn them with a Fire Bolt.","fire",pod.focus())
	if out.id in ["root","jar","crown","heart"]:
		out.via = way(a,d.player(),out.at,out.id == "root")
		if not (out.via as Array).is_empty():
			out.stand = out.via.back()
			if out.id != "root":
				out.say = "Go round the tree: its heart hangs behind it."
				out.id += "_behind"
	out.done = [int(m.heart_hits),(m.spent as Array).size(),int(m.lifted) >= 0,(m.get("loose",[]) as Array).size(),thin(a),
		int(m.stage),not crowned(a),int(m.get("crown_worn",0)),a.age < float(m.frost_until),not is_instance_valid(pod)]
	out.parts = [int(m.get("torn",0)) if m.stage == 0 else roots,roots]
	return out


## What glows on the tree is what can be struck now: the living roots while it drinks, the glass while it thirsts, the heart
## while it is open. Everything else is dark. (The jar and the heart themselves: CreatureVisual reads memory.lit.)
static func light(a: Creature) -> void:
	var m := a.memory
	m.lit = "roots" if m.stage == 0 else "glass_pot" if m.stage == 1 else "" if crowned(a) else "heart"
	if a.director.yard.headless:
		return
	for i in (m.anchors as Array).size():
		if i in m.spent:
			continue
		var on_ := 1.0 if m.stage == 0 else 0.0
		for row: Array in m.anchors[i].get_meta("veins",[]):
			# Its sap runs inward, to the trunk: what glows is what it drinks through.
			row[0].emission_energy_multiplier = on_*float(row[1])*(0.35+1.15*maxf(0.0,sin(a.age*5.0-float(row[2])*2.2)))


# ------------------------------------------------------------------------------------------------------- what he keeps
# He opened it and was too slow for the heart: that work is not lost (Guy, 25 Dec). The glass that grows back is a thin skin with
# amber seams, which bursts by itself as soon as it thirsts again; a crown that has burnt does not close a second time.

## It found its way back into the floor before he had broken the glass: it is drier for it, and thirsts longer the next time.
static func outlasted(a: Creature) -> void:
	if on(a):
		a.memory.dry = mini(int(a.memory.get("dry",0))+1,int(Ground.cfg("pot_heart").dry_most))


## How long it thirsts: longest the first time.
static func thirst(a: Creature, plain: float) -> float:
	var row: Array = cfg().thirst_s
	return float(row[mini(int(a.memory.heart_hits),row.size()-1)]) if on(a) else plain


static func drier(a: Creature) -> float:
	return int(a.memory.get("dry",0))*float(Ground.cfg("pot_heart").dry_s) if on(a) else 0.0


static func thin(a: Creature) -> bool:
	return bool(a.memory.get("thin",false))


static func regrown(a: Creature) -> void:
	if not on(a):
		return
	var m := a.memory
	m.thin = true
	_seams(a)


## Amber cracks all over the glass: the next blow, or the next thirst, breaks it.
static func _seams(a: Creature) -> void:
	var m := a.memory
	if a.director.yard.headless:
		return
	if not is_instance_valid(m.get("seams")):
		m.seams = VoxelShape.new()
		a.visual.carry(m.seams,"glass_pot",a.visual._pivot("glass_pot"))
		var out := []
		var half: Vector3 = (a.visual._parts[a.visual._names.find("glass_pot")] as MeshInstance3D).get_aabb().size*0.5
		# Forked cracks: each runs down the belly in short slanting strokes, and half of them throw off a branch.
		for i in 6:
			var turn := TAU*(i+0.13*sin(i*5.1))/6.0
			var side := 0.0
			for j in 34:
				var u := j/33.0
				side += 0.055*(1.0 if posmod(int(j/5.0)+i,3) != 1 else -1.3)
				var belly := lerpf(0.66,1.0,sin(PI*clampf(u*1.15,0.0,1.0)))+0.02
				out.append([Vector3(cos(turn+side)*half.x*belly,lerpf(0.66,-0.84,u)*half.y,sin(turn+side)*half.z*belly),0.062-0.026*u,SEAM,1.5,0.0])
				if i%2 == 0 and j > 11 and j < 21:
					var off := side-0.075*(j-11)
					out.append([Vector3(cos(turn+off)*half.x*belly,lerpf(0.66,-0.84,u)*half.y,sin(turn+off)*half.z*belly),0.045,SEAM,1.5,0.0])
		m.seams.set_cubes(out)
	m.seams.visible = true


## A blow on the heart: whatever he had kept is spent, and the glass after it is whole.
static func struck(a: Creature) -> void:
	a.memory.thin = false
	a.memory.crown_down = false
	a.memory.crown_worn = 0
	a.memory.dry = 0
	if is_instance_valid(a.memory.get("seams")):
		a.memory.seams.visible = false


# ------------------------------------------------------------------------------------------------------------ the crown

static func crowned(a: Creature) -> bool:
	return bool(a.memory.get("crowned",false))


## Its glass is gone. In its last stand the thorns close over the heart before he can strike it.
static func bared(a: Creature) -> void:
	var m := a.memory
	if is_instance_valid(m.get("seams")):
		m.seams.visible = false
	if not on(a) or int(m.heart_hits) < int(cfg().goal)-1 or m.get("crown_down",false):
		return
	m.crowned = true
	m.crown_at = a.age
	m.burnt_at = INF
	m.regrow_until = maxf(float(m.regrow_until),a.age+float(cfg().crown_s))
	a.director.cue(a,"windup")
	if SoundDirector.current != null:
		SoundDirector.current.play("world.wood_hit",a.pos())
	if a.director.yard.headless:
		return
	if not is_instance_valid(m.get("thorns")):
		m.thorns = VoxelShape.new()
		a.visual.carry(m.thorns,"heart",a.visual._pivot("heart"))
	paint(a)


## A spell reaches the crowned heart. Returns whether the thorns took it: fire opens them, anything else tears half of them off.
static func shields(a: Creature, school: String, payload: String, at: Vector3) -> bool:
	var m := a.memory
	if not crowned(a):
		return false
	m.crown_worn = int(m.get("crown_worn",0))+1
	if burns(school,payload) or int(m.crown_worn) > 1:
		m.crowned = false
		m.crown_down = true
		m.burnt_at = a.age
		m.bare_from = a.age
		m.regrow_until = a.age+maxf(float(m.regrow_until)-a.age,float(cfg().bare_s))
		a.director.flash(at,EMBER,1.4)
		Life.of(a).lash((a.pos()-a.director.player()).slide(UP),1.0)
	else:
		a.director.flash(at,EMBER,0.6)
		_crack(a,"world.wood_hit")
	a.director.cue(a,"hit")
	return true


static func step(a: Creature) -> void:
	var m := a.memory
	if not on(a):
		return
	if int(m.beat) > 0:
		m.heart_goal = int(cfg().goal)
	if m.stage != 2:
		m.crowned = false
	for slot: int in m.get("loose",[]):
		a.director.Boss.Green._set_lift(m.anchors[slot],float(cfg().loose_m)+0.05*sin(a.age*31.0+slot))
	if is_instance_valid(m.get("thorns")):
		paint(a)


## A cage of thorns that knits itself shut from below, and falls open in embers.
static func paint(a: Creature) -> void:
	var m := a.memory
	var shut := clampf((a.age-float(m.crown_at))/float(cfg().close_s),0.0,1.0) if crowned(a) else 0.0
	var burn := clampf((a.age-float(m.burnt_at))/1.4,0.0,1.0) if is_finite(float(m.burnt_at)) else 0.0
	if not crowned(a) and (burn <= 0.0 or burn >= 1.0):
		m.thorns.visible = false
		return
	m.thorns.visible = true
	var out := []
	for i in 9:
		if i%2 == 1 and int(m.get("crown_worn",0)) == 1 and crowned(a):
			continue   # (one blow of another school has torn these off)
		var turn := TAU*i/9.0
		for j in 9:
			var u := j/8.0
			if u > shut and crowned(a):
				continue
			var r := 0.62*sin(PI*(0.16+0.74*u))+0.05
			var p := Vector3(cos(turn+u*1.1)*r,-0.55+1.25*u,sin(turn+u*1.1)*r)
			var hue := THORN if j%2 else THORN.lightened(0.16)
			var glow := 0.0
			if burn > 0.0:
				p += Vector3(p.x,0.0,p.z)*burn*1.3+UP*(0.5*burn-2.6*burn*burn)
				hue = hue.lerp(EMBER,clampf(1.6-burn*1.6+0.2*sin(i*3.1+j),0.0,1.0))
				glow = 2.2*(1.0-burn)
			out.append([p,0.13*(1.0-0.75*burn),hue,glow,0.1])
			if j%3 == 1:
				out.append([p+Vector3(cos(turn+u*1.1),0.25,sin(turn+u*1.1))*0.13,0.07*(1.0-burn),TIP,0.7,0.0])
	m.thorns.set_cubes(out)


static func cleanup(a: Creature) -> void:
	for id: String in ["thorns","seams"]:
		if is_instance_valid(a.memory.get(id)):
			a.memory[id].queue_free()
