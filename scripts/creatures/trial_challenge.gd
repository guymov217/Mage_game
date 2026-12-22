extends Node3D
## Master trials only. One trap per phrase, on the director's physics clock.
## All lanes are committed at the start of the warning. Art follows the same
## lane heads that do the sweeps, never the live position of the wizard.
const COVER := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | SpellLayers.LAYER_SPELL
const AtlasTells := preload("res://scripts/creatures/master_atlas.gd")
const WARN := {
	"ink": "Sidestep the ink trail!",
	"cross": "Move between the crossed lines!",
	"volley": "Move forward or back to dodge the volley!",
	"thorns": "Find the gap in the thorn wave!"
}
const TELL := {"ink": 1.55, "cross": 1.85, "volley": 1.68, "thorns": 1.90}
const PALETTE := {
	"ink": [Color("261545"), Color("9765ff"), Color("ff8ac9")],
	"cross": [Color("782447"), Color("ff6463"), Color("ffd885")],
	"volley": [Color("193171"), Color("47bcff"), Color("ffbd56")],
	"thorns": [Color("315634"), Color("9aed58"), Color("ff9c49")]
}
const WHITE := Color("ffefc3")
const MINT := Color("65ffdb")
const FADE := 0.32

## The first move is the encounter's signature. Bosses mix a third motif
## into the rotation instead of piling extra lanes on top of the opener.
const SCORE := {
	"ink_drops": ["ink", "volley"],
	"foldling_crane": ["cross", "ink"],
	"root_lurker": ["thorns", "cross"],
	"pot_heart": ["thorns", "volley", "cross"],
	"mirror_shard": ["cross", "volley"],
	"devouring_cloud": ["volley", "cross", "ink"],
	"rune_snake": ["ink", "cross"],
	"star_grain": ["volley", "thorns"],
	"open_tome": ["cross", "ink", "volley"],
	"mana_leech": ["ink", "thorns"],
	"lantern_eater": ["volley", "ink"],
	"ink_whale": ["ink", "volley", "thorns"],
	"glyph_moth": ["volley", "cross"],
	"moth_mother": ["thorns", "cross", "volley"],
	"wandering_echo": ["cross", "thorns"],
	"alchemy_toad": ["thorns", "volley"],
	"mirror_double": ["cross", "volley", "ink"],
	"living_bell": ["volley", "cross"],
	"forgotten_lecturer": ["cross", "ink", "thorns", "volley"]
}


class Lane:
	var start: Vector3
	var end: Vector3
	var delay: float
	var span: float
	var width: float
	var head: Vector3
	var done := false

	func _init(a: Vector3, b: Vector3, t: float, duration: float, r: float) -> void:
		start = a
		end = b
		head = a
		delay = t
		span = duration
		width = r


var phase := "off"
var pattern := ""
var left := 0.0
var lanes: Array[Lane] = []
var mark := Vector3.ZERO
var forward := Vector3.RIGHT
var side := Vector3.BACK
var gap := Vector3.ZERO
var glint_after := 0.0
var _d
var _prisms := false
var _atlas_room := false
var _score: Array = []
var _boss := false
var _turn := 0
var _clock := 0.0
var _duration := 0.0
var _deferred := 0.0
var _last_frame := -1
var _art: VoxelShape


func start(d) -> void:
	_d = d
	var row: Dictionary = CreatureDirector.encounters()[d.room]
	_score = ["ink", "cross", "volley"] if d.mixed else SCORE.get(row.id, ["cross", "ink"])
	_boss = row.boss
	if row.id in ["ink_drops","foldling_crane"]:
		_station_wings()
	elif row.id == "root_lurker":
		var root := d.active[0].brain as RootLurkerBrain
		if root:
			root.lesson = RootLurkerBrain.Lesson.new()
			root.lesson.begin(root.c)
	elif row.id == "mirror_shard" and d.yard.name == "Observatory":
		for a: Creature in d.active:
			var shard := a.brain as MirrorShardBrain
			if shard:
				shard.paired = true
				_prisms = true
	elif row.id in ["rune_snake","star_grain"] and d.yard.name=="AtlasHall":
		_atlas_room = true
	if not d.yard.headless:
		_art = VoxelShape.new()
		add_child(_art)
		_art.top_level = true
		_art.visible = false
	phase = "rest"
	left = 4.0


