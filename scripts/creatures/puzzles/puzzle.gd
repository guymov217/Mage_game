extends Node3D
## A campaign puzzle: a question the room asks and physics answers (docs/tech/campaign_puzzles.md).
## A subclass builds its room in _build(), answers matter in _strike() / _barrier() / _field(), draws in _show(), and names its next
## correct step in answer(). It never tells that step to anyone but the third hint (and the tests that finish the campaign).
## What a spell does here is a property of its matter, never its name, and never its form.
const HOT := ["fire", "lightning", "light"]
const COLD := ["ice"]
const WET := ["water", "blood"]
const BLOW := ["earth", "metal", "ice", "arcane", "gravity", "sound", "telekinesis"]
const EDGE := ["blades", "beasts", "ice"]
const PUSH := ["air", "water", "telekinesis", "arcane", "earth", "metal", "sound", "gravity"]
const WIND := ["air", "sound"]
const HEAVY := ["earth", "metal"]
const GROWTH := ["life", "nature"]
const LIVING := ["life", "nature", "beasts", "animation", "blood"]
const LAST_HINT := 3

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GOLD := Color("ebae51")
const BRASS := Color("9a5a35")
const DARK := Color("211c30")
const BLUE := Color("274579")
const IVORY := Color("ffefcc")
const SMOKE := Color("6d6877")
const FLAME := Color("ff8a2c")
const WATER := Color("3f9be0")
const FROST := Color("c8faff")
const INK := Color("9a52e8")
const MINT := Color("63ffe3")
const SPARK := Color("fff27a")

static var _data := {}
static var _tones := {}

var d: CreatureDirector
var id := ""
var phase := 0
var completed := -1.0
var opened := -1.0                 # the clock of the last real step forward
var targets: Array[Vector3] = []
var overview := Vector3(0, 1.4, 0)  # where the camera looks when the scene opens
var asked := 0                      # how many hints the player has asked for
var shown := false                  # the hint is on screen
var tries := 0                      # wrong ideas since the last step forward
var remark := ""                    # chapter 1 only: what the last try did
var drawn := false                  # there is art to pose (a window, or a test that wants it)
var touched := {}                   # slot -> {t, spec, p}: the last spell each target took, for its visible answer
var _card: Node
var _areas := {}                    # slot -> its Area3D
var _paints := {}
var _ready_at := {}                 # slot -> the clock from which it answers again (one beam is not thirty blows)
var _fx: VoxelShape
var _frame := -1


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/puzzles.json"))
	return _data


func num(key: String) -> float:
	return float(data()[id][key].value)


func row(key: String) -> Array:
	return data()[id][key].value


static func hint_num(key: String) -> float:
	return float(data().hint[key].value)


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	id = d.activity
	_build()
	_step_in()
	if not d.yard.headless:
		draw_room()
		_card = preload("res://scripts/creatures/puzzles/riddle_card.gd").new()
		_card.puzzle = self
		add_child(_card)


## A riddle is read up close: the wizard starts nearer than in a fight, and the first view leaves the instrument above and beside the hat.
func _step_in() -> void:
	var from: Dictionary = data().stage
	var x := float((data()[id] as Dictionary).get("from_x", from.from_x).value)
	d.wizard.f.teleport(Vector3(x, 0.0, 0.0), true)
	d.yard.magister.place(0.0)
	overview += Vector3(0.0, -float(from.look_low.value), -float(from.look_left.value))


## The look. Separate from the rules, so a headless test can ask for it too.
func draw_room() -> void:
	drawn = true
	_fx = VoxelShape.new()
	add_child(_fx)
	_paint_room()
	_frame = -1
	_pose()


# ---------------------------------------------------------------------------------------------- what a puzzle fills in

func _build() -> void:
	pass


func _paint_room() -> void:
	pass


