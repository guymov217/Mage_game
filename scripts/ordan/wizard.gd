class_name Wizard
extends Node3D
## A duelling wizard: Wrecksmith's voxel man (Fighter) with his whole inside kept (Guy's standing order: never hollow):
## flesh, bones that crack, break and sever, and the organs (brain, heart, lungs, spine, guts, arteries); a cut opens onto
## flesh and bone exactly as in Wrecksmith.
## Drawn ALWAYS in Physique "human" (Wrecksmith's detailed look: FineBody / FineHead / FineSmooth, half-size voxels), never
## "classic" or "strong" (Guy's standing order: never blocky, never a gladiator), whatever the graphics setting.
## Everything he looks like lives in ONE place, scripts/ordan/wizard_look.gd (WizardLook); this file is the working body:
## spawn, stand in the duelling stance, take hits, hold the wand.
## Never builds a Match: Combat and Fx must be in the scene (Wizard.stage).

## The only look a wizard is drawn in (Physique.STYLES): the detailed one. Not a number, so not in tuning.
const PHYSIQUE := "human"

## The duelling stance (Fighter.control's arm targets): the wand hand forward and low, the empty hand held up and out.
const STANCE_MAIN := Vector2(0.35, -0.1)
const STANCE_OFF := Vector2(-0.5, -0.3)

var f: Fighter
var robe := Color(0.29, 0.31, 0.39)
var beard := false
var school := "ice"
var glow_color := Color(0.36, 0.89, 0.98)
var face_yaw := 0.0
var identity := "adept"        # who he is drawn as (data/wizard_identities.json, WizardLook)
var hat: WizardHat             # his hat (WizardLook.dress)
var _tip_light: OmniLight3D
var _tip_orb: MeshInstance3D
var _headless := true


## Combat (contacts, blows) and Fx (blood, sparks; silent when headless) once per scene, before any wizard is built.
## Forces the detailed look (Physique.forced is static: a test that calls this puts it back to "" when done).
static func stage(holder: Node, headless: bool) -> void:
	if Combat.current == null or not is_instance_valid(Combat.current) or not Combat.current.is_inside_tree():
		holder.add_child(Combat.new())
	if Fx.current == null or not is_instance_valid(Fx.current) or not Fx.current.is_inside_tree():
		holder.add_child(Fx.new(headless))
	Physique.forced = PHYSIQUE


## A wizard standing at `at`, facing `face_to`, drawn as `identity_` (WizardLook: the adept, the scholar, the master) in a
## robe of colour `robe_`, wand glowing in `school_`'s colour.
static func spawn(holder: Node3D, at: Vector3, face_to: Vector3, robe_: Color, slot: int, school_ := "ice", name_ := "Wizard", identity_ := "adept") -> Wizard:
	Physique.forced = PHYSIQUE
	var w := Wizard.new()
	w.robe = robe_
	w.identity = identity_
	w.beard = identity_ != "adept"
	w.school = school_
	w.glow_color = school_color(school_)
	w._headless = DisplayServer.get_name() == "headless"
	w.name = name_.replace(" ", "_")
	holder.add_child(w)
	var d := face_to - at
	w.face_yaw = atan2(d.x, d.z)
	w.f = Fighter.new()
	WizardLook.prepare(w)
	w.add_child(w.f)
	w.f.build(at, w.face_yaw, {"main": wand_design(), "off": "", "armor": WizardLook.kit(w)},
		{"name": name_, "slot": slot, "team": slot, "bot": false, "team_color": robe_, "skin": WizardLook.skin_of(w), "build": WizardLook.build_of(w)})
	WizardLook.dress(w)
	if Combat.current != null and not Combat.current.fighters.has(w.f):
		Combat.current.fighters.append(w.f)
	w._make_glow()
	return w


## The colour of a school (data/schools.json), for the wand's glow.
static func school_color(id: String) -> Color:
	var fa := FileAccess.open("res://data/schools.json", FileAccess.READ)
	if fa == null:
		return Color.WHITE
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		for s: Dictionary in (parsed as Dictionary).get("schools", []):
			if String(s.get("id", "")) == id:
				return Color.html(String(s.color))
	return Color.WHITE


## The wand: a thin oak rod, the grip at the bottom, a sapphire voxel at the tip (Weapon.tip_world is that voxel).
static func wand_design() -> Dictionary:
	var vox := []
	var n := Tuning.i("wizard.wand_voxels")
	for y in n:
		vox.append([0, y, 0, "wood", "grip" if y < 5 else "blunt"])
	vox.append([0, n, 0, "sapphire", "blunt"])
	return {"name": "Oak wand", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}


func _make_glow() -> void:
	if _headless:
		return
	_tip_light = OmniLight3D.new()
	_tip_light.light_color = glow_color
	_tip_light.light_energy = Tuning.f("wizard.wand_glow_energy")
	_tip_light.omni_range = Tuning.f("wizard.wand_glow_range_m")
	_tip_light.shadow_enabled = false
	add_child(_tip_light)
	_tip_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	var r := Tuning.f("wizard.wand_orb_radius_m")
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.9)
	mat.emission_enabled = true
	mat.emission = glow_color
	mat.emission_energy_multiplier = 3.0
	sm.material = mat
	_tip_orb.mesh = sm
	_tip_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tip_orb)
	_update_glow()


## Where the wand's tip is, in the world (the crystal voxel); the hand when the wand is gone.
func tip() -> Vector3:
	var wpn: Weapon = f.weapons.get("R") if f != null else null
	if wpn != null and is_instance_valid(wpn):
		return wpn.tip_world()
	return f.hand_world("R") if f != null else global_position


func _update_glow() -> void:
	if _tip_light == null:
		return
	var has_wand: bool = f != null and f.weapons.get("R") != null and f.alive
	_tip_light.visible = has_wand
	_tip_orb.visible = has_wand
	if has_wand:
		var p := tip()
		_tip_light.global_position = p
		_tip_orb.global_position = p


func _physics_process(dt: float) -> void:
	if f == null or not is_instance_valid(f) or f.torso == null:
		return
	f.yaw = face_yaw
	f.control(dt, {"main": {"x": STANCE_MAIN.x, "y": STANCE_MAIN.y}, "off": {"x": STANCE_OFF.x, "y": STANCE_OFF.y}, "mx": 0.0, "mz": 0.0})


func _process(_dt: float) -> void:
	_update_glow()
