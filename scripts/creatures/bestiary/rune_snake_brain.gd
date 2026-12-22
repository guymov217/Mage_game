class_name RuneSnakeBrain
extends SmallABrain
## Rune snake (docs/bestiary/rune_snake.md): a chain of ten school stones on bronze links (head, jaw and rattle bronze). It weaves
## at 3 m (a travelling wave runs down the chain's hinges), casts with its stones in order, and splits where a cut falls (its
## puzzle: Ordinary._snake_hit, the counter of its first stone at its head kills it).
##   link_cast   the chain bends, the next lit stone lifts and glows (0.55 s): it casts its own school from that stone (power 0.75)
##   head_bite   rears (0.4 s, jaw open, the gem flares): a strike of the bronze head (J 16.8); on the wand forearm it cancels
##               the stroke in progress
##   tail_sweep  coils its rear (0.45 s): the rattle end sweeps round (J 32)
##   litany      (normal, hard; 6+ lit stones) it raises its whole chain (1.0 s): three casts 0.3 s apart from the next stones
##   reactions   stagger+ cancels; lightning stuns (1.5 s), ice freezes the chain (2 s), levitation floats it (no moves, 3 s),
##               gravity makes it heavy (half speed, 3 s), psychic confuses it (casts at random, 3 s), light blinds it (2 s)
const DEF_ID := "rune_snake"
const LINKS := ["fire", "water", "telekinesis", "earth", "psychic", "ice", "lightning", "necromancy", "metal", "air"]
const PHASE_POSES := {
	"link_cast_tell": "coil", "link_cast_strike": "rear", "link_cast_recover": "travel_peak",
	"head_bite_tell": "rear", "head_bite_strike": "strike_end", "head_bite_recover": "coil",
	"tail_sweep_tell": "sweep_coil", "tail_sweep_strike": "strike_end", "tail_sweep_recover": "coil",
	"litany_tell": "rear", "litany_strike": "rear", "litany_recover": "coil",
}
const STATUS := {"lightning": ["stunned", 1.5], "ice": ["frozen", 2.0], "levitation": ["floating", 3.0], "gravity": ["heavy", 3.0],
	"psychic": ["confused", 3.0], "light": ["blinded", 2.0]}

var litany_left := 0
var litany_t := 0.0
var master := false
var score: Array[Dictionary] = []


func setup() -> void:
	master = d is CreatureDirector and d.activity=="expert" and d.yard.name=="AtlasHall"
	for id in ["link_cast", "head_bite", "tail_sweep", "litany"]:
		refine(id)
		c.moves.list[id].range_m = [0.0, specf("attacks.%s.range_m" % id, 2.0)]
	c.moves.volume = _volume
	c.moves.landed.connect(_landed)
	var map := {"head": [["head", "z", 1.0]], "jaw": [["jaw", "x", 1.0]]}
	for i in range(1, 10):
		map["stone_%d" % i] = [["stone_" + LINKS[i - 1], "z", 1.0]]
	var poses := alias_poses(spec("anim.poses", {}), map)
	for p in poses:
		(poses[p] as Dictionary).erase("head.pitch")   # (the rig's head hinge turns on z only: its rear is the coil's lift)
	make_anim(poses, PHASE_POSES)
	c.anim.add_layer(_wave)
	if not c.memory.has("link"):
		c.memory.link = 0


func words() -> Dictionary:
	return {"link_cast": "link_cast", "bite": "head_bite", "sweep": "tail_sweep", "litany": "litany"}


## The travelling wave down the chain (serpentine): each stone's hinge a phase behind the one before.
func _wave(key: String, _axis: Vector3, t: float) -> float:
	if not key.begins_with("stone_") or until("frozen") or until("stunned"):
		return 0.0
	var i := LINKS.find(key.substr(6))
	var amp := num("snake.wave_rad", 0.35) * (0.4 if c.moves.busy() else 1.0)
	return amp * sin(t * num("snake.wave_hz", 1.2) * TAU - float(i) * num("snake.wave_lag", 0.6))


