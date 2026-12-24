extends "res://scripts/creatures/puzzles/puzzle.gd"
## The silk loom. Kind: what may pass. Silk hangs around both braziers. Drifting leaves bounce off it, moths go through, and it parts
## for the wizard. Nothing thrown gets in: carry the heat inside, or send in something alive.
const BRAZIERS := [Vector3(0.0, 1.02, -2.3), Vector3(0.0, 1.02, 2.3)]
const LOOM := Vector3(1.9, 1.9, 0)
const SILK := Color("d6b7ac")
const EMBER := Color("ff6923")
var lit: Array[bool] = [false, false]
var _lit_t: Array[float] = [-1e6, -1e6]
var back_t: Array[float] = [-1e6, -1e6]       # the threads flung something back
var _back_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _back_ink: Array[Color] = [EMBER, EMBER]
var _mantle_t := -1e6
var _cloth: Node3D
var _shuttle: Node3D
var _moth: Node3D
var _strands: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []


func _build() -> void:
	targets.assign(BRAZIERS)
	targets.append(LOOM)
	overview = Vector3(0.6, 1.3, 0)
	var wide := num("veil_m") * 1.9
	for i in 2:
		_area(i, BRAZIERS[i] + Y * 0.35, Vector3(wide, 2.7, wide))
	_area(2, LOOM, Vector3(0.8, 2.4, 2.2))


func inside(i: int, p: Vector3) -> bool:
	return Vector2(p.x - BRAZIERS[i].x, p.z - BRAZIERS[i].z).length() < num("veil_m")


## A hot mantle is on the wizard now (the trial view tells him to walk).
func carrying() -> bool:
	return d.clock - _mantle_t < 0.2