## Called for every spell that lands on target `slot` (at `p`, flying along `v`; v is zero for a beam or a burst).
func _strike(_slot: int, _spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	pass


func _barrier(_live: Dictionary) -> void:
	pass


## Each step of a live field of the player's (nova, imbue, raise, rune).
func _field(_live: Dictionary, _dt: float) -> void:
	pass


func _step(_dt: float) -> void:
	pass


## Fill `out` with this frame's moving voxels and pose the parts.
func _show(_out: Array, _time: float) -> void:
	pass


## The next correct step from the present state: {school, form, at, goal, (payload), (from: a place to stand)}.
func answer() -> Dictionary:
	return {}


## Hint 1 (where to look) and hint 2 (which property matters).
func clues() -> Array[String]:
	return ["", ""]


## Chapter 1 keeps its riddle on screen. Every other puzzle has only the story line of its page.
func riddle() -> String:
	return ""


# ---------------------------------------------------------------------------------------------- the hint ladder

func teaches() -> bool:
	return bool(data()[id].get("teaches", false))


## The player asked (Tab, or H). Three steps; a fourth press folds the answer away, a fifth brings it back.
func ask() -> void:
	if completed >= 0.0:
		return
	if asked < LAST_HINT:
		asked += 1
		shown = true
	else:
		shown = not shown


func revealed() -> bool:
	return shown and asked == LAST_HINT and completed < 0.0


## Chapter 1 alone offers help by itself, and only the offer: the hint still waits to be asked for.
func offers() -> bool:
	return teaches() and completed < 0.0 and not shown and asked < LAST_HINT \
		and (tries >= int(hint_num("wrong_n")) or d.clock - maxf(opened, 0.0) >= hint_num("idle_s"))


## After chapter 1 the small sign glows once (0 to 1 and back) when nothing has moved for a long time. It says nothing
## and opens nothing; the next step forward sets the clock again.
func nudge() -> float:
	if teaches() or completed >= 0.0 or shown or asked >= LAST_HINT:
		return 0.0
	var t: float = (d.clock - maxf(opened, 0.0) - hint_num("nudge_s")) / hint_num("nudge_glow_s")
	return sin(t * PI) if t > 0.0 and t < 1.0 else 0.0


func hint_line() -> String:
	return clues()[asked - 1] if shown and asked in [1, 2] and completed < 0.0 else ""


func lesson() -> Dictionary:
	if not revealed():
		return {}
	var step := answer()
	if step.is_empty():
		return {}
	var plan := {"school": step.school, "bolt": step.form == "bolt", "goal": step.goal}
	if step.has("payload"):
		plan.payload = step.payload
		plan.combo = true
	if step.form not in ["bolt", "burst"]:
		plan[step.form] = true
	return plan


## The camera's first view, and the marker of a revealed step.
func focus() -> Vector3:
	if revealed():
		var step := answer()
		if not step.is_empty():
			return step.at
	return overview


## A step forward. The ladder falls back below the answer, so the next step is the player's again.
func progress() -> void:
	opened = d.clock
	tries = 0
	remark = ""
	shown = false
	asked = mini(asked, LAST_HINT - 1)


## A wrong idea: the room has shown what it did. Chapter 1 also says it.
func miss(says := "") -> void:
	tries += 1
	if teaches():
		remark = says


func finish() -> void:
	progress()
	completed = d.clock


# ---------------------------------------------------------------------------------------------- matter

static func has(spec: SpellSpec, matter: Array) -> bool:
	return spec.subject in matter or (spec.payload != "" and spec.payload in matter)


static func sound_spell(spec: SpellSpec) -> bool:
	return spec != null and not spec.backfire and spec.quality != RecognitionResult.Quality.CRUMBLE


func strike(slot: int, spec: SpellSpec, p: Vector3, v := Vector3.ZERO) -> void:
	if completed >= 0.0 or not sound_spell(spec) or d.clock < float(_ready_at.get(slot, -1.0)):
		return
	_ready_at[slot] = d.clock + float(data().contact.gap_s.value)
	touched[slot] = {"t": d.clock, "spec": spec, "p": p}
	_strike(slot, spec, p, v)


func hit(slot: int, spec: SpellSpec) -> void:
	strike(slot, spec, spot(slot))


func wall(live: Dictionary) -> void:
	if completed < 0.0 and not live.enemy and sound_spell(live.spec):
		_barrier(live)


func field(live: Dictionary, dt: float) -> void:
	if completed >= 0.0 or live.enemy or not sound_spell(live.spec):
		return
	_field(live, dt)
	if completed < 0.0 and live.spec.form in ["nova", "imbue", "raise"]:
		_touch(live)


## A rune waits for its carving, then goes off under whatever stands over it. True: it fired.
func rune(live: Dictionary) -> bool:
	if completed >= 0.0 or live.enemy or not sound_spell(live.spec):
		return false
	live.carve_t = float(live.get("carve_t", d.clock))
	return d.clock >= live.carve_t + float(data().contact.rune_s.value) and _touch(live)


## No form is ever refused: whatever a wave, a mantle, a rune or a pillar reaches has taken that spell, once.
func _touch(live: Dictionary) -> bool:
	var met: Dictionary = live.get_or_add("met", {})
	var reach := float(data().contact.imbue_m.value) if live.spec.form == "imbue" else float(live.spec.radius_m)
	var any := false
	for slot: int in _areas:
		var at := spot(slot)
		if met.has(slot) or Vector2(at.x - live.center.x, at.z - live.center.z).length() > reach + float(data().contact.body_m.value):
			continue
		met[slot] = true
		any = true
		strike(slot, live.spec, at)
	return any


## Where target `slot` is now (some of them move).
func spot(slot: int) -> Vector3:
	return _areas[slot].global_position if _areas.has(slot) else targets[slot]


## Seconds since target `slot` was last touched.
func since(slot: int) -> float:
	return d.clock - float(touched[slot].t) if touched.has(slot) else 1e6


## Does a solid wall stand across the line a-b on the floor? (A curtain of fire or air lets a stream through.)
static func crosses(live: Dictionary, a: Vector3, b: Vector3) -> bool:
	if (live.get("panels", []) as Array).is_empty():
		return false
	var half: Vector3 = Vector3(-live.axis.z, 0, live.axis.x) * live.reach
	var at: Vector3 = live.center
	return Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z),
		Vector2(at.x - half.x, at.z - half.z), Vector2(at.x + half.x, at.z + half.z)) != null


