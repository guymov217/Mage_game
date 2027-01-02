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
const AirBody := preload("res://scripts/fighter/air_body.gd")

## The duelling stance (Fighter.control's arm marks, data/tuning.json wizard.stance_*): a wizard stands upright and calm,
## the wand arm forward and low with the wand pointing ahead, the empty hand OPEN and low at his side, held a little
## out from the robe (tucked: Fighter.hand_target_local's "tuck", not out in front of him as a boxer's guard).
## `wand_side` "L" (a left-hander, the wand in his left hand): the mirror of it, so his wand is held ahead, never hanging at
## the floor. Each mark goes to the hand Fighter reads it for: "main" is `main_side`'s (Fighter.two_side, the left for a
## left-hander: Wizard._physics_process), "off" the other's.
static func stance_input(wand_side_ := "R", main_side := "R") -> Dictionary:
	var wand := {"x": Tuning.f("wizard.stance_main_x"), "y": Tuning.f("wizard.stance_main_y")}
	var empty := {"x": Tuning.f("wizard.stance_off_x"), "y": Tuning.f("wizard.stance_off_y"), "tuck": Tuning.f("wizard.stance_off_tuck")}
	if wand_side_ == "L":
		wand.x = -float(wand.x)
		empty.x = -float(empty.x)
	if wand_side_ == main_side:
		return {"main": wand, "off": empty, "mx": 0.0, "mz": 0.0}
	return {"main": empty, "off": wand, "mx": 0.0, "mz": 0.0}

var f: Fighter
var robe := Color(0.29, 0.31, 0.39)
var beard := false
var school := "ice"
var glow_color := Color(0.36, 0.89, 0.98)
var face_yaw := 0.0
var _held_yaw := NAN              # his facing while a rune's control takes his turning (NAN: free)
var identity := "adept"        # the build he is drawn in (data/wizard_identities.json: his look's frame, WizardLook)
var look := {}                 # what he looks like (LookData: the look the player designed, or his identity's preset)
var wand_wood := Color(-1, -1, -1)   # his wand's drawn wood (his look's; < 0: the tuning's oak)
var hat: WizardHat             # his hat (WizardLook.dress)
var hands := {}                # his hands drawn smooth with fingers over the forearms' cells (WizardLook.put_hands)
var _tip_light: OmniLight3D
var tip_light_off := false     # the wand's light out (the maker's preview: his colours judged in the room's light only)
var mana_glow := 1.0                 ## the share of the wand-tip glow his mana gives (set_mana_glow)
var _wand: Weapon                # the wand he was given (kept when it leaves his hand: still drawn round)
var _wand_draw: Node3D           # the wand drawn smooth and round over the weapon's voxels (never a stack of cubes)
var _workshop_code := 0


func show_wand_build(code: int) -> void:
	if code != _workshop_code:
		_workshop_code = code
		_wand_len = -1


var _wand_len := -1              # how many of its voxels the drawing reaches (the run left from its foot)
var _tip_orb: MeshInstance3D
var _headless := true
var _stance := {}                # his arm marks as he stands (stance_input), read once per wand hand
var _stance_side := ""
var slot := 0                    # his place in the duel (0: A, 1: B); the magister camera's caster-only layer is his slot's
## Driven by his player (CasterInput) or a bot: the way to walk, in the world, at most 1 long (scaled: 0.7 while drawing),
## and the point the wand arm points at while a stroke is drawn (null: the calm stance).
var move_world := Vector3.ZERO
var aim_point: Variant = null
var hauled := {}                 # {"L"/"R": world point}: an arm in somebody else's grip goes where the grip takes it
## The hub's stride (docs/style/hud_hub.md B1: the Fighter's sprint pace, no fatigue): HubInput sets it while he walks the academy.
var sprint := false
var conduct: WandConduct      # his wand conducts the glyph while he draws (WandConduct: the hand's small motion, the thread)
## (duel core, package B) A dash under way (DuelDodge): the world velocity his feet are told to go at instead of move_world,
## so his own walk does not brake the dash's impulse program (zero: no dash).
var dash_v := Vector3.ZERO
## (duel core, package B) The medium cuts he took (DESIGN "פציעות משנות את ההטלה": חתך בינוני), part name -> {depth: the share
## of the part's flesh depth the deepest cut reached, t: his Fighter.time then}. Recorded from every blow (_note_cut); read by
## CastBody.medium_cut (the casting arm's tremor, the leg's limp) until the cut clots.
var cuts := {}
var _jump_due := false


