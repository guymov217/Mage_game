extends Node
## SPELL LOOK AUDIT, in play (main.gd -- --probe spell_look_trial; docs/style/spell_look_audit.md): what a player sees today
## when he casts in the playable trials. The trial executor (scripts/creatures/creature_spells.gd) draws its own spell art,
## not the VFX lab's (the VfxDirector is not wired into play yet), so the audit renders it here. A real wizard in the
## alchemy toad's trial draws every (school, form) of CASTS through the real path (StrokeSynth -> CasterInput -> Caster ->
## the trial executor, as tests/test_trial_spells.gd draws them), aimed at the floor beside the toad (never at it, so the
## room stays the same), and stills are taken from the player's own camera at fixed rendered frames after the release.
## Not in the gate. Drawing only.
##   SHOT_DIR   the stills: trial_<school>_<form>_<i>.png (i = 0.. over AFTER_F), written at TILE_W wide
##   ONLY       comma list of "<school>_<form>" (or a school, or a form) to cast only those
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900
##      --fixed-fps 30 -- --probe spell_look_trial

const SYMBOL := {"fire": "M", "water": "wave", "earth": "square", "air": "spiral", "ice": "triangle", "telekinesis": "C", "blades": "barb"}
const SEVEN := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const THREE := ["fire", "air", "telekinesis"]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
const AFTER_F := [3, 10, 22, 45]           # rendered frames (30 fps) after the release
const RUNE_AFTER_F := [3, 10, 22, 45, 90]
const AIM_M := 7.0                         # the floor point aimed at, ahead of the wizard
const SIDE_M := 2.2                        # and this far to the side of the line to the toad
const TILE_W := 800
const SETTLE_F := 20

var d: CreatureDirector
var dest := OS.get_environment("SHOT_DIR")


func _casts() -> Array:
	var out := []
	for f: String in FORMS:
		for sc: String in (SEVEN if f in ["rune", "bolt"] else THREE):
			out.append([sc, f])
	var only := OS.get_environment("ONLY")
	if only != "":
		var keys := only.split(",")
		out = out.filter(func(c: Array) -> bool: return keys.has("%s_%s" % c) or keys.has(c[0]) or keys.has(c[1]))
	return out


func _ready() -> void:
	d = CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), false)
	d.yard.caster.frame_clock = true
	await _frames(45)
	for c: Array in _casts():
		await _cast(String(c[0]), String(c[1]))
	print("SPELL_LOOK_TRIAL done")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		if d.active.size() > 0:
			d.active.front().stagger = 12.0     # (the toad holds still, as in tests/test_trial_spells.gd)
		await get_tree().process_frame


func _aim() -> Vector3:
	var me := d.player()
	var toad: Vector3 = d.active.front().pos() if d.active.size() > 0 else me + Vector3.RIGHT * 9.0
	var fwd := Vector3(toad.x - me.x, 0.0, toad.z - me.z).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var p := Vector3(me.x, 0.0, me.z) + fwd * AIM_M + side * SIDE_M
	return p


func _cast(sc: String, form: String) -> void:
	d.projectiles.clear()
	d.caster.pool.mana = Tuning.f("mana.max")      # (a full pool every cast: the audit shows the spell, not the spark floor)
	d.caster.pool.focus = Tuning.f("focus.max")
	await _frames(SETTLE_F)
	var aim := _aim()
	if form in ["bolt", "beam", "mark", "tether"]:
		aim.y = 1.0
	var input := d.yard.caster
	var synth := StrokeSynth.new(hash(sc + form) & 0xffff)
	var drawn := synth.draw({"symbol": String(SYMBOL[sc]), "ending": form, "noise": 0.15, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var count := d.caster.events.size()
	input.begin(input.wand_hand())
	input.lock_point = aim
	d.wizard.aim_point = aim
	for i in range(1, drawn.size()):
		while input.stroke_time() < drawn.times[i]:
			await get_tree().physics_frame
		input.pen_to(input.stroke.crosshair + drawn.points[i] - drawn.points[0])
	while input.stroke_time() < drawn.released_at:
		await get_tree().physics_frame
	input.release()
	var got := "none"
	if d.caster.events.size() > count:
		var spec: SpellSpec = d.caster.events.back().spec
		got = "%s %s q=%d backfire=%s" % [spec.subject, spec.form, int(spec.quality), str(spec.backfire)]
	print("CAST %s_%s -> %s" % [sc, form, got])
	var at := 0
	var marks: Array = RUNE_AFTER_F if form == "rune" else AFTER_F
	for i in marks.size():
		await _frames(int(marks[i]) - at)
		at = int(marks[i])
		await _shot("trial_%s_%s_%d" % [sc, form, i])


func _shot(tile: String) -> void:
	if dest == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(TILE_W, int(round(float(TILE_W) * float(img.get_height()) / float(img.get_width()))), Image.INTERPOLATE_LANCZOS)
	img.save_png(dest.path_join(tile + ".png"))
	print("SAVED ", tile)
