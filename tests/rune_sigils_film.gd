extends "res://tests/runes_film.gd"
## The rune SIGILS film (docs/style/rune_sigils.md; Guy, 20 Dec: "invest more in the visuals of the runes and the spells; the
## runes' floor mark is too simple"): per school, one take of the carved sigil IN PLAY on the night academy's stage: the
## caster carves a medium rune (its RuneFx and RuneSigil; the blades: the trap's own sigil), the camera holds close on the
## carve and ~2 s of its idle, dollies back to a man's eye 12 m and then 25 m away (the read at range: 4.1, 2.4.1), cuts to a
## 3/4 view, the foe walks onto it, its seal breaks (the crescendo) and its scar stays. Captioned in English with the
## school's sigil and the beat. Not in the gate.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
##     --fixed-fps 30 --write-movie D/<school>.avi -- --probe rune_sigils_film      (ONLY=<school>: one school per run)
## Prints CUT in/out (the take), SHEET <school> <beat> <frame> for the contact sheet (carve, idle, far12, trigger, scar).
## Joined by tools/rune_sigils_edit.py.

const SIGIL_NAME := {
	"fire": "Fire rune: the crown of tongues",
	"water": "Water rune: the drowned wave",
	"earth": "Stone rune: the toothed seal",
	"air": "Air rune: the open gust",
	"ice": "Frost rune: the hexagonal seal",
	"telekinesis": "Mind-hand rune: the lens seal",
	"blades": "Razor rune: the ring of edges",
}
# (the take's clock, seconds since the cast: the carve close, the idle close, the dolly to 12 m and 25 m, then the 3/4 view)
const T_IDLE := 1.0
const T_PULL := 3.0
const T_12 := 3.7
const T_12_HOLD := 4.3
const T_25 := 5.0
const T_25_HOLD := 5.6
const T_WALK := 5.6
const AFTER_SCAR_S := 2.6
const WAY := Vector3(0.35, 0.0, 1.0)     # (the dolly's way out from the sigil: the caster's side, off his line)

var cur := "fire"
var sheet_done := {}
var since_s := 0.0


func _ready() -> void:
	super._ready()
	# (the dolly to 25 m leaves the lab's stage: the night ground goes on under the camera, below the stage's floor)
	var g := MeshInstance3D.new()
	g.name = "FilmGround"
	var pm := PlaneMesh.new()
	pm.size = Vector2(160.0, 160.0)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.11, 0.12, 0.17)
	gm.roughness = 1.0
	g.material_override = gm
	g.position = Vector3(0.0, -0.03, 0.0)
	add_child(g)


func _rreel() -> Array:
	var out := []
	for sc: String in FILM:
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "side", "cut_in": "play",
			"title": String(SIGIL_NAME[sc]), "sub": ""})
	return out


## The foe waits 0.8 m outside this school's circle (earth's and ice's are wider), so he walks onto it in under a second.
func foe_at() -> Vector3:
	return rune_at() - Vector3(0.0, 0.0, RuneSigil.radius(cur, 1) + 0.8)


func _begin(m: Dictionary) -> void:
	cur = String(m.get("school", "fire"))
	sheet_done = {}
	since_s = 0.0
	super._begin(m)


func _sig() -> RuneSigil:
	var r: RuneFx = ms.get("rune")
	if r != null and is_instance_valid(r) and r.sigil != null and is_instance_valid(r.sigil):
		return r.sigil
	if trap != null and is_instance_valid(trap) and trap._sigil != null and is_instance_valid(trap._sigil):
		return trap._sigil
	return null


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## The take's camera: close 3/4 over the carve and the idle; a dolly back along WAY to a man's eye at 12 m and 25 m; then the
## 3/4 view the foe walks into.
func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if c != cam or not bool(ms.get("played", false)):
		super._pose(c, which, m)
		return
	var o := rune_at()
	var way := WAY.normalized()
	var t := since_s
	var eye := Vector3.ZERO
	var look := o
	if t < T_WALK:
		var dist := 3.2
		var up := 2.1
		if t >= T_PULL:
			var u1 := _ease((t - T_PULL) / (T_12 - T_PULL))
			var u2 := _ease((t - T_12_HOLD) / (T_25 - T_12_HOLD))
			dist = lerpf(lerpf(3.2, 12.0, u1), 25.0, u2)
			up = lerpf(lerpf(2.1, 1.7, u1), 1.7, u2)
		eye = o + way * dist + Vector3.UP * up
		look = o + Vector3.UP * lerpf(0.0, 0.25, clampf((dist - 3.2) / 8.8, 0.0, 1.0))
	else:
		eye = o + Vector3(2.9, 2.2, 3.1)
		look = o + Vector3(0.0, 0.55, -0.4)
	c.transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	c.fov = 50.0


## The foe walks on only after the range shots; the old film's range clip and glyph probe are off here.
func _walk() -> void:
	if dummy == null or not is_instance_valid(dummy) or trap == null:
		return
	var go := since_s >= T_WALK and trap.state == "wait"
	dummy.move_world = (Vector3(0.0, 0.0, 1.0) * float(_rl.walk)) if go else Vector3.ZERO


func _process(dt: float) -> void:
	if bool(ms.get("played", false)) and int(fm.get("play_pf", -1)) >= 0:
		since_s = float(Engine.get_physics_frames() - int(fm.play_pf)) / PHYS_HZ
	super._process(dt)
	if not bool(ms.get("played", false)) or trap == null:
		return
	var sg := _sig()
	var beat := ""
	var t := since_s
	var bt := -1.0
	if int(fm.burst_pf) >= 0:
		bt = float(Engine.get_physics_frames() - int(fm.burst_pf)) / PHYS_HZ
	if bt >= 0.0:
		beat = "the seal breaks" if bt < 0.6 else "its scar: what the rune left in the stone"
	elif int(fm.trip_pf) >= 0:
		beat = "a foot inside: it gathers toward the step"
	elif t >= T_WALK:
		beat = "the foe walks onto it"
	elif t >= T_12:
		beat = "seen from %.0f m away" % (12.0 if t < T_12_HOLD + 0.3 else 25.0)
	elif t >= T_IDLE:
		beat = "waiting: the carved sigil breathes"
	else:
		beat = "carved into the floor"
	if _cap_sub != null:
		_cap_sub.text = beat
	# the contact sheet's frames
	if not sheet_done.has("carve") and sg != null and sg.phase == "carve" and sg.carve_f >= 9.0:
		_mark("carve")
	if not sheet_done.has("idle") and t >= T_IDLE + 1.6:
		_mark("idle")
	if not sheet_done.has("far12") and t >= T_12 + 0.3:
		_mark("far12")
	if not sheet_done.has("far25") and t >= T_25 + 0.3:
		_mark("far25")
	if not sheet_done.has("trigger") and bt >= 0.07:
		_mark("trigger")
	if not sheet_done.has("scar") and bt >= AFTER_SCAR_S - 0.2:
		_mark("scar")


func _mark(beat: String) -> void:
	sheet_done[beat] = true
	print("SHEET %s %s %d %.3f" % [cur, beat, _frames, since_s])


func _over() -> bool:
	if not bool(ms.played) or trap == null:
		return false
	if int(fm.burst_pf) < 0:
		return since_s > 16.0
	return float(Engine.get_physics_frames() - int(fm.burst_pf)) / PHYS_HZ >= AFTER_SCAR_S