## Combat (contacts, blows) and Fx (blood, sparks; silent when headless) once per scene, before any wizard is built.
## Forces the detailed look (Physique.forced is static: a test that calls this puts it back to "" when done).
static func stage(holder: Node, headless: bool) -> void:
	if Combat.current == null or not is_instance_valid(Combat.current) or not Combat.current.is_inside_tree():
		holder.add_child(Combat.new())
	# (The blood a cut throws: drops no bigger than his fine voxels, brighter red, a touch lit, read at 12 m: Fx. Set before
	# Fx is made - it makes its meshes and materials as it starts, with the values of the time - and made again if it was.)
	var br := Tuning.arr("wizard.blood_red")
	Fx.set_blood(Tuning.f("wizard.blood_drop_k"), Tuning.f("wizard.blood_glow"), Color(float(br[0]), float(br[1]), float(br[2])))
	if Fx.current == null or not is_instance_valid(Fx.current) or not Fx.current.is_inside_tree():
		holder.add_child(Fx.new(headless))
	Physique.forced = PHYSIQUE


## A wizard standing at `at`, facing `face_to`, drawn as `identity_` (WizardLook: the adept, the scholar, the master) in a
## robe of colour `robe_`, wand glowing in `school_`'s colour.
## `look_` (LookData, docs/style/title_and_maker.md): the look the player designed; empty: the identity's preset, in
## the robe colour `robe_` (bots and tests). A look given draws its own robe and leaves `robe_` unread.
static func spawn(holder: Node3D, at: Vector3, face_to: Vector3, robe_: Color, slot: int, school_ := "ice", name_ := "Wizard", identity_ := "adept", look_ := {}) -> Wizard:
	Physique.forced = PHYSIQUE
	var w := Wizard.new()
	w.robe = robe_
	if look_.is_empty():
		# (The identity as it always was drawn: its build, head, hat and baked colours, the robe given.)
		w.look = {}
		w.identity = identity_
		w.beard = identity_ != "adept"
	else:
		w.look = LookData.clean(look_)
		w.robe = LookData.color("robe", String(w.look.robe))
		w.identity = LookData.build_id(w.look)
		w.beard = LookData.head_id(w.look) != "adept"
		w.wand_wood = LookData.color("wood", String(w.look.wood))
	w.school = school_
	w.glow_color = school_color(school_)
	w._headless = DisplayServer.get_name() == "headless"
	w.name = name_.replace(" ", "_")
	w.slot = slot
	holder.add_child(w)
	var d := face_to - at
	w.face_yaw = atan2(d.x, d.z)
	w.f = Fighter.new()
	w.f.sever_rules = sever_rules()
	WizardLook.prepare(w)
	w.add_child(w.f)
	w.f.build(at, w.face_yaw, {"main": wand_design(), "off": "", "armor": WizardLook.kit(w)},
		{"name": name_, "slot": slot, "team": slot, "bot": false, "team_color": w.robe, "skin": WizardLook.skin_of(w), "build": WizardLook.build_of(w)})
	WizardLook.dress(w)
	# A broken arm still casts ("זרוע שבורה עדיין מטילה, עם העונש מטבלת הפציעות"): its hand keeps the wand, and the line
	# shakes (Caster, CastBody); only a cut-off hand lets it fall.
	w.f.grip_when_broken = true
	for p: VoxelPart in w.f.parts:
		p.cloth_soak_reach = Tuning.f("wizard.cloth_soak_reach")
	w.f.head.blood_reach_k = Tuning.f("wizard.head_blood_reach")
	if Combat.current != null and not Combat.current.fighters.has(w.f):
		Combat.current.fighters.append(w.f)
	w._wand = w.f.weapons.get("R")
	w._make_glow()
	w.conduct = WandConduct.attach(w)
	w.f.hit_taken.connect(w._note_cut)
	w.f.air = AirBody.new(w.f, w)
	return w