func lit() -> int:
	var n := 0
	for s in LINKS:
		if c.active_part("stone_" + s):
			n += 1
	return n


func pick_move() -> String:
	if not acquired():
		return ""
	if target == null or until("floating") or until("stunned") or until("frozen"):
		return ""
	if master:
		if c.age<0.65 or d.challenge.lane_due() or d.challenge.phase=="fade":
			return ""
		# A severed tail is another live caster, with its own head
		# rune. Let it move, but never start two volleys together.
		for other: Creature in d.active:
			if other!=c and other.moves!=null and other.moves.busy():
				return ""
	var dist := flat_to(target.torso.global_position)
	var ok := allowed()
	if ok.has("tail_sweep") and c.moves.ready("tail_sweep") and dist <= float(c.moves.list.tail_sweep.range_m[1]):
		return "tail_sweep"
	if ok.has("head_bite") and c.moves.ready("head_bite") and dist <= float(c.moves.list.head_bite.range_m[1]) and c.active_part("head"):
		return "head_bite"
	if ok.has("litany") and c.moves.ready("litany") and lit() >= int(num("snake.litany_lit", 6)) and dist <= float(c.moves.list.litany.range_m[1]):
		return "litany"
	if ok.has("link_cast") and c.moves.ready("link_cast") and dist <= float(c.moves.list.link_cast.range_m[1]) and not until("blinded"):
		return "link_cast"
	return ""


func tick(dt: float) -> void:
	if not head(dt):
		return
	if legacy(dt, Ordinary):   # (a tell its trial puzzle set: counted down, the puzzle's own fire)
		go("attack")
		return
	if litany_left > 0:
		litany_t -= dt
		if litany_t <= 0.0:
			_cast_next()
			litany_left -= 1
			litany_t = num("snake.litany_gap_s", 0.3)
	if c.moves.busy():
		go("attack")
		_face(dt)
		return
	if c.rx != null and c.rx.lying():
		go("down")
		return
	if c.rx != null and c.rx.busy() or until("stunned") or until("frozen"):
		go("hurt")
		return
	target = wiz()
	if target == null:
		go("idle")
		return
	var id := pick_move()
	if id != "" and start(id):
		go("attack")
		return
	go("serpentine")
	var w := target.torso.global_position
	var off := c.pos() - w
	off.y = 0.0
	off = off.normalized() if off.length() > 0.01 else Vector3.BACK
	var goal := w + off * float(Ordinary._t.get("snake_keep_m", 3.0)) + Vector3.UP.cross(off) * sin(2.0 * clock)
	goal.y = c.home.y
	c.seek(goal, speed * (0.5 if until("heavy") else 1.0), dt)
	_face(dt)


## Lock the order, schools and positions together. The second and
## third stones attack either side of the first. A severed link loses
## its shot, so a new school cannot silently replace a displayed one.
func _prepare(id: String) -> void:
	var at := target.torso.global_position
	var side := (at-c.pos()).cross(Vector3.UP).normalized()
	var cursor := int(c.memory.link)
	var count := int(num("snake.litany_casts",3)) if id=="litany" else 1
	for n in count:
		if until("confused"):
			cursor = rng.randi_range(0,LINKS.size()-1)
		var i := Ordinary._next_link(c,cursor)
		if i < 0:
			break
		var school: String = LINKS[i]
		var pos := at + side*float([0.0,-0.85,0.85][n%3])
		score.append({"index":i,"at":pos,"slot":n-(count-1)*0.5,"line":GlyphShapes.build(d.glyph(school))})
		cursor = i+1