## The top centre of a stone pillar that has really risen (never a decal or a pit); INF otherwise.
static func pillar(live: Dictionary) -> Vector3:
	if live.spec.form != "raise" or not is_instance_valid(live.visual):
		return Vector3.INF
	var rising: Node = live.visual.get_node_or_null("Rising")
	if not is_instance_valid(rising) or rising.retired or rising.fx.reversed:
		return Vector3.INF
	var rock: Breakable = rising.column
	if not is_instance_valid(rock) or rock.broken:
		return Vector3.INF
	var volume := rock.whole_shape.shape as CylinderShape3D
	return rock.whole_shape.global_position + Vector3.UP * volume.height * 0.5 if volume else Vector3.INF


func tick(dt: float) -> bool:
	if completed < 0.0:
		_step(dt)
	if drawn and floori(d.clock * 30.0) != _frame:
		_frame = floori(d.clock * 30.0)
		_pose()
	return completed >= 0.0 and d.clock >= completed + num("payoff_s")


func _pose() -> void:
	var out := []
	_show(out, d.clock)
	# Nothing takes a spell in silence: whatever was struck answers in that spell's own matter, over its own reaction.
	for slot: int in touched:
		var age := since(slot)
		if age < 0.6:
			var spec: SpellSpec = touched[slot].spec
			burst(out, touched[slot].p, age, 0.6, 10, Caster.school_color(spec.subject).lightened(0.2), 0.55, 0.7)
	_fx.set_cubes(out)


func sfx(kind: String, at: Vector3, gain := 0.5) -> void:
	if not d.yard.headless:
		Sfx.play(kind, to_global(at), gain)


## A struck bell (metal overtones) or a blown pipe (a reedy hum), short, pitched by `ratio`.
func ring(at: Vector3, ratio: float, blown := false) -> void:
	if d.yard.headless or DisplayServer.get_name() == "headless":
		return
	var gain := SoundDirector.cue_gain(Sfx.volume)
	if gain <= 0.0:
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = _tone(blown)
	voice.pitch_scale = ratio
	voice.bus = "SFX"
	voice.unit_size = 6.0
	voice.max_distance = 23.0
	voice.volume_db = (-14.0 if blown else -8.0) + linear_to_db(gain)
	voice.position = at
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


static func _tone(blown: bool) -> AudioStreamWAV:
	if _tones.has(blown):
		return _tones[blown]
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 16000
	var bytes := PackedByteArray()
	bytes.resize(25600)
	for j in 12800:
		var t := j / 16000.0
		var p := TAU * (196.0 if blown else 392.0) * t
		var note := sin(p) + 0.37 * sin(p * 2.75) * exp(-10.1 * t) + 0.21 * sin(p * 4.16) * exp(-8.4 * t)
		var envelope := smoothstep(0.0, 0.005, t) * exp(-4.9 * t) * (1.0 - smoothstep(0.62, 0.8, t))
		if blown:
			note = 0.7 * sin(p) + 0.3 * sin(p * 2.0) + 0.16 * sin(p * 3.0)
			envelope = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.45, 0.8, t))
		bytes.encode_s16(2 * j, roundi(12900 * envelope * note))
	tone.data = bytes
	_tones[blown] = tone
	return tone