## (duel core, package B) Space ("קפיצה"): one jump on his next step (Fighter's own jump: input "jump"). Refused in the air,
## down, dashing, or while a rune's control takes his dodge (ice's root: data/runes.json "takes"). Returns whether it was taken.
func jump() -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_braced_knee"):
		return false
	if is_instance_valid(f) and f.has_meta(&"ord_back_rider"):
		return false
	if is_instance_valid(f) and (f.has_meta(&"ord_heavy_drop") or f.has_meta(&"ord_drag_root") or f.has_meta(&"ord_tide_knee")):
		return false
	if is_instance_valid(f) and f.has_meta(&"winded_gasp"):
		return false
	if f == null or not is_instance_valid(f) or not f.alive or f.state != "stand" or not f.on_ground or f.jump_t > 0.0:
		return false
	if dash_v.length_squared() > 0.0 or RuneTrap.takes(f).has("dodge") or f.has_meta(&"shackle_boot"):
		return false
	if f.has_meta(&"rime_hoop"):
		# The ordinary jump starts with a planted-foot push off the stone.
		f.get_meta(&"rime_hoop").stamp(f)
	if f.has_meta(&"ord_iron_lift"):
		return false
	_jump_due = true
	return true


## (duel core, package B) Whether he is off the floor now (a jump of his own, or thrown): no Ward and no dash in the air
## (DESIGN "קפיצה": באוויר אין זינוק ואין Ward).
func airborne() -> bool:
	return f != null and is_instance_valid(f) and (_jump_due or f.jump_t > 0.0 or (not f.on_ground and f.air_time >= Tuning.f("casting.airborne_min_s")))


## A blow landed: a cut that went into the flesh of a limb, short of the bone, is recorded as that part's medium cut
## (CastBody.cut_depth; the bone reached is a broken bone, Wrecksmith's own fracture).
func _note_cut(_f: Fighter, res: Dictionary) -> void:
	for r: Dictionary in res.get("removed", []):
		var part: VoxelPart = r.get("part")
		if part == null or not is_instance_valid(part) or part == f.torso or part == f.head:
			continue
		var d := CastBody.cut_depth(part, r.get("indices", []))
		var was: Dictionary = cuts.get(part.part_name, {})
		if d > float(was.get("depth", 0.0)):
			cuts[part.part_name] = {"depth": d, "t": f.time}


## Fighter.sever_rules for a wizard (data/tuning.json "wizard.*"): every part of him comes off, the head included, from any
## angle, in two stages (CLAUDE.md, Guy's order; DESIGN "כריתה דורשת שני שלבים").
static func sever_rules() -> Dictionary:
	return {"stage_lost_share": Tuning.f("wizard.sever_stage_lost_share"), "neck_band_m": Tuning.f("wizard.neck_band_m"),
		"neck_trunk_m": Tuning.f("wizard.neck_trunk_m"), "neck_r_m": Tuning.f("wizard.neck_r_m"),
		"neck_stump_r_m": Tuning.f("wizard.neck_stump_r_m"), "neck_spine_r_m": Tuning.f("wizard.neck_spine_r_m"),
		"neck_spine_back_m": Tuning.f("wizard.neck_spine_back_m"),
		"neck_hp_share": Tuning.f("wizard.neck_hp_share"), "end_min_share": Tuning.f("wizard.end_min_share"),
		"end_gone_share": Tuning.f("wizard.end_gone_share"), "stage_window": Tuning.f("wizard.sever_stage_window"),
		"neck_tilt_max": Tuning.f("wizard.neck_tilt_max_deg"), "blast_keep_share": Tuning.f("wizard.blast_keep_share"),
		"legs_drop": Tuning.i("wizard.legs_drop") != 0,
		"bisect_min_J": Tuning.f("wizard.bisect_min_J"), "bisect_blast_min_J": Tuning.f("wizard.bisect_blast_min_J"),
		"bisect_half_share": Tuning.f("wizard.bisect_half_share"), "bisect_soak_m": Tuning.f("wizard.bisect_soak_m"),
		"bisect_stream_s": Tuning.f("wizard.bisect_stream_s")}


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