## The next lit stone casts its school at the target (power 0.75).
func _cast_next() -> void:
	var m := c.memory
	var start_i := int(m.get("link", 0))
	if not master and until("confused"):
		start_i = rng.randi_range(0, LINKS.size() - 1)
	var i := Ordinary._next_link(c, start_i)
	if i < 0:
		if d != null and is_instance_valid(d):
			d.defeat(c)
		return
	var spot := Vector3.INF
	if master:
		if score.is_empty():
			return
		var planned: Dictionary = score.pop_front()
		i = planned.index
		if not c.active_part("stone_"+LINKS[i]):
			return
		spot = planned.at
	var w := wiz()
	var stone: String = "stone_" + LINKS[i]
	if w != null and d != null and is_instance_valid(d):
		if not master:
			spot = hand() if rng.randf() < 0.5 else w.torso.global_position
		d.shoot_from(c,c.part_target(stone),LINKS[i],spot,num("snake.cast_power",0.75))
	flash(c.part_target(stone), Color(Ordinary.LINK_TINT[i]), 0.25)
	note("cast:" + LINKS[i])
	m.link = Ordinary._next_link(c, i + 1)


func begin(id: String) -> void:
	score.clear()
	match id:
		"link_cast", "litany":
			if master:
				_prepare(id)
			var i := Ordinary._next_link(c, int(c.memory.get("link", 0)))
			if not score.is_empty():
				i = score[0].index
			if i >= 0:
				flash(c.part_target("stone_" + LINKS[i]), Color(Ordinary.LINK_TINT[i]), 0.3)
		"head_bite":
			flash(c.part_target("head"), Color("ffd27a"), 0.15)
	cue({"link_cast": "rune", "head_bite": "hiss", "tail_sweep": "rattle", "litany": "rune"}.get(id, "rattle"))


func _on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["link_cast", "active"]:
			_cast_next()
		["head_bite", "active"]:
			# The strike is the bronze head's own lunge (a physical push on the head body), the jaw snapping shut.
			if c.active_part("head") and target != null:
				var to := target.torso.global_position - c.part_target("head")
				for p in c.parts:
					if is_instance_valid(p) and (p as VoxelPart).global_position.distance_to(c.part_target("head")) < 0.2:
						(p as VoxelPart).apply_central_impulse(to.normalized() * (p as VoxelPart).mass * num("snake.bite_lunge_mps", 4.0))
		["litany", "active"]:
			litany_left = int(num("snake.litany_casts", 3))
			litany_t = 0.0
		[_, "interrupted"]:
			if master:
				litany_left = 0
				score.clear()


func _volume(_c: Creature, mv: Dictionary) -> Array:
	match String(c.moves.cur.get("id", "")):
		"head_bite":
			var h := c.part_target("head") if c.active_part("head") else c.pos()
			var to := (target.torso.global_position - h) if target != null else Vector3.ZERO
			to.y *= 0.5
			var u := clampf(1.0 - float(c.moves.cur.get("left", 0.0)) / maxf(0.01, float(c.moves.list.head_bite.active_s)), 0.0, 1.0)
			return [h + to.normalized() * minf(to.length(), float(c.moves.list.head_bite.range_m[1])) * u, num("snake.bite_r_m", 0.3)]
		"tail_sweep":
			var tail := c.part_target("rattle") if c.active_part("rattle") else c.pos()
			return [tail, num("snake.sweep_r_m", 0.6)]
	return [c.pos() + Vector3.DOWN * 50.0, 0.01]


func _landed(id: String, f: Fighter, part: VoxelPart, J: float) -> void:
	note("landed:%s:%.1f" % [id, J])
	if id == "head_bite" and part == wand_fore(f) and drawing() and d != null and is_instance_valid(d):
		d.cancel()
		note("stroke_cancelled")


func on_knock(info: Dictionary) -> void:
	var school := String(info.get("school", ""))
	if int(info.get("tier", 0)) >= KnockbackModel.STAGGER and c.moves.busy():
		c.moves.interrupt("stagger")
		litany_left = 0
		note("cancelled")
	if STATUS.has(school):
		var st: Array = STATUS[school]
		hold(String(st[0]), num("snake.%s_s" % st[0], float(st[1])))
		if String(st[0]) in ["stunned", "frozen", "floating"] and c.moves.busy():
			c.moves.interrupt(String(st[0]))
			litany_left = 0