## Before the first physics step only. Keep the front rank in the
## player's reach. In the mixed room the rear guard is just one crane.
## Both flanks remain inside the library desks, with a clear shot.
func _station_wings() -> void:
	var start: Vector3 = _d.yard.spawns[0].position
	for a: Creature in _d.active:
		var ink := a.cid == "ink_drops"
		if ink:
			if _d.mixed or (a != _d.active.front() and a != _d.active.back()):
				continue
		elif a.cid != "foldling_crane" or (_d.mixed and a != _d.active.back()):
			continue
		var s: Dictionary = a.memory.spec
		var range_m := float(s.ai.wake_m) if ink else float(s.ai.crane_circle_m[1])
		a.home.x = start.x + range_m
		var facing := start - a.home
		a.set_pose(Transform3D(Basis(Vector3.UP,atan2(facing.x,facing.z)),a.home))
		var bank := signf(a.home.z-start.z) if ink else -1.0
		var height := 0.0 if ink else float(s.motion.crane_alt_m[1])
		# Halfway to the parapet leaves the drops clear of the bookcase
		# perch probes even on the last outward hop.
		a.memory.master_post = Vector3(a.home.x,height,start.z + bank*0.5*Tuning.f("lib.nave_half_z_m"))
		a.memory.bank_until = TELL.ink if ink else TELL.cross


func stop() -> void:
	phase = "off"
	lanes.clear()
	if _art:
		_art.visible = false


func warning() -> String:
	return WARN[pattern] if phase in ["tell", "fire"] else ""


func lane_due() -> bool:
	# New attacks cannot steal the first free frame after recovery.
	return phase in ["tell","fire"] or (phase == "rest" and left <= 0.0)


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)


func _can_move() -> bool:
	var f: Fighter = _d.wizard.f
	return f.alive and f.state == "stand" and not f.torso.freeze and not is_instance_valid(f.grabbed_by) \
			and not _d.has_effect("root") and not _d.has_effect("dark")


func _busy() -> bool:
	if _d.drawing():
		return true
	for a: Creature in _d.active:
		if a.telegraph > 0:
			return true
	return false


func tick(dt: float) -> void:
	if phase == "off":
		return
	if _d.finished or _d.active.is_empty():
		stop()
		return
	_clock += dt
	left = maxf(0.0, left - dt)
	if phase == "rest":
		if (_prisms or _atlas_room) and _art and _last_frame != floori(_clock*30.0):
			_last_frame = floori(_clock*30.0)
			var cells := _facet_lines() if _prisms else AtlasTells.cells(_d)
			_art.visible = not cells.is_empty()
			if _art.visible:
				_art.set_fade(1.0)
				_art.set_cubes(cells)
		if left > 0.0:
			return
		# A storm opening needs time for both glyphs, a pause and an aimed
		# release. Never layer a fresh lane over that opening or a windup.
		for actor: Creature in _d.active:
			var m := actor.memory
			# Reserve the player's earned shot. Retry at the very first
			# clear step between a creature's recovery and its next attack.
			if m.has("root_lesson") and (m.root_lesson.glowing() or actor.moves.busy() or m.has("mount")):
				return
			if m.has("anchors") and (actor.telegraph>0.0 or m.lifted>=0 or m.stage==2 \
					or m.wave_end>actor.age or m.drag_until>actor.age):
				return
			if _prisms and (actor.telegraph>0.0 or actor.moves.busy() or _d.has_effect("dazzle")):
				return
			if _atlas_room and AtlasTells.busy(actor):
				return
			if actor.age < float(m.get("chain_until",0.0)):
				return
			# Leave the dousing window, bite and committed dive to the
			# lantern. Its own AI waits while an arena attack is active.
			if m.has("mother") and (m.move != "" or m.biter != "" or m.diver != "" \
					or actor.age < m.guard_until or actor.age < m.open_until):
				left = 0.38
				return
			if m.has("double") and (m.move != "" or actor.age < m.window_until or not m.returns.is_empty()):
				left = 0.38
				return
			if m.has("lecture") and (m.move != "" or not m.shots.is_empty() or actor.age < m.pause_until):
				left = 0.38
				return
			if m.has("vault") and (m.mode in ["surface","breach"] or m.move != ""):
				left = 0.38
				return
			if m.has("atlas") and (m.move != "" or actor.age < m.floor_until or actor.age < m.echo_at):
				left = 0.38
				return
			if m.get("storm",false) and (m.hungry or actor.age < m.recover_until or actor.age < float(m.get("inhale_until",0.0)) or actor.telegraph > 0.0):
				left = 0.38
				return
		if not _can_move():
			left = 1.0
			return
		# Let the current stroke or windup finish, with a cap so holding
		# the pen cannot postpone a challenge indefinitely.
		if _deferred < 1.15 and _busy():
			_deferred += dt
			return
		_deferred = 0.0
		_begin(_score[_turn % _score.size()])
	elif phase == "fade":
		if left <= 0.0:
			phase = "rest"
			left = 4.2 if _boss else 4.9
			lanes.clear()
			if _art:
				_art.visible = false
		elif _art:
			_art.set_fade(left / FADE)
		return
	elif not _can_move():
		# Don't chain an arena blow into a monster's root or knockdown.
		_fade()
		return
	elif phase == "tell" and left <= 0.0:
		phase = "fire"
		left = _duration
		_last_frame = -1
	if phase == "fire":
		_advance()
	if _art and phase in ["tell", "fire"]:
		var frame := floori(_clock * 30.0)
		if frame != _last_frame:
			_last_frame = frame
			_art.set_cubes(_draw_lanes())