## The wand: a thin oak rod, the grip at the bottom, a sapphire voxel at the tip (Weapon.tip_world is that voxel). These are
## its body for the physics; it is DRAWN smooth (_update_wand): a round tapered rod, never the voxels' square stack.
static func wand_design() -> Dictionary:
	var vox := []
	var n := Tuning.i("wizard.wand_voxels")
	for y in n:
		vox.append([0, y, 0, "wood", "grip" if y < Tuning.i("wizard.wand_grip_voxels") else "blunt"])
	vox.append([0, n, 0, "sapphire", "blunt"])
	return {"name": "Oak wand", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}


func _make_glow() -> void:
	if _headless:
		return
	_wand_draw = Node3D.new()
	_wand_draw.name = "WandDrawn"
	_wand_draw.top_level = true
	_wand_draw.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_wand_draw)
	_tip_light = OmniLight3D.new()
	_tip_light.light_color = glow_color
	_tip_light.light_energy = Tuning.f("wizard.wand_glow_energy")
	_tip_light.omni_range = Tuning.f("wizard.wand_glow_range_m")
	_tip_light.shadow_enabled = false
	_tip_light.light_cull_mask = 0xFFFFFFFF & ~WizardLook.LargeHand.LAYER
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


## The live voxels from the wand's foot up, unbroken (a wand snapped short is drawn short).
static func wand_run(wpn: Weapon) -> int:
	var n := 0
	for i in wpn.vox.size():
		if wpn.alive.size() > i and wpn.alive[i] == 0:
			break
		n += 1
	return n


## The round wand over `run` of the weapon's voxels (each `vs` across, the first centred on the origin, up its +y):
## a tapered oak rod, a wrapped grip and a pommel at its foot, a brass ferrule under the crystal.
static func wand_meshes(run: int, total: int, vs: float, wood_ := Color(-1, -1, -1)) -> Array:
	var out: Array = []
	if run <= 0:
		return out
	var foot := -vs * 0.5
	var wood_top := (float(mini(run, total)) - 0.5) * vs
	var length := float(total) * vs
	var r0 := Tuning.f("wizard.wand_radius_grip_m")
	var r1 := Tuning.f("wizard.wand_radius_tip_m")
	var sides := Tuning.i("wizard.wand_sides")
	var r_at := func(y: float) -> float: return lerpf(r0, r1, clampf((y - foot) / length, 0.0, 1.0))
	var wood := Color.hex((Tuning.i("wizard.wand_wood_hex") << 8) | 0xff) if wood_.r < 0.0 else wood_
	var grip := Color.hex((Tuning.i("wizard.wand_grip_hex") << 8) | 0xff)
	var brass := Color.hex((Tuning.i("wizard.wand_cap_hex") << 8) | 0xff)
	var shaft := CylinderMesh.new()
	shaft.height = wood_top - foot
	shaft.bottom_radius = r_at.call(foot)
	shaft.top_radius = r_at.call(wood_top)
	shaft.radial_segments = sides
	shaft.rings = 1
	out.append([shaft, Vector3(0.0, (foot + wood_top) * 0.5, 0.0), wood, 0.55])
	var gtop := minf(wood_top, foot + length * Tuning.f("wizard.wand_grip_share"))
	var gk := Tuning.f("wizard.wand_grip_k")
	var gm := CylinderMesh.new()
	gm.height = gtop - foot
	gm.bottom_radius = r_at.call(foot) * gk
	gm.top_radius = r_at.call(gtop) * gk
	gm.radial_segments = sides
	gm.rings = 1
	out.append([gm, Vector3(0.0, (foot + gtop) * 0.5, 0.0), grip, 0.8])
	var pom := SphereMesh.new()
	pom.radius = r0 * gk * 1.05
	pom.height = pom.radius * 2.0
	pom.radial_segments = sides
	pom.rings = sides / 2
	out.append([pom, Vector3(0.0, foot, 0.0), brass, 0.35])
	if run >= total:
		var fe := CylinderMesh.new()
		fe.height = vs * 0.6
		fe.bottom_radius = r_at.call(wood_top) * 1.1
		fe.top_radius = r_at.call(wood_top) * 1.5
		fe.radial_segments = sides
		fe.rings = 1
		out.append([fe, Vector3(0.0, wood_top - vs * 0.1, 0.0), brass, 0.35])
	if run > total:
		# The crystal (the sapphire voxel): a small faceted bead, under the glow's orb while he holds it.
		var cr := SphereMesh.new()
		cr.radius = r1 * 1.8
		cr.height = r1 * 4.0
		cr.radial_segments = 6
		cr.rings = 2
		out.append([cr, Vector3(0.0, float(total) * vs, 0.0), Weapon.voxel_color("sapphire", "blunt"), 0.15])
	return out