# ---------------------------------------------------------------------------------------------- bodies

func _area(slot: int, at: Vector3, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = SpellLayers.LAYER_SPELL
	area.collision_mask = 0
	area.set_meta("lesson_target", slot)
	area.position = at
	add_child(area)
	_add_box(area, Vector3.ZERO, size)
	_areas[slot] = area
	return area


func _add_box(body: CollisionObject3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position = at
	body.add_child(collider)


func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.position = at
	add_child(body)
	_add_box(body, Vector3.ZERO, size)
	return body


# ---------------------------------------------------------------------------------------------- voxels

func part(cells: Array, at := Vector3.ZERO, holder: Node3D = null) -> VoxelShape:
	var shape := VoxelShape.new()
	shape.set_cubes(cells)
	shape.position = at
	(holder if holder else self).add_child(shape)
	return shape


## One clean block, for the furniture. Moving matter is voxels.
func box(at: Vector3, size: Vector3, ink: Color, holder: Node3D = null, glow := 0.0, turn := Vector3.ZERO) -> MeshInstance3D:
	var key := [ink, glow]
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = ink
		paint.roughness = 0.7
		if ink.a < 1.0:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			paint.emission_enabled = true
			paint.emission = ink
			paint.emission_energy_multiplier = glow
		_paints[key] = paint
	var cube := BoxMesh.new()
	cube.size = size
	cube.material = _paints[key]
	var m := MeshInstance3D.new()
	m.mesh = cube
	m.position = at
	m.rotation = turn
	(holder if holder else self).add_child(m)
	return m


func pivot(at: Vector3, holder: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.position = at
	(holder if holder else self).add_child(node)
	return node


## A pedestal of dark wood with brass lips, its top at `at`.
func pedestal(at: Vector3, width := 0.7, wood := Color("703c34")) -> void:
	var toe := Vector3(at.x, 0, at.z)
	box(toe + Y * at.y * 0.5, Vector3(width * 0.72, at.y, width * 0.72), wood)
	for h: float in [0.08, at.y - 0.07]:
		box(toe + Y * h, Vector3(width * 1.1, 0.14, width * 1.1), BRASS)
		box(toe + Y * (h + 0.085), Vector3(width, 0.04, width), GOLD)


func lamp(at: Vector3, ink: Color, energy := 1.2, reach := 3.6) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = ink
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	return light


static func v(out: Array, p: Vector3, size: float, ink: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p, size, ink, glow, 0.0 if glow >= 0.45 else 1.0))


static func line(out: Array, a: Vector3, b: Vector3, size: float, ink: Color, glow := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / size))
	for i in n + 1:
		v(out, a.lerp(b, i / float(n)), size, ink, glow)


static func rim(out: Array, at: Vector3, r: float, size: float, ink: Color, glow := 0.0, axis := Vector3.UP) -> void:
	var n := maxi(3, ceili(TAU * r / size))
	var from := Vector3.BACK if absf(axis.z) < 0.5 else Vector3.UP
	for i in n:
		v(out, at + from.rotated(axis, TAU * i / n) * r, size, ink, glow)


## A filled disc facing `axis`.
static func disc(out: Array, at: Vector3, r: float, size: float, ink: Color, glow := 0.0, axis := Vector3.UP) -> void:
	v(out, at, size, ink, glow)
	for i in range(1, ceili(r / size) + 1):
		rim(out, at, minf(r, i * size * 0.97), size, ink, glow, axis)


## The shell of a box of voxels, its edges in `trim`.
static func slab(out: Array, at: Vector3, size: Vector3, vox: float, ink: Color, trim := Color.TRANSPARENT) -> void:
	var n := Vector3i(maxi(1, roundi(size.x / vox)), maxi(1, roundi(size.y / vox)), maxi(1, roundi(size.z / vox)))
	for i in n.x:
		for j in n.y:
			for k in n.z:
				if i > 0 and i < n.x - 1 and j > 0 and j < n.y - 1 and k > 0 and k < n.z - 1:
					continue
				var edge := int(i in [0, n.x - 1]) + int(j in [0, n.y - 1]) + int(k in [0, n.z - 1]) >= 2
				var u := (Vector3(i, j, k) + Vector3.ONE * 0.5) / Vector3(n) - Vector3.ONE * 0.5
				v(out, at + u * size, vox * 1.03, trim if edge and trim.a > 0.0 else ink)


## A turned stand with a brass lip: the instruments' common foot.
static func stand(out: Array, at: Vector3, r: float, height: float, body := BLUE) -> void:
	var toe := Vector3(at.x, 0, at.z)
	rim(out, toe + Vector3.UP * 0.09, r * 1.05, 0.18, DARK)
	rim(out, toe + Vector3.UP * 0.20, r * 0.95, 0.10, GOLD, 0.15)
	for i in 8:
		var side := Vector3.BACK.rotated(Vector3.UP, i * PI / 4) * r * 0.62
		line(out, toe + side + Vector3.UP * 0.28, toe + side + Vector3.UP * (height - 0.12), 0.16, body if i % 2 else body.darkened(0.3))
	disc(out, toe + Vector3.UP * (height - 0.06), r, 0.15, DARK)
	rim(out, toe + Vector3.UP * height, r * 1.05, 0.08, GOLD, 0.25)


## Bits streaming from a to b; `time` shifts them, `arch` lifts the middle.
static func stream(out: Array, a: Vector3, b: Vector3, n: int, time: float, size: float, ink: Color, glow := 0.0, arch := 0.0) -> void:
	for i in n:
		var u := fposmod(i / float(n) + time, 1.0)
		v(out, a.lerp(b, u) + Vector3.UP * arch * sin(u * PI), size, ink if i % 3 else ink.lightened(0.25), glow)


static func zap(out: Array, a: Vector3, b: Vector3, time: float, ink: Color, size := 0.05) -> void:
	var old := a
	var n := maxi(3, ceili(a.distance_to(b) / 0.22))
	for i in range(1, n + 1):
		var p := a.lerp(b, i / float(n))
		if i != n:
			p.y += sin(floorf(time * 13) + i * 2.49) * 0.09
			p.z += cos(floorf(time * 11) + i * 1.7) * 0.05
		line(out, old, p, size, ink if i % 2 else IVORY, 1.24)
		old = p


## A puff that rises and thins out, `age` seconds old.
static func puff(out: Array, at: Vector3, age: float, life: float, n: int, ink: Color, rise := 1.0, glow := 0.0) -> void:
	if age < 0.0 or age > life:
		return
	var u := age / life
	for i in n:
		var a := i * 2.4
		var p := at + Vector3(cos(a), 0, sin(a)) * (0.10 + 0.35 * u) * (0.5 + 0.5 * fposmod(i * 0.618, 1.0))
		v(out, p + Vector3.UP * rise * u * (0.5 + 0.5 * fposmod(i * 0.37, 1.0)), 0.13 * (1.0 - u) + 0.02, ink, glow)


## Bits thrown out from a break in the plane facing the player.
static func burst(out: Array, at: Vector3, age: float, life: float, n: int, ink: Color, reach := 1.0, glow := 0.6) -> void:
	if age < 0.0 or age > life:
		return
	var u := age / life
	for i in n:
		var ray := Vector3(-0.35, sin(i * 2.4), cos(i * 2.4)) * (0.4 + 0.6 * fposmod(i * 0.618, 1.0)) * reach
		v(out, at + ray * sqrt(u) + Vector3.DOWN * 0.7 * u * u, 0.12 * (1.0 - u) + 0.015, ink if i % 3 else ink.lightened(0.4), glow)


## A living flame of height `h`.
static func flame(out: Array, at: Vector3, h: float, time: float, ink := FLAME) -> void:
	if h <= 0.02:
		return
	for i in 14:
		var u := fposmod(i * 0.618 + time * 1.4, 1.0)
		var a := i * 2.4 + time
		var r := 0.16 * h * (1.0 - u)
		v(out, at + Vector3(cos(a) * r, u * h * 0.8, sin(a) * r), (0.05 + 0.13 * h) * (1.0 - 0.7 * u), IVORY if u < 0.25 else ink, 1.3)
