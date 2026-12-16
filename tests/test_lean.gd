extends Node
## How a player's man leans (user, #430: "the players still lean a little to the left when standing, and lean to the left when moving"). Measured, the greatsword's man ran rolled four degrees to the
## left, the spear's, the executioner's axe's and the trident's the same, and the sword-and-shield man stood five degrees over to his right. A trunk held by a spring stands off its place by what leans
## on it, and the weight of a haft held out to one side leans on it for good. A player's trunk now keeps the roll it has been standing off by and asks for it as well (Fighter.UPRIGHT_KI and the lines
## round it), while it is quiet. These tests stand a PLAYER's man (a remote's body, Fighter.player) in every kit, walk him and run him, move his hands about and shove him, and ask that the roll
## about the way he faces (degrees, + to HIS left) is where he was told to be: none. (The turn of the shoulders about the vertical is not held: the dozen degrees a haft turns them to his left are
## what the drawn guard arm bends its wrist against, tests/test_two_side.gd.)
## And the hips: drawn over the middle of the feet as a spring is, they stood off it by what pushed them (a haft held out to his right, his other hand across to it): 7 to 10 cm to his left with the
## greatsword, the spears, the axe and the hammer, the head with them. They are held and asked for as well (Fighter.CENTER_KI), and these tests ask that they stand over his feet.
## A bot's man and a beast are as they were (the fights the replay fingerprints hold): nothing is held for them.

var t
var pi: PlayerInput = null

## Where his hands are held, as last aimed: the marks of the main and the off hand (as tests/test_stance.gd's).
const GUARDS := {
	"rest": [{"x": 0.1, "y": 0.15}, {"x": -0.35, "y": 0.1}],
	"video": [{"x": 0.35, "y": 0.95}, {"x": -0.25, "y": 0.55}],
	"high": [{"x": 0.2, "y": 1.3}, {"x": -0.35, "y": 0.1}],
	"right": [{"x": 1.0, "y": 0.3}, {"x": -0.35, "y": 0.1}],
	"left": [{"x": -0.8, "y": 0.4}, {"x": -0.35, "y": 0.1}],
	"both_up": [{"x": 0.3, "y": 1.0}, {"x": -0.3, "y": 1.0}],
}
const HAFTS := ["zweihander", "spear", "executionerAxe", "trident", "swissSpear", "warhammer", "falx"]   # (both hands on one haft, the stance leaves them alone)
const ROLL_STAND := 1.6        # (degrees) the most a man standing is rolled off his facing: the trunk leans 6 to 8 degrees ahead along its own turn, which a few degrees to the right with the light stance shows as ~2
const ROLL_MOVE := 2.0         # (degrees) and walking or running
const OFF_STAND := 3.0         # (cm) the most the hips of a man standing are to one side of the middle of his feet: it was 7 to 10 to his left with a haft in both hands

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _keys() -> PlayerInput:
	if pi == null or not is_instance_valid(pi):
		pi = PlayerInput.new()
		add_child(pi)
	return pi

## A fresh match in training, the player's own man away at the far end and one man standing in the middle with the kit `lo`: {m, f, st, e}. He is a player's man (a remote's body: Fighter.player)
## unless `human` is false, a bot's with the AI taken off. His input is the real one's (PlayerInput.sample, no key down) with what `st` says put in it: `mx`, `mz` (the walk), `sprint`, `guard` (the two marks).
func _man(word: String, lo: Dictionary, human := true, at := Vector3(0, 0, 0)) -> Dictionary:
	Save.reset()
	Save.set_value("settings", {"stance": word})
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -20))
	var e = m.spawn_fighter({"kind": "remote" if human else "bot", "name": "S", "loadout": lo, "team": 1, "pos": at, "yaw": 0.0})
	e.erase("bot")
	var st := {"mx": 0.0, "mz": 0.0, "sprint": false, "guard": GUARDS.rest}
	var keys := _keys()
	e.drive = func(_e):
		var inp: Dictionary = keys.sample(1.0 / 120.0)
		inp.look = {"yaw": 0.0, "pitch": 0.0}
		inp.main = st.guard[0]
		inp.off = st.guard[1]
		if float(st.mx) != 0.0:
			inp.mx = st.mx
		if float(st.mz) != 0.0:
			inp.mz = st.mz
		if st.sprint:
			inp.sprint = true
		return inp
	return {"m": m, "f": e.f, "st": st, "e": e}