func _update_wand() -> void:
	if _wand_draw == null:
		return
	if _wand == null or not is_instance_valid(_wand) or not _wand.is_inside_tree():
		_wand_draw.visible = false
		return
	if _wand.vis != null and _wand.vis.layers != 0:
		WizardLook.mask_coarse_mesh(_wand.vis)
	var run := wand_run(_wand)
	if run != _wand_len:
		_wand_len = run
		for c in _wand_draw.get_children():
			c.queue_free()
		var pieces := wand_meshes(run, _wand.vox.size() - 1, _wand.vs, wand_wood)
		if _workshop_code != 0:
			const Parts := preload("res://scripts/duel/wand_parts.gd")
			for i in 3:
				var which := Parts.part(_workshop_code,i)
				var piece := int([0,3,4][i])
				if which!=0 and piece < pieces.size():
					pieces[piece][2]=Color(Parts.PAINT[i][which])
		for m: Array in pieces:
			var mi := MeshInstance3D.new()
			mi.mesh = m[0]
			mi.position = m[1]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = m[2]
			mat.roughness = m[3]
			mi.material_override = mat
			_wand_draw.add_child(mi)
	_wand_draw.visible = true
	_wand_draw.global_transform = _wand.vis.global_transform if _wand.vis != null else _wand.global_transform
	if _wand.has_meta(&"aq_grip"):
		_wand_draw.global_transform *= _wand.get_meta(&"aq_grip")


## Where the wand's tip is, in the world (the crystal voxel), in whichever hand holds it (a left-hander's: his left);
## that hand when the wand is gone.
func tip() -> Vector3:
	if f == null:
		return global_position
	var side := wand_side()
	var wpn: Weapon = f.weapons.get(side)
	if wpn != null and is_instance_valid(wpn):
		if wpn.has_meta(&"aq_grip"):
			return wpn.to_global(wpn.get_meta(&"aq_grip") * wpn.to_local(wpn.tip_world()))
		return wpn.tip_world()
	return f.hand_world(side)


## The wand he holds (in either hand), or null.
func held_wand() -> Weapon:
	if f == null:
		return null
	var wpn: Weapon = f.weapons.get(wand_side())
	return wpn if wpn != null and is_instance_valid(wpn) else null


## His mana reads at the wand's tip ("המאנה נראית כזוהר בקצה השרביט"): `frac` 0..1 of mana.max dims the tip's light and
## shrinks its orb down to wizard.wand_glow_mana_min / wizard.wand_orb_mana_min of the full glow at empty (the Caster sets
## it every physics step).
func set_mana_glow(frac: float) -> void:
	mana_glow = clampf(frac, 0.0, 1.0)
	if _tip_light == null:
		return
	_tip_light.light_energy = Tuning.f("wizard.wand_glow_energy") * lerpf(Tuning.f("wizard.wand_glow_mana_min"), 1.0, mana_glow)
	var k := lerpf(Tuning.f("wizard.wand_orb_mana_min"), 1.0, mana_glow)
	_tip_orb.scale = Vector3.ONE * k * (f.grown if f != null and is_instance_valid(f) else 1.0)


