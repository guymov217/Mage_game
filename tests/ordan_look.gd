extends Node3D
## The wizard's look study (main.gd --probe ordan_look): the courtyard's night light, one identity at a time (or the
## wizard beside Wrecksmith's detailed gladiator), stills from set angles. Drawing only; nothing here is a test.
##   SHOT_DIR=dir   where the PNGs go (required)
##   MODE=ident     ID=<identity>: look_<id>_front, _34, _side, _face, _back, _hands
##   MODE=vs        ID=<identity>: the wizard and a gladiator of the detailed look (build "hero") side by side: vs_front, vs_34
##   MODE=hat       ID=<identity>: a hard blow on the hat at 1.6 s; hat_before, hat_flying, hat_after
##   MODE=row       all identities in a row: row_front, row_far (20 m)
##   MODE=far       all identities in a row seen from the duel distance (12 m): far12_front, far12_34

var court: Courtyard
var cam: Camera3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var mode := OS.get_environment("MODE")
var ident := OS.get_environment("ID")
var wizards: Array = []
var glad: Fighter
var done := {}
var shots: Array = []      # [name, at_t, eye (relative to the target), target, fov]
const AT := Vector3(-7.0, 0.0, -2.0)
const FWD := Vector3(1.0, 0.0, 0.0)      # the way the wizards face (toward the fountain)
const RIGHT := Vector3(0.0, 0.0, -1.0)   # (FWD.z, 0, -FWD.x): the camera's right as it faces him


func _ready() -> void:
	seed(7)
	if ident == "":
		ident = "adept"
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	cam = court.cam
	if OS.get_environment("NEUTRAL") == "1":
		# (A check of the colours: white light, no fog.)
		for n in court.get_children():
			if n is WorldEnvironment:
				(n as WorldEnvironment).environment.ambient_light_color = Color(1, 1, 1)
				(n as WorldEnvironment).environment.fog_enabled = false
			if n is DirectionalLight3D:
				(n as DirectionalLight3D).light_color = Color(1, 1, 1)
	var robes := {"adept": Tuning.i("look.robe_a_hex"), "scholar": -1, "master": -1}
	match mode:
		"vs":
			wizards.append(_wizard(ident, AT - RIGHT * 0.55))
			glad = Fighter.new()
			add_child(glad)
			glad.build(AT + RIGHT * 0.55, atan2(FWD.x, FWD.z), {"main": Wizard.wand_design(), "off": "", "armor": []},
				{"name": "Gladiator", "slot": 3, "team": 3, "bot": false, "team_color": Color(0.62, 0.1, 0.08), "build": "hero"})
			if Combat.current != null:
				Combat.current.fighters.append(glad)
			var c := AT + Vector3(0, 1.05, 0)
			shots = [["vs_front", 1.6, Vector3(0, 0.25, 3.3), c, 42.0], ["vs_34", 2.0, Vector3(2.2, 0.35, 2.5), c, 42.0]]
		"row", "far":
			var ids := WizardLook.identities()
			for i in ids.size():
				wizards.append(_wizard(String(ids[i]), AT + RIGHT * ((float(i) - 1.0) * 1.5)))
			var c2 := AT + Vector3(0, 1.1, 0)
			shots = [["row_front", 1.6, Vector3(0.0, 0.3, 5.0), c2, 45.0], ["row_far", 2.0, Vector3(4.0, 2.5, 19.0), c2, 30.0]]
			if mode == "far":
				# The duel distance (12 m) at the player camera's height and a gameplay field of view.
				shots = [["far12_front", 1.6, Vector3(0.0, 0.6, 12.0), c2, 60.0], ["far12_34", 2.0, Vector3(6.0, 0.6, 10.4), c2, 60.0]]
		_:
			wizards.append(_wizard(ident, AT))
			var c3 := AT + Vector3(0, 1.08, 0)
			var head := AT + Vector3(0, 1.72, 0)
			shots = [
				["look_%s_front" % ident, 1.5, Vector3(0, 0.15, 3.0), c3, 45.0],
				["look_%s_34" % ident, 1.8, Vector3(2.1, 0.3, 2.2), c3, 45.0],
				["look_%s_side" % ident, 2.1, Vector3(3.0, 0.15, 0.05), c3, 45.0],
				["look_%s_back" % ident, 2.4, Vector3(-1.6, 0.4, -2.6), c3, 45.0],
				["look_%s_face" % ident, 2.7, Vector3(0.55, 0.05, 1.05), head + Vector3(0, 0.08, 0), 40.0],
				["look_%s_facefront" % ident, 2.85, Vector3(0.0, 0.0, 0.75), head + Vector3(0, 0.02, 0), 35.0],
				["look_%s_hands" % ident, 3.0, Vector3(0.2, 0.25, 1.6), AT + Vector3(0, 1.0, 0) + FWD * 0.2, 42.0],
			]
			if mode == "hat":
				shots = [["hat_before", 1.5, Vector3(1.6, 0.4, 2.4), c3, 48.0], ["hat_flying", 1.75, Vector3(1.6, 0.4, 2.4), c3, 48.0], ["hat_after", 3.2, Vector3(1.6, 0.6, 2.8), c3 + Vector3(0, -0.3, 0), 55.0]]


func _wizard(id: String, at: Vector3) -> Wizard:
	var robe_hex := String(WizardLook.identity(id).get("robe_hex", "#4a4f63"))
	return Wizard.spawn(court, at, at + FWD * 5.0, Color.html(robe_hex), wizards.size(), "ice", "Wizard " + id, id)


func _physics_process(dt: float) -> void:
	t += dt
	if glad != null and is_instance_valid(glad) and glad.torso != null:
		glad.yaw = atan2(FWD.x, FWD.z)
		glad.control(dt, {"main": {"x": 0.35, "y": -0.1}, "off": {"x": -0.3, "y": -0.3}, "mx": 0.0, "mz": 0.0})
	if mode == "hat" and t >= 1.6 and not done.has("blow"):
		done["blow"] = true
		var w: Wizard = wizards[0]
		var hd := w.f.head
		var p := hd.global_transform * Vector3(0.0, hd.half_ext.y * 0.9, hd.half_ext.z)
		var res: Dictionary = w.f.apply_hit(hd, {"impulse": 45.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": (hd.global_transform.basis.orthonormalized() * Vector3(0.0, -0.15, -1.0)).normalized(), "weapon": true})
		print("BLOW hat_alive=%s flown=%s res=%s" % [w.hat.ad.get("alive", -1), w.hat.flown, res.keys()])
	for s in shots:
		var o: Vector3 = s[2]
		_still(s[0], s[1], s[3] + RIGHT * o.x + Vector3.UP * o.y + FWD * o.z, s[3], s[4])
	if t >= float(shots[-1][1]) + 0.3:
		for w: Wizard in wizards:
			print("WIZ %s build=%s physique=%s hat=%s" % [w.identity, w.f.build_pref, Physique.current(), w.hat != null])
		Physique.forced = ""
		get_tree().quit(0)


func _still(nm: String, at_t: float, at: Vector3, look: Vector3, fov: float) -> void:
	if done.has(nm):
		return
	if t >= at_t - 0.1 and not done.has(nm + "_pose"):
		done[nm + "_pose"] = true
		cam.position = at
		cam.look_at(look)
		cam.fov = fov
	if t >= at_t:
		done[nm] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null and shot_dir != "":
			img.save_png(shot_dir.path_join(nm + ".png"))
			print("SAVED ", nm)