func _fade() -> void:
	phase = "fade"
	left = FADE


func _begin(kind: String) -> void:
	pattern = kind
	phase = "tell"
	left = TELL[kind]
	mark = _flat(_d.player())
	forward = _flat(_d.aim()).normalized()
	if forward.is_zero_approx():
		forward = Vector3.RIGHT
	side = forward.cross(Vector3.UP)
	# Mirror the pattern on its next appearance, not every other attack.
	if floori(float(_turn) / _score.size()) % 2 == 1:
		side = -side
	_turn += 1
	lanes.clear()
	_duration = 0.0
	match kind:
		"ink":
			# The drops erupt in order from the far side toward the player.
			for i in 7:
				var spot := mark + forward * (3 - i) * 0.95
				_lane(spot, spot, i * 0.11, 0.27, 0.79)
		"cross":
			_lane(mark + forward * 3.8, mark - forward * 3.8, 0, 0.58, 0.57)
			_lane(mark + side * 3.8, mark - side * 3.8, 0.36, 0.58, 0.57)
		"volley":
			for i in 3:
				var center := mark + forward * (i - 1) * 0.72
				var flank := side * (4.4 if i != 1 else -4.4)
				_lane(center + flank, center - flank, i * 0.31, 0.80, 0.54)
		"thorns":
			# Reserve two adjacent lanes on the less obstructed flank.
			if _room(mark, side * 2.8) < _room(mark, -side * 2.8):
				side = -side
			gap = mark + side * 1.35
			for i in range(-5,6):
				if i in [1, 2]:
					continue
				var center := mark + side * i * 0.90
				_lane(center + forward * 3.65, center - forward * 3.65, 0.0, 1.42, 0.63)
	_last_frame = -1
	if _art:
		_art.visible = true
		_art.set_fade(1.0)


func _lane(a: Vector3, b: Vector3, delay: float, span: float, width: float) -> void:
	lanes.append(Lane.new(a, b, delay, span, width))
	_duration = maxf(_duration, delay + span)


## Physical cover and a player's freshly conjured curtain stop the moving
## front. A wall cast behind a passing projectile cannot recall it.
func _room(p: Vector3, motion: Vector3) -> float:
	if motion.is_zero_approx():
		return 1.0
	var src := p + Vector3.UP * 0.92
	var q := PhysicsRayQueryParameters3D.create(src, src + motion, COVER)
	q.collide_with_areas = true
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 1.0 if hit.is_empty() else src.distance_to(hit.position) / motion.length()


func _advance() -> void:
	var elapsed := _duration - left
	var player: Vector3 = _d.player()
	var foot := _flat(player)
	for l in lanes:
		if l.done or elapsed < l.delay:
			continue
		var t := clampf((elapsed - l.delay) / l.span, 0.0, 1.0)
		var old := l.head
		var dest := l.start.lerp(l.end, t)
		var motion := dest - old
		var travel := _room(old, motion)
		l.head = old + motion * travel
		l.done = travel < 1.0 or t >= 1.0
		if l.done and travel < 1.0:
			_d.flash(l.head + Vector3.UP * 0.92, PALETTE[pattern][1], 0.17)
		var closest := old
		if old.distance_squared_to(l.head) > 1.0e-8:
			closest = Geometry3D.get_closest_point_to_segment(foot, old, l.head)
		if closest.distance_squared_to(foot) > l.width * l.width:
			continue
		if player.y > 1.93 or DuelDodge.passing(_d.wizard.f):
			continue
		var source := l.start
		if pattern == "ink":
			source = l.start + forward * 0.95
		# Even at the edge of its reach a lane can't clip through cover.
		if _room(closest, foot - closest) < 1.0 or (pattern == "ink" and _room(source, foot - source) < 1.0):
			continue
		var school := "water" if pattern == "ink" else ("earth" if pattern == "thorns" else "air")
		_d.strike_at(source + Vector3.UP * 1.0, school, 0.60 if _boss else 0.52)
		# One payment at most, including a block. Immediately disarm all
		# other lanes so no two hits are ever stacked on the same wizard.
		_fade()
		return
	if left <= 0.0:
		_fade()