func _update_glow() -> void:
	if _tip_light == null:
		return
	var has_wand: bool = held_wand() != null and f.alive
	var bright := has_wand and not has_meta(&"soot_ink") and not has_meta(&"dark_wand")
	_tip_light.visible = bright and not tip_light_off
	_tip_orb.visible = bright
	if has_wand:
		var p := tip()
		# A spell originates at the physical tip. The crystal belongs on
		# the seated wand, including the shoulder roll during a light hit.
		if _wand_draw != null and _wand_draw.visible and held_wand() == _wand:
			p = _wand_draw.global_transform * _wand.to_local(_wand.tip_world())
		_tip_light.global_position = p
		_tip_orb.global_position = p


func _physics_process(dt: float) -> void:
	if f == null or not is_instance_valid(f) or f.torso == null:
		return
	# A rune's control that takes his turning (telekinesis's hang: data/runes.json statuses "takes"): his facing is held
	# where it was when it caught him, whoever asks it to turn (the player's camera, a bot).
	if RuneTrap.takes(f).has("turn"):
		if is_nan(_held_yaw):
			_held_yaw = face_yaw
		face_yaw = _held_yaw
	else:
		_held_yaw = NAN
	f.yaw = conduct.body_yaw(face_yaw, dt) if conduct != null else face_yaw
	f.yaw += RuneTrap.struggle_yaw(f)   # (frost's root: he twists on his frozen boots, fighting it; rune ice params.struggle_deg)
	var ws := wand_side()
	# A left-hander's wand is his main weapon: Fighter's main side is his left (its marks, and the mirrored grip of a blade
	# held from the left; with the right hand's grip the left wand sagged and shook on its way to the point).
	if not f.two_handed and f.two_side != ws and f.weapons.get(ws) != null:
		f.two_side = ws
	if _stance.is_empty() or ws + f.two_side != _stance_side:
		_stance_side = ws + f.two_side
		_stance = stance_input(ws, f.two_side)
	_square_feet()
	if f.growing != null:     # (made larger or smaller, or one hand of his: GrowingWizard)
		f.growing.step(dt)
	f.control(dt, conduct.shape(drive_input(), dt) if conduct != null else drive_input())