func clues() -> Array[String]:
	return [Loc.t("Watch what the silk lets through, and what it does not."), Loc.t("It stops whatever is thrown at it. It will not stop you.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	var i := 0 if not lit[0] and (lit[1] or d.player().z < 0.0) else 1
	return {"school": "fire", "form": "imbue", "at": BRAZIERS[i], "from": BRAZIERS[i] * Vector3(1, 0, 1) + X * -0.85,
		"goal": Loc.t("Light both braziers with Fire Imbue.")}


func _strike(slot: int, spec: SpellSpec, p: Vector3, _v: Vector3) -> void:
	if slot == 2:
		miss()
		return
	var hot := has(spec, HOT) and not has(spec, WET + COLD)
	if inside(slot, d.player()) or (hot and has(spec, LIVING)):
		if hot:
			_light(slot)
		elif lit[slot] and has(spec, WET + COLD + WIND + ["shadow"]):
			lit[slot] = false
			_lit_t[slot] = -1e6
			miss()
		else:
			miss()
		return
	back_t[slot] = d.clock
	_back_at[slot] = p
	_back_ink[slot] = Caster.school_color(spec.subject)
	sfx("whoosh", p, 0.4)
	miss()


func _light(i: int) -> void:
	if lit[i]:
		return
	lit[i] = true
	_lit_t[i] = d.clock
	sfx("whoosh", BRAZIERS[i], 0.7)
	progress()
	if lit[0] and lit[1]:
		finish()


func _field(live: Dictionary, _dt: float) -> void:
	if live.spec.form == "imbue" and has(live.spec, HOT):
		_mantle_t = d.clock


## Drawn on the floor inside the threads, a rune is already past them.
func rune(live: Dictionary) -> bool:
	if completed >= 0.0 or live.enemy or not sound_spell(live.spec):
		return false
	for i in 2:
		if inside(i, live.center) and not lit[i] and has(live.spec, HOT):
			live.carve_t = float(live.get("carve_t", d.clock))
			if d.clock >= live.carve_t + float(data().contact.rune_s.value):
				_light(i)
				return true
			return false
	return super(live)


func _paint_room() -> void:
	var out := []
	for at: Vector3 in BRAZIERS:
		stand(out, at, 0.42, at.y - 0.3, Color("49325e"))
		for i in 4:
			rim(out, at + Y * (-0.24 + 0.07 * i), 0.22 + 0.07 * i, 0.10, GOLD if i == 3 else BRASS, 0.15)
		disc(out, at + Y * -0.10, 0.26, 0.12, DARK)
		for k in 30:
			_strands.append(box(at, Vector3(0.02, 2.65, 0.24), Color(Color("ffe3d6") if k % 2 else Color("e08aa6"), 0.55), null, 0.5 if k % 2 else 0.2))
		rim(out, at + Y * 1.75, num("veil_m"), 0.10, GOLD, 0.2)       # the hoop the silk hangs from
	stand(out, LOOM + X * 0.2, 0.9, 0.7, Color("49325e"))
	for z: float in [-1.05, 1.05]:
		slab(out, LOOM + Vector3(0.1, 0.05, z), Vector3(0.24, 2.5, 0.2), 0.12, Color("49325e"), GOLD)
	for h: float in [-1.0, 1.15]:
		slab(out, LOOM + Vector3(0.1, h, 0), Vector3(0.24, 0.2, 2.3), 0.12, Color("49325e"), GOLD)
	for k in 13:
		line(out, LOOM + Vector3(0.06, -0.9, -0.9 + 0.15 * k), LOOM + Vector3(0.06, 1.05, -0.9 + 0.15 * k), 0.03, SILK, 0.1)
	part(out)
	_cloth = pivot(LOOM + Vector3(-0.02, 1.05, 0))
	var weave := []
	for i in 19:
		for k in 18:
			var p := Vector3(0, -0.05 - i * 0.105, -0.9 + k * 0.106)
			var wing := absf(absf(p.z) - 0.42) < 0.32 - 0.25 * absf(p.y + 0.9) and absf(p.y + 0.9) < 0.75
			var body := absf(p.z) < 0.09 and absf(p.y + 0.95) < 0.6
			v(weave, p, 0.112, Color("ffe386") if body else (Color("ff78bb") if wing else Color("7354a7")), 1.1 if wing or body else 0.25)
	part(weave, Vector3.ZERO, _cloth)
	_shuttle = pivot(LOOM + X * -0.15)
	box(Vector3.ZERO, Vector3(0.14, 0.14, 0.4), GOLD, _shuttle, 0.4)
	_moth = pivot(LOOM)
	var big := []
	for s: int in [-1, 1]:
		for i in 7:
			for k in 7 - absi(i - 3):
				v(big, Vector3(0, 0.3 - 0.11 * i + 0.03 * k, s * (0.1 + 0.11 * k)), 0.12, Color("ff78bb") if (i + k) % 4 else IVORY, 1.1)
	line(big, Y * -0.4, Y * 0.4, 0.13, Color("ffe386"), 1.1)
	part(big, Vector3.ZERO, _moth)
	for i in 2:
		_lights.append(lamp(BRAZIERS[i] + Y * 0.4, Color("ffb45a"), 0.0, 4.2))
	_lights.append(lamp(LOOM + X * -1.0, Color("ff9ad0"), 0.35, 4.0))


## Two small moths by each brazier wander in and out as they please.
static func _moth_at(i: int, k: int, time: float) -> Vector3:
	var u := time * 0.5 + k * 2.1 + i
	return BRAZIERS[i] + Vector3(-1.75 * absf(sin(u)) * (1.0 if k else 0.9), 0.75 + 0.3 * sin(u * 2.3), 0.9 * sin(u * 0.7 + k))


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var radius := num("veil_m")
	var him := d.player()
	for i in 2:
		var at: Vector3 = BRAZIERS[i]
		var burning := lit[i]
		_lights[i].light_energy = 2.2 if burning else 0.0
		if burning:
			flame(out, at + Y * -0.05, 1.5, time + i)
		else:
			for k in 5:
				v(out, at + Vector3(0.12 * cos(k * 2.4), -0.03, 0.12 * sin(k * 2.4)), 0.10, Color("5b2a1a") if fposmod(time + k * 0.4, 2.0) > 0.4 else EMBER, 0.6)
		# The silk: threads in a ring. They lean away from the wizard, flash shut on anything thrown, burn off when the loom wakes.
		var gap := Vector2(him.x - at.x, him.z - at.z)
		var near := smoothstep(2.6, 1.5, gap.length())
		var toward := gap.angle()
		var fling := maxf(0.0, 1.0 - (time - back_t[i]) / 0.9)
		var hit := _back_at[i] - at
		var struck := Vector2(hit.x, hit.z).angle()
		var rise := smoothstep(0.6, 2.2, time - completed) if done else 0.0
		for k in 30:
			var a := TAU * k / 30.0
			var part_by := wrapf(a - toward, -PI, PI)
			if absf(part_by) < 0.75:
				a += signf(part_by) * (0.75 - absf(part_by)) * near
			for m in 2:          # and they part for a moth just as they do for the wizard
				var wing := _moth_at(i, m, time) - at
				var off := wrapf(a - Vector2(wing.x, wing.z).angle(), -PI, PI)
				if absf(off) < 0.42:
					a += signf(off) * (0.42 - absf(off)) * maxf(0.0, 1.0 - absf(Vector2(wing.x, wing.z).length() - radius) / 0.45)
			var flash := fling * maxf(0.0, 1.0 - absf(wrapf(a - struck, -PI, PI)) / 0.6)
			var strand := _strands[i * 30 + k]
			var low := maxf(0.25, rise * 3.0)
			strand.visible = low < 2.9
			strand.scale.y = maxf(0.01, (2.9 - low) / 2.65)
			strand.position = Vector3(at.x + cos(a) * radius, (low + 2.9) * 0.5, at.z + sin(a) * radius)
			strand.rotation = Vector3(0.012 * sin(time * 1.4 + k), -a + 0.35 * (1 if k % 2 else -1), 0.012 * cos(time * 1.1 + k))     # pleats
			for h in 9:
				var y := 0.35 + 0.29 * h
				if y < rise * 3.0 or (flash < 0.05 and (h + k) % 4):
					continue
				var r := radius + 0.03 * sin(time * 1.4 + k + h * 0.5) - 0.10 * flash
				v(out, Vector3(at.x + cos(a) * r, y - at.y + at.y, at.z + sin(a) * r), 0.052 + 0.06 * flash, SILK.lerp(Color.WHITE, flash), 0.35 + 0.9 * flash)
		if fling > 0.0:      # and back it comes
			var from := _back_at[i]
			var out_dir := Vector3(cos(struck), 0.25, sin(struck))
			var u := 1.0 - fling
			for k in 9:
				v(out, from + out_dir * (2.0 * u - 0.06 * k) + Vector3(0, -0.9 * u * u, 0), 0.13 - 0.01 * k, _back_ink[i], 1.0)
		# Dry leaves drift against it and bounce. Two moths wander in and out as they please.
		for k in 5:
			var u := fposmod(time * 0.22 + k * 0.2, 1.0)
			var a := PI + 0.9 * sin(k * 2.1) + (0.3 if i else -0.3)
			var far := radius + (1.5 * (1.0 - u / 0.55) if u < 0.55 else 1.1 * (u - 0.55) / 0.45) + 0.06
			v(out, Vector3(at.x + cos(a) * far, 1.0 + 0.22 * k - (0.0 if u < 0.55 else 1.1 * (u - 0.55)), at.z + sin(a) * far), 0.10, Color("a8713c"), 0.05)
		for k in 2:
			var p := _moth_at(i, k, time)
			var flap := 0.07 * absf(sin(time * 17.0 + k))
			v(out, p, 0.07, IVORY, 1.0)
			for s: float in [-1.0, 1.0]:
				v(out, p + Vector3(0, flap, s * 0.08), 0.085, Color("ff9ad0"), 1.0)
	var woven := 0.05
	if done:
		woven = smoothstep(0.5, 2.6, time - completed)
	elif lit[0] or lit[1]:
		woven = 0.4 * smoothstep(0.0, 1.0, time - maxf(_lit_t[0], _lit_t[1])) if lit[0] != lit[1] else 0.4
	_cloth.scale.y = maxf(0.03, woven)
	_shuttle.position = LOOM + Vector3(-0.15, 1.05 - 1.95 * woven, (0.95 * sin(time * 7.0) if done and woven < 1.0 or since(2) < 0.6 else 0.6))
	_lights[2].light_energy = 0.35 + 2.0 * woven
	var fly := smoothstep(2.4, 4.0, time - completed) if done else 0.0
	_moth.visible = fly > 0.0
	_moth.position = LOOM + Vector3(-0.4 - 1.6 * fly, 0.1 + 0.9 * fly, 0.0)
	_moth.rotation.y = 0.4 * sin(time * 9.0) * fly