## One low-cost voxel batch for the entire trap. Local -Z and +X are
## deliberately avoided here: all previews and attacks share world points.
func _cell(out: Array, p: Vector3, sz: float, color: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p, sz, color, glow, 0.0 if glow > 0.0 else 1.0))


## Reuse the lane batch between attacks. One converging white-gold
## flash or three blue paths through the same fixed mark used at release.
func _facet_lines() -> Array:
	var out := []
	for actor: Creature in _d.active:
		var shard := actor.brain as MirrorShardBrain
		if not shard or not shard.mark.is_finite() or actor.moves.cur.get("phase","") != "tell":
			continue
		var src := actor.part_target("blue")
		var delta := shard.mark - src
		if actor.moves.cur.id == "glint_flash":
			var across := delta.cross(Vector3.UP).normalized()
			for j in range(1,13):
				var t := j/13.0
				var p := src + delta*t
				_cell(out,p,0.081,WHITE,1.1)
				if j < 7:
					for signum in [-1.0,1.0]:
						_cell(out,p+across*(7-j)*0.055*signum,0.066,Color("ffb33d"),0.86)
		elif actor.moves.cur.id == "splinter_spray":
			var angle := deg_to_rad(SmallABrain.num("shard.spray_fan_deg",8.0)*0.5)
			var flight := delta.slide(Vector3.UP).length()/shard.specf("attacks.splinter_spray.push.speed_mps",16.0)
			var arc := 0.5*absf(SolidPieces.rf("fly.gravity"))*flight*flight
			for i in range(-1,2):
				var path := delta.rotated(Vector3.UP,i*angle)
				for j in range(1,13):
					var t := j/13.0
					var p := src + path*t + Vector3.UP*arc*t*(1.0-t)
					_cell(out,p,0.075,Color("6debff") if i else WHITE,0.82)
	return out


func _draw_lanes() -> Array:
	var out := []
	var colors: Array = PALETTE[pattern]
	var warm := 1.0 if phase == "fire" else 1.0 - left / float(TELL[pattern])
	var elapsed := _duration - left if phase == "fire" else -left
	for i in lanes.size():
		var l := lanes[i]
		if l.done:
			continue
		var active := elapsed >= l.delay
		if pattern == "ink":
			_blot(out, l, colors, warm, elapsed, i)
			continue
		var dir := l.start.direction_to(l.end)
		var across := dir.cross(Vector3.UP)
		if pattern != "thorns":
			# Paired dotted rails enclose the actual width of each sweep.
			for j in 17:
				var p := l.head.lerp(l.end, j / 16.0)
				var width := l.width * 0.84
				var c: Color = colors[2] if j % 4 == 0 else colors[1]
				for signum in [-1.0, 1.0]:
					_cell(out, p + across * width * signum + Vector3.UP * 0.055, 0.093, c, 0.36 + warm * 0.57)
		if not active:
			_arrow(out, l.head, dir, across, colors, warm, i)
		elif pattern == "thorns":
			_branches(out, l.head, dir, across, colors, i)
		elif pattern == "volley":
			_dart(out, l.head, dir, across, colors)
		else:
			_shear(out, l.head, dir, across, colors)
	if pattern == "thorns":
		# A conspicuous mint path through the missing teeth. Its edges
		# stay inside the safe area, including the body's collision margin.
		for j in 15:
			var point := gap + forward * (3.48 - j * 0.49)
			for signum in [-1.0, 1.0]:
				_cell(out, point + side * 0.60 * signum + Vector3.UP * 0.07, 0.12, MINT, 0.88)
		for j in range(-3,4):
			_cell(out, gap + side * j * 0.14 + forward * (1.2 - absi(j) * 0.12) + Vector3.UP * 0.10, 0.15, WHITE, 0.99)
	return out