func _done(d: Dictionary) -> void:
	(d.m as Match).queue_free()
	Fighter.stance_level = 0
	Fighter.stance_default_word = "off"
	Save.reset()

## How he is carried over `n` steps from now (every fourth looked at), as the mean of: the roll of the trunk about the way he faces (degrees, + to HIS left), the turn of the trunk off the way he
## faces (degrees, + to his left; told in a failure's words, not asked), the roll of the head and where the trunk is to the sideways of the middle of his two feet (cm, + to his left).
## {roll, twist, head, off, still}: whether he stood on his feet all the time.
func _posture(d: Dictionary, n: int) -> Dictionary:
	var f: Fighter = d.f
	var roll := 0.0
	var twist := 0.0
	var head := 0.0
	var off := 0.0
	var k := 0
	var still := true
	for i in n:
		await get_tree().physics_frame
		if f.state != "stand":
			still = false
		if i % 4 != 0:
			continue
		var yq := Quaternion(Vector3.UP, f.yaw).inverse()
		var tb: Basis = f.torso.global_transform.basis
		var u: Vector3 = yq * (tb * Vector3.UP)
		var fw: Vector3 = yq * (tb * Vector3(0, 0, 1))
		var hu: Vector3 = yq * ((f.head.global_transform.basis) * Vector3.UP)
		roll += rad_to_deg(atan2(u.x, u.y))
		twist += rad_to_deg(atan2(fw.x, fw.z))
		head += rad_to_deg(atan2(hu.x, hu.y))
		var fl = f.feet.L
		var fr = f.feet.R
		if fl != null and fr != null:
			off += (yq * (f.torso.global_position - ((fl.anchor as Vector3) + (fr.anchor as Vector3)) * 0.5)).x * 100.0
		k += 1
	return {"roll": roll / k, "twist": twist / k, "head": head / k, "off": off / k, "still": still}

## Both hands on a haft, standing: not rolled either way and his hips over his feet; the greatsword, the spears, the axe, the trident, the hammer.
func test_a_player_with_both_hands_on_a_haft_is_not_rolled_to_either_side() -> void:
	var bad := []
	for k in HAFTS:
		for word in ["off", "light"]:
			var d: Dictionary = _man(word, {"main": k, "off": ""})
			await _steps(240)
			var p: Dictionary = await _posture(d, 240)
			if absf(float(p.roll)) > ROLL_STAND or absf(float(p.off)) > OFF_STAND or not p.still:
				bad.append("%s %s: rolled %+.1f (turned %+.1f), hips %+.1f cm" % [k, word, float(p.roll), float(p.twist), float(p.off)])
			_done(d)
	t.check(bad.is_empty(), "%d hafts, both stances: standing, rolled less than %.1f degrees and the hips within %.0f cm of the middle of his feet %s" % [HAFTS.size() * 2, ROLL_STAND, OFF_STAND, str(bad)])

## A sword and a shield, an axe and a shield, a sword by itself, a mace and a big shield: not over to his right by five degrees, and the hips where they were.
func test_a_player_with_one_hand_stands_upright() -> void:
	var bad := []
	for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "axe", "off": "roundShield"}, {"main": "gladius", "off": ""}, {"main": "mace", "off": "scutum"}, {"main": "dagger", "off": ""}]:
		for word in ["off", "light"]:
			var d: Dictionary = _man(word, lo)
			await _steps(240)
			var p: Dictionary = await _posture(d, 240)
			if absf(float(p.roll)) > ROLL_STAND or absf(float(p.off)) > OFF_STAND or not p.still:
				bad.append("%s+%s %s: rolled %+.1f (turned %+.1f), hips %+.1f cm" % [lo.main, lo.off, word, float(p.roll), float(p.twist), float(p.off)])
			_done(d)
	t.check(bad.is_empty(), "five kits, both stances: standing, rolled less than %.1f degrees and the hips within %.0f cm of the middle of his feet %s" % [ROLL_STAND, OFF_STAND, str(bad)])