## What he is told this physics step (Fighter.control's input): the stance, the walk (move_world in his own frame) and,
## while drawing, the wand arm pointed at the locked point (wand_mark).
func drive_input() -> Dictionary:
	var react := RuneTrap.reaction(f)
	# Only the voluntary walk is affected. Reactions, jumps, a dash,
	# wand strokes, aim and the caller's move_world stay independent.
	var step_wish := move_world
	if is_instance_valid(f) and f.has_meta(&"psychic_step"):
		step_wish = f.get_meta(&"psychic_step").drive(move_world)
	if step_wish.length_squared() < 1e-6 and aim_point == null and react.is_empty() and not f.has_meta(&"wipe_ink") and hauled.is_empty() and (f.growing == null or f.growing.hands.is_empty()) and not f.has_meta(&"lift_brim") and not f.has_meta(&"ord_hat_hand") and not f.has_meta(&"glass_arms") and not _jump_due and dash_v.length_squared() == 0.0:
		return _stance
	var inp := _stance.duplicate(true)
	if _jump_due:
		_jump_due = false
		inp["jump"] = true   # (Fighter: one jump, once, off the floor)
	# What a rune's hit makes his body do itself for a moment (RuneTrap.reaction, rune.react): never the wand hand.
	if react.has("cover"):
		var RX: Dictionary = Tuning.value("rune.react")
		var cm: Array = RX.cover_mark
		var free := "off" if wand_side() == f.two_side else "main"
		inp[free] = {"x": float(cm[0]) * (-1.0 if wand_side() == "L" else 1.0), "y": float(cm[1]), "tuck": 0.0}
	# A raised free hand sweeps a face stain away. The wand arm and aim stay free.
	if f.has_meta(&"wipe_ink"):
		var side_mark := -1.0 if wand_side() == "L" else 1.0
		var sweep := float(f.get_meta(&"wipe_ink"))
		var glove := "off" if wand_side() == f.two_side else "main"
		inp[glove] = {"x": side_mark * lerpf(-0.47, 0.29, sweep), "y": 0.85, "tuck": 0.0}
	if react.has("kneel"):
		inp["kneel"] = true
	# A spare hand sweeps up under the brim. Leave the wand arm alone.
	if f.has_meta(&"lift_brim"):
		var lift := float(f.get_meta(&"lift_brim"))
		var lifting_side := -1.0 if wand_side() == "L" else 1.0
		var brim_hand := "off" if wand_side() == f.two_side else "main"
		inp[brim_hand] = {"x": lifting_side * lerpf(-0.18, 0.30, lift), "y": lerpf(0.63, 1.03, lift), "tuck": 0.0}
	# His feet run away on glass and his arms go round for balance, the wand's too while he draws nothing (glass_boots.gd).
	if f.has_meta(&"glass_arms"):
		var round_ := float(f.get_meta(&"glass_arms"))
		var out_ := -1.0 if wand_side() == "L" else 1.0
		inp["off" if wand_side() == f.two_side else "main"] = {"x": -out_ * (0.6 + 0.3 * cos(round_)), "y": 0.8 + 0.5 * sin(round_), "tuck": 0.0}
		if aim_point == null:
			inp["main" if wand_side() == f.two_side else "off"] = {"x": out_ * (0.6 + 0.3 * cos(round_)), "y": 0.8 - 0.5 * sin(round_), "tuck": 0.0}
	# (Social rooms: he straightens his hat with the empty hand. HatGesture)
	if f.has_meta(&"ord_hat_hand"):
		var hat_mark: Dictionary = f.get_meta(&"ord_hat_hand").mark()
		if not hat_mark.is_empty():
			inp["off" if wand_side() == f.two_side else "main"] = hat_mark
	if f.has_meta(&"ord_frenzy"):
		var blood_chase := f.get_meta(&"ord_frenzy") as Node
		if is_instance_valid(blood_chase):
			step_wish = blood_chase.approach(f,step_wish)
	var walk := step_wish
	if dash_v.length_squared() > 0.0:
		walk = dash_v.normalized()   # (a dash: his feet go its way; DuelDodge drives the body at its speed)
	if react.has("recoil"):
		# (fire's heat: he backs out of the pillar through his own legs, rune.react recoil_mps, whatever he was told)
		walk = RuneTrap.reaction_way(f, "recoil") * float(Tuning.value("rune.react").recoil_mps)
	var local := Quaternion(Vector3.UP, f.yaw).inverse() * walk
	inp.mx = local.x
	inp.mz = local.z
	if f.has_meta(&"ord_back_rider") and dash_v.is_zero_approx():
		var rider: Dictionary = f.get_meta(&"ord_back_rider")
		inp.mx *= float(rider.slow)
		inp.mz *= float(rider.slow)
		inp.erase("jump")
	if sprint and not f.has_meta(&"shackle_boot"):
		inp["sprint"] = true
	if f.has_meta(&"winded_gasp"):
		inp.erase("sprint")
		inp.erase("jump")
	# What a rune's control takes from him (data/runes.json statuses: takes): ice's root takes his step and his dodge.
	var taken := RuneTrap.takes(f)
	if taken.has("step"):
		inp.mx = 0.0
		inp.mz = 0.0
		inp.erase("sprint")   # (a rooted wizard cannot sprint either: the rune's root is taken after his sprint)
	if taken.has("dodge"):
		inp.erase("jump")
		inp.erase("dash")
	if aim_point is Vector3:
		var side := wand_side()
		var mk := wand_mark(aim_point, side)
		inp["main" if side == f.two_side else "off"] = conduct.mark(mk, side) if conduct != null else mk
	if f.growing != null:
		for side: String in f.growing.hands:
			var large: Dictionary = f.growing.mark(side)
			if not large.is_empty() and (side != wand_side() or aim_point == null):
				inp["main" if side == f.two_side else "off"] = large
	for side: String in hauled:
		inp["main" if side == f.two_side else "off"] = wand_mark(hauled[side], side)
	return inp


