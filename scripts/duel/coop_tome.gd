extends RefCounted
## The Great Library, wave ten. Only the referee can scorch or break the
## binding. A moving book leaves its warning fixed at the original target.
## The compact team adaptation of docs/bestiary/open_tome.md uses one
## impact per written page. No permanent changes to the navigable floor.
const ID := "open_tome"
const SCALE := 0.66 # includes the occupied proxies and their joint anchors
const PAGES := ["earth", "fire", "water"]
const HUES := [Color("e0b362"), Color("ff633d"), Color("59caff")]
const GOLD := Color("ffce79")
const PAPER := Color("fff2cf")
const WINE := Color("85234d")
const INK := Color("231834")
const HALF_LENGTH := 3.4
const HALF_WIDTH := 1.2
const RADIUS := 3.606 # outer bound for spawn safety, not the actual damage test
const MAX_HEIGHT := 2.1
const FLIGHT := 0.55
const OPEN_FOR := 3.8 # enough time for one wizard to draw, aim and release
const ENDURANCE := 15.0
const Pulse := preload("res://scripts/duel/party_rules.gd")


static func title() -> String:
	var en := CreatureDirector.creature_name(ID)
	var words: Dictionary = load("res://scripts/creatures/trial_view.gd").strings()
	return str(words.get(en, en))


static func prepare(a: Creature) -> void:
	a.memory.merge({"page": 2, "quill": Vector3.RIGHT, "singe_until": 0.0, "rebinding": false})
	a.memory.shape_k = {"stretch": Vector3.ONE * SCALE}
	a.visual.scale = Vector3.ONE * SCALE
	a.rig._resize_cloud(a, SCALE)


static func remaining(s: Dictionary, age: float) -> float:
	return clampf((float(s.singe_until) - age) / OPEN_FOR, 0.0, 1.0)


static func note(s: Dictionary, age: float) -> String:
	if s.rebinding:
		return Loc.t("Binding broken! Dodge the next page.")
	if remaining(s, age) > 0.0:
		return Loc.t("Hit the book with Earth before the flame dies!")
	return Loc.t("Hit the book with Fire, then Earth.")


## Any solid hit can wear the book down. A Fire hit ignites the ribbon.
## Any ally can then add one Earth hit to break the binding. The spell
## executor shares one record among the bodies and shards of each cast.
## The book must resolve a page before a new break, even if interrupted.
static func contact(s: Dictionary, hit: HitEvent, age: float, clock: float, windup: float, seats: int) -> String:
	if hit.school not in ["fire", "earth"]:
		return ""
	var cast := SpellHits.spell_state(hit)
	if cast.get("tome_contact", false) or hit.has_meta(&"tome_contact"):
		return ""
	cast.tome_contact = true
	hit.set_meta(&"tome_contact", true)
	if s.rebinding:
		return ""
	var lit := remaining(s, age) > 0.0
	if hit.school == "fire":
		if lit:
			return ""
		s.singe_until = age + OPEN_FOR
		return "ignited"
	if not lit:
		return ""
	s.singe_until = 0.0
	s.rebinding = true
	# A coordinated pair earns almost another two reference hits solo,
	# up to three in a full party. Normal wear is still paid exactly once.
	s.stress += 1.8 + 0.4 * (clampi(seats, 1, 4) - 1)
	if s.warn_until > clock and not s.launched and clock < float(s.started) + windup:
		s.warn_until = 0.0
		s.target_slot = -1
		return "interrupted"
	return "cracked"


## Store the floor frame itself. Recoil, a new nearest wizard or a phase
## change between wind-up and impact must not rotate the danger strip.
static func turn(s: Dictionary, origin: Vector3) -> void:
	var target: Vector3 = s.aim
	# Screen right for the targeted wizard looking back at the Tome. In
	# particular the Fire M must read upright and the flood travel outward.
	var across := Vector3.UP.cross(target - origin)
	s.quill = Vector3.RIGHT if across.length_squared() < 0.0001 else across.normalized()
	s.page = (int(s.page) + 1) % PAGES.size()


static func share(s: Dictionary, feet: Vector3) -> float:
	if feet.y > MAX_HEIGHT:
		return 0.0
	var delta: Vector3 = feet - s.aim
	var right: Vector3 = s.quill
	var x := absf(delta.dot(right))
	var z := absf(delta.dot(right.cross(Vector3.UP)))
	var distance := maxf(x / HALF_LENGTH, z / HALF_WIDTH)
	if s.phase == 2:
		distance = minf(distance, maxf(z / HALF_LENGTH, x / HALF_WIDTH))
	# A crossing is a single impression, never two hits on the same wizard.
	return 0.0 if distance >= 1.0 else 1.0 - 0.65 * distance