## Walking ahead, back and to each side, and running: the roll is a few tenths of a degree and not the four to his left a runner with a greatsword had; to one side and to the other the same.
func test_a_player_walking_or_running_leans_no_more_to_one_side() -> void:
	var bad := []
	var rolls := {}
	for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "zweihander", "off": ""}, {"main": "spear", "off": ""}, {"main": "axe", "off": "roundShield"}]:
		for act in ["fwd", "back", "left", "right", "run"]:
			# (Started far enough back for the five seconds: the arena's wall is 14.7 m out, and a man who runs into it is turned and rolled by it.)
			var from := Vector3(-12.0, 0, 0) if act == "left" else (Vector3(12.0, 0, 0) if act == "right" else (Vector3(0, 0, 12.0) if act == "back" else Vector3(0, 0, -12.0)))
			var d: Dictionary = _man("light", lo, true, from)
			await _steps(60)
			d.st.mx = 1.0 if act == "left" else (-1.0 if act == "right" else 0.0)
			d.st.mz = 1.0 if act == "fwd" or act == "run" else (-1.0 if act == "back" else 0.0)
			d.st.sprint = act == "run"
			await _steps(240)
			var p: Dictionary = await _posture(d, 360)
			rolls["%s %s" % [lo.main, act]] = float(p.roll)
			if absf(float(p.roll)) > ROLL_MOVE or not p.still:
				bad.append("%s+%s %s: rolled %+.1f (turned %+.1f)" % [lo.main, lo.off, act, float(p.roll), float(p.twist)])
			_done(d)
	t.check(bad.is_empty(), "four kits, five ways of going: rolled less than %.1f degrees %s" % [ROLL_MOVE, str(bad)])
	for k in ["gladius", "zweihander", "spear", "axe"]:
		t.check(absf(float(rolls[k + " left"]) + float(rolls[k + " right"])) < 1.2, "%s: to one side and to the other he leans alike (%+.2f and %+.2f)" % [k, float(rolls[k + " left"]), float(rolls[k + " right"])])

## Hands held every way (a guard raised, a stroke out to the side) and then let go to rest: what was held is not carried, and in a few seconds he is upright again.
func test_what_the_hands_held_is_not_carried_on_after_them() -> void:
	var bad := []
	for k in ["zweihander", "spear", "warhammer"]:
		for g in GUARDS:
			var d: Dictionary = _man("light", {"main": k, "off": ""})
			d.st.guard = GUARDS[g]
			await _steps(360)
			d.st.guard = GUARDS.rest
			await _steps(480)
			var p: Dictionary = await _posture(d, 240)
			if absf(float(p.roll)) > ROLL_STAND or not p.still:
				bad.append("%s after %s: rolled %+.1f (turned %+.1f)" % [k, g, float(p.roll), float(p.twist)])
			_done(d)
	t.check(bad.is_empty(), "after every guard, back at rest: upright again %s" % str(bad))

## A blow is not a lean to be corrected: the held correction is never more than its bound, goes when he is shoved or knocked about, and a man who was shoved and stands again is upright as he was.
func test_a_shove_is_not_learnt_as_a_lean() -> void:
	var bad := []
	for k in ["zweihander", "gladius"]:
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var d: Dictionary = _man("light", {"main": k, "off": "" if k == "zweihander" else "roundShield"})
			await _steps(240)
			var f: Fighter = d.f
			var held0: float = absf(f.upright_roll)
			var held_c := 0.0
			d.f.torso.apply_central_impulse(dir * 200.0)
			var worst := 0.0
			for i in 12:
				await _steps(30)
				worst = maxf(worst, absf(f.upright_roll))
				held_c = maxf(held_c, absf(f.center_i))
			await _steps(480)
			var p: Dictionary = await _posture(d, 240)
			if worst > Fighter.UPRIGHT_MAX + 0.001 or held_c > Fighter.CENTER_MAX + 0.001 or absf(float(p.roll)) > ROLL_STAND + 0.6 or absf(float(p.off)) > OFF_STAND + 1.0 or not p.still:
				bad.append("%s %s: held up to %.3f (%.3f before) and %.3f m sideways, after it rolled %+.1f, hips %+.1f cm" % [k, str(dir), worst, held0, held_c, float(p.roll), float(p.off)])
			_done(d)
	t.check(bad.is_empty(), "shoved four ways: what is held stays within its bound and he is upright again %s" % str(bad))