## The hand that holds the wand ("R", or "L" after a swap; "R" when he has none).
func wand_side() -> String:
	if f!=null and f.has_meta(&"ord_pick_claim"):
		var spare: String = preload("res://scripts/duel/pairs/pick_claim.gd").bare(self)
		if spare!="":
			return spare
	if f != null and f.weapons.get("R") == null and f.weapons.get("L") != null:
		return "L"
	return "R"


## The wand hand's mark (Fighter.control's "main"/"off" x and y) that points the wand at `at`: the doc's cue ("היריב עדיין
## קורא את הקסם": "the wand itself points at the locked point"). A held blade lies along the line its mark asks for
## (Fighter's aim_dir: the mark's way out from the middle of the pane, a quarter turn at its edge), so the mark is that
## line inverted, from where the hand is to `at`. (Step 2 put the hand on the line from the shoulder instead, and the
## wand, lying along its mark, pointed 15-20 degrees off.) Held to the range a calm arm takes (not a low stoop, not over
## the head). While he draws, WandConduct.mark moves it a little with the glyph.
func wand_mark(at: Vector3, side := "R") -> Dictionary:
	var m := WandConduct.mark_of(Quaternion(Vector3.UP, f.yaw).inverse() * (at - f.hand_world(side)))
	var clamp_ := CastBody.beetle_load(self,side)
	if not clamp_.is_empty():
		m.x *= float(clamp_.reach)
		m.y = maxf(-0.5,m.y*float(clamp_.reach)-float(clamp_.sag))
		return {"x":m.x,"y":m.y,"tuck":1.0-float(clamp_.reach)}
	return {"x": m.x, "y": m.y}


## A wizard standing still sets his feet square under his hips, one at a time (Fighter._stance_feet's own step, with
## no lead foot: a duellist's calm stand, not a boxer's step). A foot left a step out by how he landed or a shove is
## stepped back under him, a few tries at most until he moves again. His robe's skirt is cut for this stand
## (data/wizard_identities.json "tailored_stance"): with one foot ahead it opened down the middle.
var _square_tries := {"L": 0, "R": 0}
func _square_feet() -> void:
	if f.state != "stand" or not f.alive or f.kick_timer > 0.0:
		return
	var hv := Vector2(f.torso.linear_velocity.x, f.torso.linear_velocity.z).length()
	if hv > Tuning.f("wizard.square_feet_still_mps"):
		_square_tries.L = 0
		_square_tries.R = 0
		return
	var ft_l = f.feet.get("L")
	var ft_r = f.feet.get("R")
	if ft_l == null or ft_r == null or bool(ft_l.swing) or bool(ft_r.swing):
		return
	var yaw_q := Quaternion(Vector3.UP, f.yaw)
	var off := Tuning.f("wizard.square_feet_off_m") * f.S
	var worst := ""
	var worst_d := off
	for sd in ["L", "R"]:
		var th: VoxelPart = f.by_name.get("thigh" + sd)
		var sh: VoxelPart = f.by_name.get("shin" + sd)
		if th == null or sh == null or th.severed or sh.severed or int(_square_tries[sd]) >= Tuning.i("wizard.square_feet_tries"):
			continue
		var nb: Vector3 = f.torso.global_position + yaw_q * Vector3(th.pa.x * f.grown * 1.15, 0.0, 0.0)
		var ftp: Dictionary = f.feet[sd]
		var d := Vector2(ftp.anchor.x - nb.x, ftp.anchor.z - nb.z).length()
		if d > worst_d:
			worst_d = d
			worst = sd
	if worst == "":
		return
	var fw: Dictionary = f.feet[worst]
	_square_tries[worst] = int(_square_tries[worst]) + 1
	fw.swing = true
	fw.from = fw.anchor
	fw.s = 0.0
	fw.half = int(floor(f.gait_phase / PI))


func _process(_dt: float) -> void:
	WizardLook.hands_live(self)
	WizardLook.sleeves_fall(self, _dt)
	_update_wand()
	_update_glow()