func _blot(out: Array, l: Lane, colors: Array, warm: float, elapsed: float, i: int) -> void:
	var at := l.start + Vector3.UP * 0.052
	var t := clampf((elapsed - l.delay) / l.span, 0.0, 1.0)
	# An ink splat: blocky broken outline, a luminous spine and three
	# advancing droplets. At impact the drops become tapering ink jets.
	for j in range(-4,5):
		var width := 0.13 * (3 - (i + absi(j)) % 3)
		if absi(j) == 4:
			width = 0.03
		for k in range(-1,2):
			var p := at + side * 0.16 * j + forward * k * width
			if k == 0:
				_cell(out, p, 0.177, colors[0])
			else:
				_cell(out, p, 0.123, colors[1], 0.32 + warm * 0.46)
	for j in 3:
		var p := at + side * (j - 1) * 0.31
		var height := sin(t * PI) * (1.6 if j == 1 else 0.94)
		p.y += 0.17 + 0.11 * sin(_clock * 6.0 - i + j)
		_cell(out, p + Vector3.UP * height, 0.108 + warm * 0.049, colors[2], 0.87)
		for k in ceili(height * 5.5):
			_cell(out, p + Vector3.UP * k * 0.17, 0.22 - k * 0.009, colors[1] if k % 3 == 0 else colors[0], 0.4 if k % 3 == 0 else 0.0)


func _arrow(out: Array, at: Vector3, dir: Vector3, across: Vector3, colors: Array, warm: float, i: int) -> void:
	var h := 0.68 + warm * 0.35
	for j in 3:
		var point := at + dir * (0.69 * j + fposmod(_clock * 1.9, 0.69))
		for k in range(-2,3):
			var p := point + across * k * 0.13 - dir * absi(k) * 0.13
			_cell(out, p + Vector3.UP * 0.083, 0.14, colors[2], 0.86)
	for j in 6:
		var p := at + Vector3.UP * (0.08 + h * j * 0.15)
		_cell(out, p, 0.143, colors[0])
	_cell(out, at + Vector3.UP * (h + 0.14 + 0.07 * sin(_clock * 7 - i)), 0.20, WHITE, 0.51 + warm)
	if pattern == "thorns":
		for j in range(-2,3):
			_cell(out, at + across * j * 0.16 + Vector3.UP * 0.24, 0.153, colors[1], 0.65)


func _branches(out: Array, at: Vector3, dir: Vector3, across: Vector3, colors: Array, i: int) -> void:
	for j in 8:
		var p := at + Vector3.UP * (0.095 + j * 0.172) - dir * (j * j * 0.006)
		p += across * sin(j + _clock * 4 + i) * 0.08
		_cell(out, p, 0.243 - j * 0.012, colors[0])
		if j % 2 == 1:
			var edge := across * (1 if j % 4 == 1 else -1) * 0.18
			_cell(out, p + edge, 0.178, colors[1], 0.44)
			_cell(out, p + edge * 1.72 + Vector3.UP * 0.105, 0.123, colors[2], 0.82)
		if j == 7:
			_cell(out, p + Vector3.UP * 0.16, 0.14, WHITE, 0.91)


func _dart(out: Array, at: Vector3, dir: Vector3, across: Vector3, colors: Array) -> void:
	var center := at + Vector3.UP * 1.0
	for i in 10:
		var p := center - dir * i * 0.135
		_cell(out, p, 0.202 - i * 0.014, WHITE if i < 3 else colors[1], 1.09 - i * 0.08)
		if i < 4:
			for signum in [-1.0,1.0]:
				_cell(out, p + across * i * 0.115 * signum, 0.133, colors[2], 0.73)
				_cell(out, p + Vector3.UP * i * 0.115 * signum, 0.133, colors[1], 0.81)


func _shear(out: Array, at: Vector3, dir: Vector3, across: Vector3, colors: Array) -> void:
	for i in range(-6,7):
		var p := at + Vector3.UP * (1.0 + i * 0.146) - dir * (0.014 * i * i)
		_cell(out, p, 0.151, WHITE, 1.15)
		for j in range(1,5):
			var point := p - dir * j * 0.15 + across * sin(_clock * 9 + j + i) * 0.11
			_cell(out, point, 0.19 - j * 0.031, colors[2] if j < 2 else colors[1], 0.99 - j * 0.17)