## A man pressed to the arena's wall (or to any body he walks against) is not leaning, and what holds him back is not learnt as a lean: held five seconds against it the first trunk had learnt all it was
## let and rolled 21 degrees the other way when he came off (a sword and a shield walking back; 24 with a greatsword to the left). Now it learns none of it (0.06 rad at the most) and he comes off the wall
## no farther over than the wall had him.
func test_a_man_pressed_to_the_wall_does_not_learn_it_as_a_lean() -> void:
	var bad := []
	var worst_held := 0.0
	var worst_after := 0.0
	for lo in [{"main": "gladius", "off": "roundShield"}, {"main": "zweihander", "off": ""}]:
		for act in ["left", "right", "back"]:
			var from := Vector3(13.2, 0, 0) if act == "left" else (Vector3(-13.2, 0, 0) if act == "right" else Vector3(0, 0, -13.2))
			var d: Dictionary = _man("light", lo, true, from)
			await _steps(120)
			d.st.mx = 1.0 if act == "left" else (-1.0 if act == "right" else 0.0)
			d.st.mz = -1.0 if act == "back" else 0.0
			await _steps(600)
			var f: Fighter = d.f
			var held := absf(f.upright_roll)
			d.st.mx = 0.0
			d.st.mz = 0.0
			var after := 0.0
			var yq := Quaternion(Vector3.UP, f.yaw).inverse()
			for i in 480:
				await get_tree().physics_frame
				var u: Vector3 = yq * (f.torso.global_transform.basis * Vector3.UP)
				after = maxf(after, absf(rad_to_deg(atan2(u.x, u.y))))
			worst_held = maxf(worst_held, held)
			worst_after = maxf(worst_after, after)
			if held > 0.06 or after > 18.0 or f.state != "stand":
				bad.append("%s+%s %s: held %.3f at the end, %.1f degrees over after it, %s" % [lo.main, lo.off, act, held, after, f.state])
			_done(d)
	t.check(bad.is_empty(), "two kits against the wall three ways: held at the most %.3f rad (0.06) and no farther over than %.1f degrees (18) after it %s" % [worst_held, worst_after, str(bad)])

## The correction is a player's alone: a bot's man, with the same kit, holds nothing (his fights are as they were, to the bit), a player's learns something and keeps it within the bound.
func test_the_held_correction_is_a_players_and_bounded() -> void:
	var bot: Dictionary = _man("light", {"main": "zweihander", "off": ""}, false)
	var man: Dictionary = _man("light", {"main": "zweihander", "off": ""})
	await _steps(480)
	var b: Fighter = bot.f
	var h: Fighter = man.f
	t.check(not b.player and b.upright_roll == 0.0 and b.center_i == 0.0, "a bot's man holds nothing (%s, %s)" % [str(b.upright_roll), str(b.center_i)])
	# (A greatsword in a man's hands is asked of his arms by the share of it they can carry, Fighter.carry_share, and it pulls him a little less to learn: 0.015 rad where the bar was 0.02; what is asked is that he learns it at all.)
	t.check(h.player and absf(h.upright_roll) > 0.01, "a player's man has learnt what leans on him (%.3f rad)" % h.upright_roll)
	t.check(absf(h.upright_roll) <= Fighter.UPRIGHT_MAX + 0.001, "and holds no more than the bound (%.3f of %.2f)" % [h.upright_roll, Fighter.UPRIGHT_MAX])
	t.check(absf(h.center_i) > 0.02 and absf(h.center_i) <= Fighter.CENTER_MAX + 0.001, "his hips have learnt what pushes them sideways, and within the bound (%.3f m of %.2f)" % [h.center_i, Fighter.CENTER_MAX])
	_done(bot)
	_done(man)

## Every weapon there is (the presets) in a player's hands, standing, the light stance on: none leans or has his hips off his feet, the heaviest (a ram, a warhammer) as the rest (they stood nine and six degrees out).
func test_every_weapon_there_is_stands_upright_in_a_players_hands() -> void:
	var bad := []
	var n := 0
	var worst := 0.0
	var worst_off := 0.0
	var keys: Array = Data.presets.keys()
	keys.sort()
	for k in keys:
		var d: Dictionary = _man("light", {"main": k, "off": ""})
		await _steps(240)
		var p: Dictionary = await _posture(d, 240)
		n += 1
		var lim := ROLL_STAND + 0.8
		worst = maxf(worst, absf(float(p.roll)))
		worst_off = maxf(worst_off, absf(float(p.off)))
		if absf(float(p.roll)) > lim or absf(float(p.off)) > OFF_STAND or not p.still:
			bad.append("%s: rolled %+.1f (turned %+.1f), hips %+.1f cm" % [k, float(p.roll), float(p.twist), float(p.off)])
		_done(d)
	t.check(n >= 40, "the presets there are (%d)" % n)
	t.check(bad.is_empty(), "and none of them leans or has the hips off his feet (the most rolled %.1f degrees, the hips %.1f cm off) %s" % [worst, worst_off, str(bad)])