## Real heat, water and movement responses, after LOS, roll and Ward.
static func imprint(ev: HitEvent, f: Fighter, s: Dictionary, amount: float) -> void:
	match ev.school:
		"earth":
			Pulse._push(f, Vector3.UP * 2.8 * amount)
		"fire":
			ev.kind = "burn"
			ev.heat = 0.85 * amount
		"water":
			ev.wet = amount
			var flow: Vector3 = s.quill.cross(Vector3.UP)
			Pulse._push(f, flow * (4.8 * amount))


static func valid(row: Dictionary) -> bool:
	if row.cid != ID:
		return not (row.has("page") or row.has("quill") or row.has("singe_until") or row.has("rebinding"))
	if not row.get("page") is int or row.page < 0 or row.page >= PAGES.size() \
			or not row.get("quill") is Vector3 or not row.quill.is_finite() \
			or not row.quill.is_normalized() or not is_zero_approx(row.quill.y) \
			or not row.get("singe_until") is float or not is_finite(row.singe_until) \
			or row.singe_until < 0.0 or row.singe_until > row.age + OPEN_FOR + 0.001 \
			or not row.get("rebinding") is bool or (row.rebinding and row.singe_until != 0.0):
		return false
	return true


## One mesh for the warning, one for the travelling nib and bookmark.
## The exact same basis and extents drive the artwork and the hit test.
static func _ink(cells: Array, at: Vector3, width: float, hue: Color, energy: float) -> void:
	cells.append(VoxelShape.cube(at, width, hue, energy, 0.0))


static func _stroke(cells: Array, a: Vector3, b: Vector3, width: float, hue: Color, energy: float) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / (1.17 * width)))
	for i in n + 1:
		_ink(cells, a.lerp(b, i / float(n)), width, hue, energy)


static func _seal(cells: Array, page: int, at: Vector3, hand: Vector3, forward: Vector3, k: float) -> void:
	var prev := Vector3.ZERO
	var glyph: Array
	match page:
		0:
			glyph = [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1), Vector2(-1,-1)]
		1:
			glyph = [Vector2(-1,1), Vector2(-0.72,-1), Vector2(0,0.32), Vector2(0.72,-1), Vector2(1,1)]
		_:
			glyph = []
			for i in 13:
				glyph.append(Vector2(i / 6.0 - 1.0, -sin(TAU * i / 12.0) * 0.68))
	for i in glyph.size():
		var v: Vector2 = glyph[i]
		var p := at + (hand * v.x + forward * v.y) * (0.40 + 0.24 * k)
		if i > 0:
			_stroke(cells, prev, p, 0.13, PAPER, 1.3 + 0.72 * k)
		prev = p


static func outline(cells: Array, s: Dictionary, t: float) -> void:
	var plane: Vector3 = s.aim
	plane.y = 0.092
	var right: Vector3 = s.quill
	var forward := right.cross(Vector3.UP)
	var hue: Color = HUES[s.page]
	for strip in s.phase:
		var u := right if strip == 0 else forward
		var v := forward if strip == 0 else -right
		for side: float in [-1.0, 1.0]:
			# Start with all corners visible. Lit cursive advances towards
			# the goal. Avoid drawing false inner edges in the cross.
			var wing := plane + u * (HALF_LENGTH * side)
			_stroke(cells, wing - v * HALF_WIDTH, wing + v * HALF_WIDTH, 0.135, hue, 1.6)
			for edge: float in [-1.0, 1.0]:
				var corner := wing + v * (HALF_WIDTH * edge)
				_ink(cells, corner, 0.235, INK, 0)
				_ink(cells, corner + Vector3.UP * 0.15, 0.16, PAPER, 1.95)
				for i in 19:
					var r := i / 18.0
					var left := HALF_WIDTH if s.phase == 2 else 0.0
					var line := corner - u * (side * (HALF_LENGTH - left) * r)
					_ink(cells, line, 0.142, PAPER if absf(t - r) < 0.07 else hue, 1.6 if t >= r else 0.7)
				# The margin curls up from the floor as the quill writes
				# two lines of gold type. Keep the outline flat for dodges.
				for letter in 9:
					var f := letter / 8.0
					var pos := corner - u * side * (0.26 + f * 1.52) - v * edge * 0.39
					pos.y += 0.025 + pow(1.0 - f, 3.0) * t * 0.58
					if letter < 2 or letter % 4 != 2:
						_ink(cells, pos, 0.13, PAPER if f < t else GOLD, 0.35 + 0.62 * t)
					if letter % 3 == 0:
						_ink(cells, pos - v * edge * 0.12, 0.09, hue, 1.1)
			var lift := Vector3.UP * (0.18 + 0.62 * t)
			var tip := wing - u * (0.28 * side)
			for i in 11:
				var f := i * 0.1
				var ink := tip - u * (1.64 * f * side) + lift * (1.0 - f)
				match int(s.page):
					0:
						_ink(cells, ink, 0.17 if i % 3 == 0 else 0.095, hue, 1.5)
						if i % 3 == 0:
							_ink(cells, ink + Vector3.UP * 0.18, 0.12, PAPER, 1.0)
					1:
						var ash := absf(sin(i * 1.6 + t * TAU))
						_stroke(cells, ink, ink + Vector3.UP * ash * 0.52, 0.12, hue, 1.6)
					2:
						_ink(cells, ink + v * (0.31 * sin(f * TAU + t * TAU)), 0.16, hue, 1.45)
	_seal(cells, s.page, plane + Vector3.UP * 0.09, right, forward, t)


static func burst(cells: Array, s: Dictionary, t: float) -> void:
	var at: Vector3 = s.impact_at
	at.y = 0.08
	var hand: Vector3 = s.quill
	var normal := hand.cross(Vector3.UP)
	var hue: Color = HUES[s.page]
	for strip in s.phase:
		var u := hand if strip == 0 else normal
		var v := normal if strip == 0 else hand
		for i in 45:
			var k := i / 44.0
			var h := (i * 23 % 41) / 41.0
			var p := at + u * ((k - 0.5) * HALF_LENGTH * 2.0)
			p += v * ((h - 0.5) * HALF_WIDTH * 1.8)
			p.y += sin(PI * t) * (0.3 + 1.32 * h)
			if s.page == 2:
				p += normal * (t * 1.1)
			_ink(cells, p, 0.24 * (1.0 - t), hue, 1.6 * (1.0 - t))
			_ink(cells, p + Vector3.UP * 0.14, 0.10 * (1.0 - t), PAPER, 1.2)


static func flight(cells: Array, a: Creature, now: float) -> void:
	var s := a.memory
	var frame := a.torso.global_transform
	var tip := frame * Vector3(0.65, -1.35, 1.58)
	var fraction := remaining(s, a.age)
	if fraction > 0.0:
		# An ember runs down a singed ribbon. Two open gold clasps are
		# visible from behind the book as well as from the front.
		for i in 18:
			var k := i / 17.0
			var p := tip + Vector3.DOWN * k + frame.basis.x * sin(k * 5.0 + now * 4.0) * 0.10
			var lit := k <= fraction
			_ink(cells, p, 0.18, GOLD if lit else WINE, 1.7 if lit else 0.25)
			if lit and i % 3 == 0:
				_ink(cells, p + Vector3.UP * (0.08 + 0.15 * sin(now * 6.0 + i)), 0.1, PAPER, 1.9)
		for side: float in [-1.0, 1.0]:
			for i in 19:
				var angle := PI * i / 18.0
				var p := frame * Vector3(side * (2.05 + 0.22 * sin(angle)), 0.35 * cos(angle), -1.45 + i * 0.16)
				_ink(cells, p, 0.113, GOLD if i % 4 != 0 else PAPER, 1.5)
	if s.warn_until <= now:
		return
	var progress := clampf(1.0 - (float(s.warn_until) - now) / FLIGHT, 0.0, 1.0)
	var end: Vector3 = s.aim
	end.y = 0.18
	var hue: Color = HUES[s.page]
	var from := frame * Vector3(-0.75, 0.84, 1.62)
	var nib := Vector3.ZERO
	for i in 18:
		var k := i / 17.0
		var p := from.lerp(end, maxf(0.0, progress - k * 0.23))
		p.y += 0.43 * sin(progress * PI) + k * 0.92
		p += frame.basis.x * (0.47 * k)
		if i == 0:
			nib = p
		_ink(cells, p, 0.108, PAPER, 1.6)
		if i >= 4:
			var vane := frame.basis.x * (0.22 * sin(k * PI))
			_ink(cells, p + vane, 0.11, hue, 1.35)
			_ink(cells, p - vane, 0.11, hue, 1.35)
	_ink(cells, nib, 0.178, GOLD, 1.45)
