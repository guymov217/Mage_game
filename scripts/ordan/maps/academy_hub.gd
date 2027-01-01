class_name AcademyHub
extends Node3D
## The Academy of Ordan as the game's menu (docs/DESIGN.md "האקדמיה כתפריט", "ממשק"; docs/style/hud_hub.md part B): a
## walkable night academy. You walk to the great hall to find a duel; the library, the lab, the wand house and the five
## towers are places, not screens. Built in code from the tools/gen_hub_art.py kit; every wall, roof, stair and prop is a
## Breakable (HubKit) and the academy repairs what breaks (HubRepair); the bound is the academy ward (HubWard).
##
## Plan (metres; the spawn at (0, 0), +y north; HubKit.at converts to the game's frame):
##   entrance court   x -12.5..12.5, y -2..19: the arrival arch (south), the arrival rondel and brass lines to every door,
##                    the Waystand at (-4.5, 6.5), benches, lamp posts, braziers framing the hall's steps
##   hall steps       y 19..25, 12 m wide, 6 risers of 0.16 m (a ramp under them)
##   great hall       x -14.5..14.5, y 25..58 on its podium: the duel arch (y 48), the Duel and Ranked daises (y 44),
##                    the training dais by its side arch, the duel board (west wall), the seeing pool, side doors to the
##                    tower walk; the hall bell on the arch
##   library          its vestibule x -20.5..-12.5, y 2.5..14.5 (door from the court at (-12.5, 8.5)) with the spellbook
##                    lectern; the library's own mass behind it (lit windows; its door closed: not built yet)
##   lab tower        12-sided, centre (24, 8.5), through the east door into the practice lab
##   wand house       x 14..31, y -18..-5, door (16.5, -5) with a working counter
##   practice yard    x -39..-15, y -29..-5, gate (-15, -7): free casting at dummies and cover; the academy repairs
##   five towers      Elements (-32, 46), Forces (-24, 70), Mind (0, 78), Life and Death (24, 70), Meta (32, 46): each its
##                    own roof, banners and a set of glyph challenges at its door
##   the ward         x -48..36, y -34..84
## The spawn faces the great hall's open doors: the brightest warm area in view (the main sign, no words).
## The Duel and Training daises queue for the academy bot. The Ranked dais
## offers the Duel hall on [E] only when this session has a league server.
## Simply stepping on that dais never joins an online queue.

const COURT := Rect2(-12.5, -2.0, 25.0, 21.0)          # plan x, y, w, h
const HALL := Rect2(-14.5, 25.0, 29.0, 33.0)
const YARD := Rect2(-39.0, -29.0, 24.0, 24.0)
const WARD := Rect2(-48.0, -34.0, 84.0, 118.0)
const HALL_DOOR := Vector2(0.0, 25.0)
const LIBRARY_DOOR := Vector2(-12.5, 8.5)
const LAB_DOOR := Vector2(12.5, 8.5)
const WAND_DOOR := Vector2(16.5, -5.0)
const YARD_GATE := Vector2(-15.0, -7.0)
const LECTERN := Vector2(-17.0, 8.5)
## The robing room (docs/style/title_and_maker.md 3): a small room off the court's east wall, its door in the east wall's
## bay at y 0.5; the mirror on its east wall, the robing dais before it. Its walls x 13..19, y -2.3..2.4 (clear of the
## lab tower's ring to the north-east and of the wand house's approach to the south).
const ROBING_DOOR := Vector2(12.5, 0.5)
const ROBING_X := Vector2(13.0, 19.0)
const ROBING_Y := Vector2(-1.9, 2.0)          # the south and north walls' lines
const ROBING_DAIS := Vector2(16.5, 0.1)
const MIRROR := Vector2(17.95, 0.1)
const PATH_TO_ROBING := [Vector2(0, 0), Vector2(12.0, 0.5), Vector2(14.6, 0.3)]
const PATH_TO_MIRROR := [Vector2(14.6, 0.3), Vector2(16.5, 0.1)]
## The named arrival points (title_and_maker.md 1.3): where Continue puts him, saved as hub_place when he passes within
## robing.place_m of one. [plan position, plan point he faces, floor height (the hall's podium)].
const ARRIVALS := {
	"court": [Vector2(0, 0), Vector2(0, 25), 0.0],
	"hall": [Vector2(0, 28.5), Vector2(0, 48), 0.96],
	"yard": [Vector2(-19.0, -9.0), Vector2(-23.0, -11.0), 0.0],
	"library": [Vector2(-15.0, 8.5), Vector2(-17.0, 8.5), 0.0],
	"robing": [Vector2(13.6, 0.5), Vector2(17.95, 0.3), 0.0],
}
const TOWERS := [
	["elements", Vector2(-32, 46), "The Tower of the Elements"],
	["forces", Vector2(-24, 70), "The Tower of Forces"],
	["mind", Vector2(0, 78), "The Tower of the Mind"],
	["lifedeath", Vector2(24, 70), "The Tower of Life and Death"],
	["meta", Vector2(32, 46), "The Tower of the Arcane"],
]
## The brass line from the spawn to the great hall, as a wizard walks it (plan): the walking-time test follows it.
const PATH_TO_HALL := [Vector2(0, 0), Vector2(0, 19.0), Vector2(0, 25.6)]
const PATH_TO_DAIS := [Vector2(0, 0), Vector2(0, 19.0), Vector2(0, 26.0), Vector2(-4.0, 30.0), Vector2(-4.5, 44.0)]

signal study_requested(station: int)
signal tower_requested(door: HubSpot)
signal workshop_requested
signal course_requested
signal night_watch_requested
signal lab_requested
signal duel_requested(mode: String)
signal book_toggled(open: bool)
signal maker_requested                 # [E] at the robing room's mirror (AcademySession opens the maker)

var league_available := false       # explicit server configured by AcademySession
var visuals := true
var trim: RefCounted
var kit: HubKit
var repair: HubRepair
const YardRelay := preload("res://scripts/ordan/hub/yard_relay.gd")
var yard_relay: YardRelay
var ward: HubWard
var astronomy_spot: HubSpot
var study_spots: Array[HubSpot] = []
var spots: Array = []            # HubSpot
var daises := {}                 # mode -> {pos (Vector3), locked, cups: [MeshInstance3D], light, spot}
var wizard: Wizard
var magister: MagisterCam
var caster: CasterInput
var lights: Array = []           # every light the hub made (budget)
var arch_grille: Breakable
var arch_curtain: MeshInstance3D
var arrival_shimmer: MeshInstance3D
var hall_floor_y := 0.96
var queued := ""                 # the mode queued for ("" none)
var _on_dais := ""               # queue on stepping onto a circle, never from simply remaining there
var queue_t := 0.0
var found := false
var entered := false              # the found duel was entered (once)
var accept_t := 0.0
var book_open := false
var book_cam: Camera3D
var focus: HubSpot               # the spot the prompt is shown for
var card_spot: HubSpot           # the spot whose card is up
var ui: Node                     # HubUI (AcademySession's), or null
var _arrive_t := 0.0
var _bell: Breakable
## Walk the player along a plan path by his own controls (the camera's yaw and the forward key): tests and probes.
var auto_path: Array = []
var auto_i := 0
var auto_tol := 0.6


## The hub under `parent`, with the player's wizard at `arrive` ("court": the arrival rondel; "hall": inside the great
## hall's doors; "dais_<mode>": on that dais, facing the arch, back from a duel; "yard": in the practice yard).
## `spawn` false: the academy with no player wizard (the title's backdrop); `look`: the player's look (LookData).
static func open(parent: Node, headless: bool, arrive := "court", spawn := true, look := {}, league := false) -> AcademyHub:
	var h := AcademyHub.new()
	h.league_available = league
	parent.add_child(h)
	h.build(not headless)
	if spawn:
		h.spawn_player(arrive, look)
	return h


## Places a stills probe leaves out when its camera never sees them (tests/title_shots.gd on a shared machine short of
## memory: "lab", "wand_house", "yard", "towers"). Always empty in the game and the tests.
static var probe_skip: Array = []


func build(visuals_: bool) -> void:
	visuals = visuals_
	name = "AcademyHub"
	Breakable.quiet = not visuals
	Wizard.stage(self, not visuals)
	repair = HubRepair.new()
	repair.name = "HubRepair"
	repair.visuals = visuals
	add_child(repair)
	repair.blockers = _wizard_feet
	kit = HubKit.new(self, repair, visuals)
	_light()
	_ground()
	_court()
	_steps()
	_hall()
	_library()
	if not probe_skip.has("lab"):
		_lab()
	if not probe_skip.has("wand_house"):
		_wand_house()
	_robing_room()
	if not probe_skip.has("yard"):
		_yard()
		yard_relay = YardRelay.new()
		add_child(yard_relay)
		yard_relay.setup(repair)
	if not probe_skip.has("towers"):
		_towers()
	const Life = preload("res://scripts/ordan/hub/academy_life.gd")
	for point: Vector3 in Life.class_spots():
		var group := HubSpot.make(self, point + Vector3.UP * 1.5, "use", "Talk to the students", "", "", 0.94, study_requested.emit.bind(study_spots.size()))
		group.sort = "class"
		study_spots.append(group)
	# At equal angles a lectern, door or dais must still win over a nearby group.
	astronomy_spot = HubSpot.make(self,Life.STARGAZER+Vector3.UP*1.33,"use","Ask about the storm","","",0.84,study_requested.emit.bind(-2))
	astronomy_spot.sort = "class"
	spots = [astronomy_spot] + study_spots + spots
	if visuals:
		var life := Life.new()
		life.name = "evening_classes"
		add_child(life)
		_seat_tower_readers(life)
		if yard_relay:
			yard_relay.decorate(life._cube, life._steam.stamps, life._paper_still)
		var crown := preload("res://scripts/ordan/maps/academy_crown.gd").new()
		crown.name = &'GreatClock'
		add_child(crown)
		crown.build(self)
		var gallery := preload("res://scripts/ordan/maps/academy_gallery.gd").new()
		gallery.name = &'HighGallery'
		add_child(gallery)
		gallery.build(self)
		var gardens := preload("res://scripts/ordan/maps/academy_gardens.gd").new()
		gardens.name = &'AcademyGardens'
		add_child(gardens)
		gardens.build()
	ward = HubWard.make(self, WARD.position.x, WARD.end.x, WARD.position.y, WARD.end.y, visuals)


# ================================================================================================ the player

## `look_` (LookData): the player's look ({}: the default look, the apprentice). `arrive` also takes the named arrival
## points of ARRIVALS ("library", "robing"), "dais_robing" (on the robing dais, facing the mirror) and "maker" (on the
## dais facing the room: the maker's stage).
## `controls` false: the wizard alone, no camera and no keys (the maker's stage: its own camera turns around him).
func spawn_player(arrive: String, look_ := {}, controls := true) -> void:
	_on_dais = ""
	var at := HubKit.at(0, 0)
	var look := HubKit.at(0, 25)
	if ARRIVALS.has(arrive):
		var a: Array = ARRIVALS[arrive]
		at = HubKit.at((a[0] as Vector2).x, (a[0] as Vector2).y, float(a[2]))
		look = HubKit.at((a[1] as Vector2).x, (a[1] as Vector2).y, float(a[2]))
	elif arrive.begins_with("tower_"):
		for door: HubSpot in spots:
			if not door.has_meta("tower") or door.get_meta("tower") != arrive.trim_prefix("tower_"):
				continue
			look = door.position.slide(Vector3.UP)
			at = look + door.basis.z * minf(2.2, 0.8 * door.reach)
			break
	elif arrive == "dais_robing":
		at = HubKit.at(ROBING_DAIS.x, ROBING_DAIS.y, Tuning.f("robing.dais_h_m"))
		look = HubKit.at(MIRROR.x, MIRROR.y)
	elif arrive == "maker":
		# The maker's stage: on the dais, his back to the mirror, facing the room (the maker's camera stands in the
		# room's open length, where a full-body view fits; the mirror shows his back).
		at = HubKit.at(ROBING_DAIS.x, ROBING_DAIS.y, Tuning.f("robing.dais_h_m"))
		look = HubKit.at(ROBING_X.x, ROBING_DAIS.y)
	elif arrive.begins_with("dais_") and daises.has(arrive.trim_prefix("dais_")):
		_on_dais = arrive.trim_prefix("dais_")
		at = daises[_on_dais].pos
		# A return is an invitation to play again, never an automatic entry into another match.
		(daises[_on_dais].spot as HubSpot).enabled = not bool(daises[_on_dais].locked)
		look = HubKit.at(0, 48, hall_floor_y)
	var l: Dictionary = LookData.clean(look_) if not look_.is_empty() else LookData.default_look()
	wizard = Wizard.spawn(self, at, look, LookData.color("robe", String(l.robe)), 0, "ice", String(l.name).replace(" ", "_"), "adept", l)
	if controls:
		wizard.show_wand_build(preload("res://scripts/duel/wand_parts.gd").saved(Save))
	if ward != null and wizard.f != null:
		ward.watch = wizard.f.torso
	_arrive_t = 1.2 if arrive == "court" and controls else 0.0
	if controls:
		attach_controls()
		# Frame the astronomical clock and its doorway on arrival only.
		if arrive == "court" or arrive == "hall":
			magister.pitch = deg_to_rad(1.45 if arrive=="court" else 0.2)
			magister.place(0.0)


## The player's camera and keys on his wizard (after the maker: he walks off the dais in the look he chose).
func attach_controls() -> void:
	if wizard == null or caster != null:
		return
	magister = MagisterCam.attach(wizard, true)
	caster = CasterInput.attach(wizard, magister)
	caster.stroke_released.connect(_on_stroke)
	# A walking puzzle on the far side of the arrival arch. No mount in
	# the title backdrop, and returning from the maker retains one copy.
	if not has_node("mirror_garden"):
		var garden := preload("res://scripts/ordan/hub/mirror_garden.gd").new()
		garden.name = "mirror_garden"
		add_child(garden)
		var life := get_node_or_null("evening_classes")
		if life != null:
			garden.decorate(life.get("_cube"))
	if not has_node("memory_stage"):
		var stage := preload("res://scripts/ordan/hub/memory_stage.gd").new()
		stage.name = "memory_stage"
		add_child(stage)
		stage.setup(self,get_node_or_null("evening_classes"))


## Where the player stands (his trunk; the spawn before he is built).
func player_pos() -> Vector3:
	if wizard != null and wizard.f != null and wizard.f.torso != null:
		return wizard.f.torso.global_position
	return HubKit.at(0, 0)


func _wizard_feet() -> Array:
	var out := []
	for w in [wizard]:
		if w != null and is_instance_valid(w) and w.f != null and w.f.torso != null:
			out.append(w.f.torso.global_position)
	return out


## The plan point under the player.
func player_plan() -> Vector2:
	var p := player_pos()
	return Vector2(p.x, -p.z)


func in_yard() -> bool:
	return YARD.has_point(player_plan())


# ================================================================================================ light

func _light() -> void:
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.010, 0.014, 0.042)
	sm.sky_horizon_color = Color(0.05, 0.065, 0.12)
	sm.ground_bottom_color = Color(0.01, 0.012, 0.02)
	sm.ground_horizon_color = Color(0.05, 0.065, 0.12)
	sm.sun_angle_max = 1.5
	sm.sun_curve = 0.05
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.39, 0.46, 0.66)
	e.ambient_light_energy = Tuning.f("hub.ambient_energy")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.22
	e.glow_enabled = true
	e.glow_intensity = 0.53
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.3
	e.fog_enabled = true
	e.fog_light_color = Color("2e3e68")
	e.fog_density = 0.0067
	e.fog_sky_affect = 0.0
	if visuals:
		var horizon := preload("res://scripts/ordan/maps/academy_horizon.gd").new()
		horizon.name = &'Moonrise'
		add_child(horizon)
		horizon.build(e)
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = Tuning.f("hub.moon_energy")
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 90.0
	# From the south-east, high: window shafts fall across the hall's floor, the court's west side catches it.
	moon.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(150.0), 0.0)
	add_child(moon)
	lights.append(moon)


func _lamp(parent: Node3D, local: Vector3, color: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	if not visuals:
		return null
	var l := HubKit.lamp(parent, local, color, energy, rng, shadow)
	lights.append(l)
	return l


# ================================================================================================ the ground

func _ground() -> void:
	var bed := StaticBody3D.new()
	bed.name = "Bedrock"
	bed.collision_layer = VoxelPart.LAYER_WORLD
	bed.collision_mask = 0
	add_child(bed)
	var cs := CollisionShape3D.new()
	cs.shape = HubKit.box(Vector3(WARD.size.x + 20.0, 1.0, WARD.size.y + 20.0))
	cs.position = HubKit.at(WARD.get_center().x, WARD.get_center().y, -0.5)
	bed.add_child(cs)
	# The hall's podium (bedrock: its floor is the top layer).
	var pod := CollisionShape3D.new()
	pod.shape = HubKit.box(Vector3(30.0, hall_floor_y, 34.0))
	pod.position = HubKit.at(0.0, 42.0, hall_floor_y * 0.5)
	bed.add_child(pod)
	if not visuals:
		return
	for spec in [["hub_grounds", 0.0], ["hub_floor_court", 0.0], ["hub_floor_robing", 0.0], ["hub_floor_yard", 0.0], ["hub_floor_vest", 0.0], ["hub_floor_pass", 0.0], ["hub_floor_hall", hall_floor_y]]:
		var v := VoxelArt.make(String(spec[0]))
		if v != null:
			bed.add_child(v)
			v.position = Vector3(0, float(spec[1]), 0)
	# Thin stone and woven finishes over the original bedrock. The gameplay
	# surfaces and the vertical faces of the podium remain unchanged.
	for hall in [false,true]:
		var finish := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/ordan/maps/academy_inlay.gdshader")
		mat.set_shader_parameter("hall",hall)
		plane.material = mat
		plane.size = Vector2(29.98,33.98) if hall else Vector2(25.98,21.98)
		finish.name = &'Runner' if hall else &'CompassCourt'
		finish.mesh = plane
		finish.position = HubKit.at(0,42,hall_floor_y+0.008) if hall else HubKit.at(0,8,0.008)
		finish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.add_child(finish)
	# Beyond the ward: dark ground so the horizon is not empty.
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.016, 0.02, 0.017)
	m.roughness = 1.0
	pm.material = m
	mi.mesh = pm
	mi.position = Vector3(0, -0.3, 0)
	bed.add_child(mi)


# ================================================================================================ walls

## A bay of wall (model) centred at plan (px, py) on a wall line whose outward normal is plan (nx, ny), its foot at h.
func _bay(model: String, px: float, py: float, nx: float, ny: float, h := 0.0, kind := "stone", dress := Callable(), zone := "") -> Breakable:
	var shape: Shape3D
	var height := 4.0 if model.ends_with("_top") else 5.0
	if model == "hub_door_wall" or model.ends_with("_door"):
		shape = HubKit.boxes([AABB(Vector3(-2.0, 0, -0.4), Vector3(0.8, 5.0, 0.8)), AABB(Vector3(1.2, 0, -0.4), Vector3(0.8, 5.0, 0.8)),
			AABB(Vector3(-1.2, 3.4, -0.4), Vector3(2.4, 1.6, 0.8))])
		return kit.piece(model, kind, HubKit.at(px, py, h), HubKit.yaw_to(nx, ny), shape, Vector3.ZERO, dress, Vector3(NAN, 0, 0), 1.0, zone)
	shape = HubKit.box(Vector3(4.0, height, 0.8))
	return kit.piece(model, kind, HubKit.at(px, py, h), HubKit.yaw_to(nx, ny), shape, Vector3(0, height * 0.5, 0), dress, Vector3(NAN, 0, 0), 1.0, zone)


func _pier(px: float, py: float, h := 0.0, tiers := 2) -> void:
	for t in tiers:
		var top := t == tiers - 1 and tiers > 1
		var model := "hub_pier_top" if top else "hub_pier"
		var hh := 4.0 if top else 5.0
		kit.piece(model, "stone", HubKit.at(px, py, h + 5.0 * t), 0.0, HubKit.box(Vector3(1.0, hh, 1.0)), Vector3(0, hh * 0.5, 0))


## A banner (emblem) hung on a wall face at plan (px, py) facing plan (nx, ny), its foot level at h.
func _banner(emblem: String, px: float, py: float, nx: float, ny: float, h := 0.0) -> void:
	kit.piece("hub_banner_" + emblem, "wood", HubKit.at(px, py, h), HubKit.yaw_to(nx, ny), HubKit.box(Vector3(1.0, 2.5, 0.1)), Vector3(0, 2.85, 0.17), Callable(), Vector3(NAN, 0, 0), 0.5)


## A plaque on a wall face (brass: it can be read) and its card.
func _plaque(px: float, py: float, nx: float, ny: float, title: String, body: String, h := 0.0) -> HubSpot:
	kit.piece("hub_plaque", "stone", HubKit.at(px, py, h), HubKit.yaw_to(nx, ny), HubKit.box(Vector3(0.42, 0.54, 0.06)), Vector3(0, 1.5, 0.03), Callable(), Vector3(NAN, 0, 0), 0.5)
	var s := HubSpot.make(self, HubKit.at(px + nx * 0.1, py + ny * 0.1, h + 1.5), "plaque", "Read", title, body, 0.35)
	spots.append(s)
	return s


## A closed door leaf in a door bay at plan (px, py), outward (nx, ny); its plaque says why.
func _closed_door(px: float, py: float, nx: float, ny: float, title: String, h := 0.0) -> HubSpot:
	kit.piece("hub_door_leaf", "wood", HubKit.at(px, py, h), HubKit.yaw_to(nx, ny), HubKit.box(Vector3(2.4, 3.4, 0.14)), Vector3(0, 1.7, 0), Callable(), Vector3(NAN, 0, 0), 2.0)
	var s := HubSpot.make(self, HubKit.at(px + nx * 0.3, py + ny * 0.3, h + 1.4), "door", "Read", title, "Not open yet.", 1.0)
	spots.append(s)
	return s


func _lamp_post(px: float, py: float, h := 0.0, zone := "") -> void:
	var dress := func(b: Breakable) -> void:
		_lamp(b, Vector3(0, 2.95, 0), Color(1.0, 0.7, 0.42), Tuning.f("hub.lamp_energy"), Tuning.f("hub.lamp_range_m"))
	kit.piece("hub_lamp", "stone", HubKit.at(px, py, h), 0.0, HubKit.cyl(0.12, 3.2), Vector3(0, 1.6, 0), dress, Vector3(NAN, 0, 0), 0.6, zone)


# ================================================================================================ the entrance court

func _court() -> void:
	trim = preload("res://scripts/ordan/maps/academy_cloister.gd").new() if visuals else null
	var x0 := COURT.position.x
	var x1 := COURT.end.x
	var y0 := COURT.position.y
	var y1 := COURT.end.y
	for c in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), Vector2(x1, y1)]:
		_pier(c.x, c.y)
	# South: the arrival arch in the middle, a bay and a pier each side, the yard and wand-house gates open at the ends.
	var gate := kit.piece("hub_gate", "stone", HubKit.at(0, y0), HubKit.yaw_to(0, -1), HubKit.boxes([AABB(Vector3(-3.0, 0, -0.5), Vector3(1.0, 6.0, 1.0)),
		AABB(Vector3(2.0, 0, -0.5), Vector3(1.0, 6.0, 1.0)), AABB(Vector3(-2.0, 5.4, -0.5), Vector3(4.0, 1.1, 1.0))]), Vector3.ZERO)
	gate.name = "ArrivalArch"
	for sx in [-1.0, 1.0]:
		_bay("hub_wall", sx * 5.0, y0, 0, -1, 0.0, "stone", trim.install.bind(0) if trim else Callable())
		_bay("hub_wall_top", sx * 5.0, y0, 0, -1, 5.0, "stone", trim.install.bind(0) if trim else Callable())
		_pier(sx * 7.5, y0)
	if visuals:
		arrival_shimmer = _lattice_quad(HubKit.at(0, y0, 0.0), Vector2(4.0, 5.4), 0.0)
	# West (the library vestibule's door at y 8.5) and east (the lab passage at y 8.5): five bays each, two tiers.
	for i in 5:
		var py := y0 + 2.5 + 4.0 * float(i)
		var door := absf(py - LIBRARY_DOOR.y) < 0.1
		_bay("hub_door_wall" if door else "hub_wall", x0, py, -1, 0, 0.0, "stone", trim.install.bind((i+1)%3) if trim else Callable())
		_bay("hub_wall_top", x0, py, -1, 0, 5.0, "stone", trim.install.bind((i+1)%3) if trim else Callable())
		_bay("hub_door_wall" if door or absf(py - ROBING_DOOR.y) < 0.1 else "hub_wall", x1, py, 1, 0, 0.0, "stone", trim.install.bind((i+1)%3) if trim else Callable())
		_bay("hub_wall_top", x1, py, 1, 0, 5.0, "stone", trim.install.bind((i+1)%3) if trim else Callable())
	# North: a bay and a pier each side of the steps.
	for sx in [-1.0, 1.0]:
		_bay("hub_wall", sx * 10.0, y1, 0, 1, 0.0, "stone", trim.install.bind(1) if trim else Callable())
		_bay("hub_wall_top", sx * 10.0, y1, 0, 1, 5.0, "stone", trim.install.bind(1) if trim else Callable())
		_pier(sx * 7.5, y1)
	# The Waystand, off the hall's axis (never in front of the doors).
	var ws := kit.piece("hub_waystand", "stone", HubKit.at(-4.5, 6.5), 0.0, HubKit.cyl(0.18, 3.4), Vector3(0, 1.7, 0), Callable(), Vector3(NAN, 0, 0), 0.8)
	spots.append(HubSpot.make(self,HubKit.at(-4.5,6.18,1.45),"use","Academy trials","","",0.65,course_requested.emit))
	spots[-1].set_meta("waystand", true)
	spots[-1].sort = "trial"
	if visuals:
		for k in 5:
			_lamp(ws, Vector3(0, 2.3 + 0.22 * k, 0), Color(1.0, 0.72, 0.45), 0.35, 2.5)
	# Benches along the side walls, facing in.
	for spec in [[-10.6, 3.0, 1, 0], [-10.6, 14.0, 1, 0], [10.6, 3.0, -1, 0], [10.6, 14.0, -1, 0]]:
		kit.piece("hub_bench", "wood", HubKit.at(spec[0], spec[1]), HubKit.yaw_to(spec[2], spec[3]), HubKit.box(Vector3(2.0, 0.46, 0.44)), Vector3(0, 0.23, 0))
	# Lamp posts along the brass lines (to one side, never on the line).
	for spec in [[3.2, 13.0], [-3.2, 13.0], [-6.0, 2.6], [-8.6, 7.9], [6.0, 2.6], [8.6, 7.9], [-5.2, -0.6], [5.2, -0.6]]:
		_lamp_post(spec[0], spec[1])
	# Banners beside the library and lab doors; plaques at the door jambs.
	for sy in [-1.0, 1.0]:
		_banner("book", x0 + 0.4, LIBRARY_DOOR.y + sy * 3.1, 1, 0)
		_banner("flask", x1 - 0.4, LAB_DOOR.y + sy * 3.1, -1, 0)
	_plaque(x0 + 0.4, LIBRARY_DOOR.y - 1.75, 1, 0, "The Library", "Open the book at the lectern. Meet Nera at the door behind it.")
	_plaque(x1 - 0.4, LAB_DOOR.y - 1.75, -1, 0, "The Lab Tower", "Practice spells and compare their order at the tower door.")
	_plaque(x1 - 0.4, ROBING_DOOR.y - 1.75, -1, 0, "The Robing Room", "Change your robe, your hat and your face. It costs nothing.")
	_banner("robe", x1 - 0.4, ROBING_DOOR.y + 2.9, -1, 0)
	_banner("wands", -10.0, y0 + 0.4, 0, 1)
	_banner("wand", 10.0, y0 + 0.4, 0, 1)


# ================================================================================================ the hall's steps

func _steps() -> void:
	var y0 := COURT.end.y
	var rise := hall_floor_y
	for sx in [-4.0, 0.0, 4.0]:
		# A ramp under the drawn steps: a wizard's feet climb it smoothly.
		var ramp := HubKit.hull([Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(-2, 0, -6), Vector3(2, 0, -6), Vector3(-2, rise, -6), Vector3(2, rise, -6),
			Vector3(-2, 0.08, 0), Vector3(2, 0.08, 0)])
		kit.piece("hub_stair", "stone", HubKit.at(sx, y0), 0.0, ramp, Vector3.ZERO, Callable(), Vector3(NAN, 0, 0), 2.0)
	for sx in [-6.5, 6.5]:
		var cheek := HubKit.hull([Vector3(-0.5, 0, 0.6), Vector3(0.5, 0, 0.6), Vector3(-0.5, 0, -6), Vector3(0.5, 0, -6), Vector3(-0.5, 1.2, 0.6), Vector3(0.5, 1.2, 0.6),
			Vector3(-0.5, rise + 0.9, -6), Vector3(0.5, rise + 0.9, -6)])
		kit.piece("hub_stair_cheek", "stone", HubKit.at(sx, y0), 0.0, cheek, Vector3.ZERO)
		var dress := func(b: Breakable) -> void:
			if visuals:
				_lamp(b, Vector3(0, 1.4, 0), Color(1.0, 0.6, 0.3), Tuning.f("hub.brazier_energy"), 6.0)
				var fl := HubKit.flame(b, Vector3(0, 1.08, 0), 0.12, Color(1.0, 0.55, 0.2))
				fl.scale = Vector3(1.3, 0.8, 1.3)
		kit.piece("hub_brazier", "stone", HubKit.at(sx, y0, 1.2), 0.0, HubKit.cyl(0.3, 1.05), Vector3(0, 0.52, 0), dress)


# ================================================================================================ the great hall

func _hall() -> void:
	var h := hall_floor_y
	var x0 := HALL.position.x
	var x1 := HALL.end.x
	var y0 := HALL.position.y
	var y1 := HALL.end.y
	for c in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), Vector2(x1, y1)]:
		_pier(c.x, c.y, h, 3)
	# The front: the portal (12 m, always open), two bays each side; the top tier over it; the gable.
	var portal := kit.piece("hub_portal", "stone", HubKit.at(0, y0, h), HubKit.yaw_to(0, -1), HubKit.boxes([AABB(Vector3(-6.0, 0, -0.6), Vector3(4.0, 10.0, 1.2)),
		AABB(Vector3(2.0, 0, -0.6), Vector3(4.0, 10.0, 1.2)), AABB(Vector3(-2.0, 6.0, -0.6), Vector3(4.0, 4.0, 1.2))]), Vector3.ZERO)
	portal.name = "HallPortal"
	for sx in [-1.0, 1.0]:
		for bx in [8.0, 12.0]:
			_bay("hub_wall", sx * bx, y0, 0, -1, h)
			_bay("hub_wall_win", sx * bx, y0, 0, -1, h + 5.0)
			_bay("hub_wall_top", sx * bx, y0, 0, -1, h + 10.0)
	for bx in [-4.0, 0.0, 4.0]:
		_bay("hub_wall_top", bx, y0, 0, -1, h + 10.0)
	# The long walls: side arches for the modes not open yet, the side doors to the tower walk, clerestory windows.
	for i in 8:
		var py := y0 + 2.5 + 4.0 * float(i)
		for side in [-1.0, 1.0]:
			var x := x0 if side < 0 else x1
			var model := "hub_wall"
			if absf(py - 47.5) < 0.1:
				model = "hub_door_wall"
			elif side > 0 and (absf(py - 31.5) < 0.1 or absf(py - 39.5) < 0.1):
				model = "hub_side_arch"
			elif side < 0 and absf(py - 27.5) < 0.1:
				model = "hub_side_arch"
			_bay(model, x, py, side, 0, h)
			_bay("hub_wall_win", x, py, side, 0, h + 5.0)
			_bay("hub_wall_top", x, py, side, 0, h + 10.0)
	# The back wall: the north door in the middle (to the Mind tower's walk).
	for i in 7:
		var px := -12.0 + 4.0 * float(i)
		_bay("hub_door_wall" if absf(px) < 0.1 else "hub_wall", px, y1, 0, 1, h)
		_bay("hub_wall_win", px, y1, 0, 1, h + 5.0)
		_bay("hub_wall_top", px, y1, 0, 1, h + 10.0)
	# Roof: gables at both ends, slate slabs pitched 30 degrees, oak tie beams across.
	var top := h + 14.0
	var pitch := deg_to_rad(30.0)
	var ridge := top + 14.5 * tan(pitch)
	for gy in [y0, y1]:
		var gab := HubKit.hull([Vector3(-15, 0, -0.4), Vector3(15, 0, -0.4), Vector3(0, 8.66, -0.4), Vector3(-15, 0, 0.4), Vector3(15, 0, 0.4), Vector3(0, 8.66, 0.4)])
		kit.piece("hub_gable_l", "stone", HubKit.at(0, gy, top), 0.0, gab, Vector3.ZERO)
	for k in 9:
		var cy := minf(y0 + 2.0 + 4.0 * float(k), y1 - 2.0)
		for side in [-1.0, 1.0]:
			var yaw := HubKit.yaw_to(side, 0)
			kit.piece("hub_roof_l", "stone", HubKit.at(0, cy, ridge), yaw, HubKit.box(Vector3(4.0, 0.35, 18.3)), Vector3(0, 0.17, 9.15), Callable(), Vector3(pitch, yaw, 0.0))
	for k in 7:
		kit.piece("hub_beam", "wood", HubKit.at(0, y0 + 4.5 + 4.0 * float(k), top - 0.6), 0.0, HubKit.box(Vector3(30.0, 0.5, 0.5)), Vector3.ZERO, Callable(), Vector3(NAN, 0, 0), 3.0)
	# Banners on the portal, a plaque at the door.
	for sx in [-1.0, 1.0]:
		_banner("academy", sx * 5.15, y0 - 0.6, 0, -1, h)
	_plaque(2.45, y0 - 0.62, 0, -1, "The Great Hall", "Step onto the circle to join the queue.", h)
	# The warm pool spilling from the open doors down the steps (the main sign), and the hall's own light.
	if visuals:
		var spill := SpotLight3D.new()
		spill.light_color = Color(1.0, 0.7, 0.42)
		spill.light_energy = Tuning.f("hub.hall_glow_energy")
		spill.spot_range = 22.0
		spill.spot_angle = 34.0
		spill.spot_attenuation = 0.9
		spill.shadow_enabled = true
		add_child(spill)
		spill.position = HubKit.at(0, 30.0, h + 5.2)
		spill.look_at(HubKit.at(0, 20.0, 0.0))
		lights.append(spill)
		_lamp(self, HubKit.at(0, 26.4, h + 3.2), Color(1.0, 0.68, 0.4), 2.2, 9.0)
		# Inside the doors: the hall's warm depth, seen from the court through the portal.
		for sx in [-4.0, 4.0]:
			_lamp(self, HubKit.at(sx, 30.5, h + 3.5), Color(1.0, 0.66, 0.38), 4.0, 11.0)
		_lamp(self, HubKit.at(0, 38.0, h + 5.0), Color(1.0, 0.7, 0.42), 3.0, 14.0)
	for py in [29.5, 37.5, 45.5, 53.5]:
		for sx in [-12.6, 12.6]:
			var dress := func(b: Breakable) -> void:
				if visuals:
					_lamp(b, Vector3(0, 2.15, 0), Color(1.0, 0.7, 0.4), 1.3, 7.0)
					for cx in [-0.3, 0.0, 0.3]:
						HubKit.flame(b, Vector3(cx, 2.04, 0), 0.022, Color(1.0, 0.75, 0.4))
			kit.piece("hub_candelabrum", "stone", HubKit.at(sx, py, h), 0.0, HubKit.cyl(0.25, 2.0), Vector3(0, 1.0, 0), dress, Vector3(NAN, 0, 0), 0.6)
	_duel_arch()
	_daises()
	# The duel board on the west wall, the seeing pool in the middle.
	kit.piece("hub_board", "stone", HubKit.at(x0 + 0.4, 37.5, h), HubKit.yaw_to(1, 0), HubKit.box(Vector3(6.3, 3.5, 0.2)), Vector3(0, 2.6, 0.1))
	var pool := kit.piece("hub_pool", "stone", HubKit.at(0, 33.5, h), 0.0, HubKit.cyl(2.5, 0.55), Vector3(0, 0.27, 0), Callable(), Vector3(NAN, 0, 0), 2.0)
	if visuals:
		var water := HubKit.water(pool, Vector3(0, 0.44, 0), 2.08)
		var ripples := ShaderMaterial.new()
		ripples.shader = preload("res://scripts/ordan/maps/academy_water.gdshader")
		water.material_override = ripples
		_lamp(pool, Vector3(0, 0.9, 0), Color(0.55, 0.65, 0.85), 0.5, 3.5)


## The duel arch, its grille (a Breakable that lifts away when your duel is found), the lattice light behind it, the bell.
func _duel_arch() -> void:
	var h := hall_floor_y
	var at := HubKit.at(0, 48.0, h)
	kit.piece("hub_duel_arch", "stone", at, 0.0, HubKit.boxes([AABB(Vector3(-3.5, 0, -0.7), Vector3(1.4, 9.0, 1.4)), AABB(Vector3(2.1, 0, -0.7), Vector3(1.4, 9.0, 1.4)),
		AABB(Vector3(-2.1, 7.0, -0.7), Vector3(4.2, 2.0, 1.4))]), Vector3.ZERO, Callable(), Vector3(NAN, 0, 0), 2.0)
	arch_grille = kit.piece("hub_grille", "stone", at, 0.0, HubKit.box(Vector3(4.2, 7.0, 0.1)), Vector3(0, 3.5, 0), Callable(), Vector3(NAN, 0, 0), 3.0)
	_bell = kit.piece("hub_bell", "stone", HubKit.at(0, 48.0, h + 9.0), 0.0, HubKit.box(Vector3(0.9, 1.0, 0.2)), Vector3(0, 0.5, 0))
	if visuals:
		arch_curtain = _lattice_quad(at + Vector3(0, 0, 0.05), Vector2(4.2, 7.0), 0.0)
		var l := _lamp(self, at + Vector3(0, 3.0, 1.2), Color(1.0, 0.85, 0.6), 0.0, 9.0)
		arch_curtain.set_meta("light", l)


## A vertical quad of the ward's lattice light (the arrival arch, the duel arch), its foot at `at`, facing +z.
func _lattice_quad(at: Vector3, size: Vector2, strength: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hub_ward.gdshader")
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("cell", 0.32)
	qm.material = m
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = at + Vector3(0, size.y * 0.5, 0)
	return mi


func _daises() -> void:
	var h := hall_floor_y
	for spec in [["duel", Vector2(-4.5, 44.0), false, "Duel", "Step onto the circle to join the queue."],
			["ranked", Vector2(4.5, 44.0), true, "Ranked duel", "Opens after the first lesson and ten duels won."],
			["training", Vector2(10.0, 35.5), false, "Training against the academy", "Step onto the circle to join the queue."]]:
		var pos := HubKit.at(spec[1].x, spec[1].y, h)
		var d := kit.piece("hub_dais", "stone", pos, 0.0, HubKit.cyl(1.5, 0.14), Vector3(0, 0.07, 0), Callable(), Vector3(NAN, 0, 0), 2.0)
		d.name = "Dais_" + String(spec[0])
		var cups: Array = []
		var l: OmniLight3D = null
		if visuals:
			for k in Tuning.i("hub.queue_cups"):
				var a := float(k) * TAU / float(Tuning.i("hub.queue_cups"))
				var fl := HubKit.flame(self, pos + Vector3(sin(a) * 1.75, 0.65, cos(a) * 1.75), 0.03, Color(1.0, 0.75, 0.4))
				fl.visible = false
				cups.append(fl)
			l = _lamp(self, pos + Vector3(0, 1.2, 0), Color(1.0, 0.72, 0.42), 0.0, 4.5)
		var portal: bool = spec[0] == "ranked" and league_available
		var locked := bool(spec[2]) and not portal
		if locked:
			kit.piece("hub_seal", "stone", pos + Vector3(0, 0.14, 0), 0.0, HubKit.cyl(0.34, 0.06), Vector3(0, 0.03, 0), Callable(), Vector3(NAN, 0, 0), 0.3)
		var verb := "Duel hall" if portal else "Enter the duel"
		var s := HubSpot.make(self, pos + Vector3(0, 0.4, 0), "use", verb, String(spec[3]), String(spec[4]), 1.5, _enter.bind(String(spec[0])))
		s.enabled = false
		s.sort = "practice" if spec[0] == "training" else "duel"
		spots.append(s)
		var card := HubSpot.make(self, pos + Vector3(0, 1.0, 0), "plaque", "Read", String(spec[3]), String(spec[4]), 0.9)
		spots.append(card)
		daises[spec[0]] = {"pos": pos, "locked": locked, "cups": cups, "light": l, "spot": s}


# ================================================================================================ the library (its vestibule)

func _library() -> void:
	# The vestibule: north and south walls (2 bays), its corners, a timber-and-lead ceiling at 5 m.
	for py in [2.5, 14.5]:
		var n := -1.0 if py < 8.0 else 1.0
		for px in [-18.5, -14.5]:
			_bay("hub_wall", px, py, 0, n)
		_pier(-20.5, py, 0.0, 1)
	for px in [-18.5, -14.5]:
		for py in [4.5, 8.5, 12.5]:
			kit.piece("hub_ceiling", "wood", HubKit.at(px, py, 5.0), 0.0, HubKit.box(Vector3(4.0, 0.3, 4.0)), Vector3(0, 0.15, 0))
	# The library's own mass behind it, 24 x 24 m, two tiers of lit windows, a pitched roof (ridge east-west).
	var lx0 := -44.5
	var lx1 := -20.5
	var ly0 := -1.5
	var ly1 := 22.5
	for c in [Vector2(lx0, ly0), Vector2(lx1, ly0), Vector2(lx0, ly1), Vector2(lx1, ly1)]:
		_pier(c.x, c.y)
	for i in 6:
		var px := lx0 + 2.0 + 4.0 * float(i)
		var py := ly0 + 2.0 + 4.0 * float(i)
		for spec in [[px, ly0, 0, -1], [px, ly1, 0, 1], [lx0, py, -1, 0], [lx1, py, 1, 0]]:
			var model := "hub_wall_lit_low"
			var east: bool = spec[2] == 1
			if east and py > 2.5 and py < 14.5:
				# The vestibule's back wall: shelves inside; the library's own door in the middle, closed.
				model = "hub_door_wall" if absf(py - 8.5) < 0.1 else "hub_wall"
			_bay(model, spec[0], spec[1], spec[2], spec[3])
			_bay("hub_wall_lit", spec[0], spec[1], spec[2], spec[3], 5.0)
	var pitch := deg_to_rad(30.0)
	var ridge := 10.0 + 12.0 * tan(pitch)
	for gx in [lx0, lx1]:
		var gab := HubKit.hull([Vector3(-12, 0, -0.4), Vector3(12, 0, -0.4), Vector3(0, 6.93, -0.4), Vector3(-12, 0, 0.4), Vector3(12, 0, 0.4), Vector3(0, 6.93, 0.4)])
		kit.piece("hub_gable_m", "stone", HubKit.at(gx, 10.5, 10.0), HubKit.yaw_to(1, 0), gab, Vector3.ZERO)
	for k in 6:
		var cx := lx0 + 2.0 + 4.0 * float(k)
		for side in [-1.0, 1.0]:
			var yaw := HubKit.yaw_to(0, side)
			kit.piece("hub_roof_m", "stone", HubKit.at(cx, 10.5, ridge), yaw, HubKit.box(Vector3(4.0, 0.35, 14.9)), Vector3(0, 0.17, 7.45), Callable(), Vector3(pitch, yaw, 0.0))
	var watch := _closed_door(lx1 + 0.45, 8.5, 1, 0, "The Library")
	watch.kind = "use"
	watch.sort = "trial"
	watch.verb = "Nera's night watch"
	watch.body = ""
	watch.action = night_watch_requested.emit
	if visuals:
		preload("res://scripts/ordan/hub/night_watch_art.gd").sign_at(watch)
	# Inside: shelves, candelabra, the lectern with the spellbook.
	for spec in [[-18.4, 14.1, 0, -1], [-14.6, 14.1, 0, -1], [-18.4, 2.9, 0, 1], [-14.6, 2.9, 0, 1], [-20.1, 4.6, 1, 0], [-20.1, 12.4, 1, 0]]:
		kit.piece("hub_shelf", "wood", HubKit.at(spec[0], spec[1]), HubKit.yaw_to(spec[2], spec[3]), HubKit.box(Vector3(3.0, 3.2, 0.45)), Vector3(0, 1.6, 0.22))
	for py in [5.6, 11.4]:
		var dress := func(b: Breakable) -> void:
			if visuals:
				_lamp(b, Vector3(0, 2.15, 0), Color(1.0, 0.68, 0.38), 1.0, 5.0)
				for cx in [-0.3, 0.0, 0.3]:
					HubKit.flame(b, Vector3(cx, 2.04, 0), 0.022, Color(1.0, 0.75, 0.4))
		kit.piece("hub_candelabrum", "stone", HubKit.at(-18.6, py), 0.0, HubKit.cyl(0.25, 2.0), Vector3(0, 1.0, 0), dress, Vector3(NAN, 0, 0), 0.6)
	var lec := kit.piece("hub_lectern", "wood", HubKit.at(LECTERN.x, LECTERN.y), HubKit.yaw_to(1, 0), HubKit.box(Vector3(0.84, 1.2, 0.6)), Vector3(0, 0.6, 0))
	lec.name = "Lectern"
	if visuals:
		_lamp(self, HubKit.at(LECTERN.x + 0.6, LECTERN.y, 2.6), Color(1.0, 0.72, 0.45), 1.8, 6.0, true)
	var book := HubSpot.make(self, HubKit.at(LECTERN.x, LECTERN.y, 1.15), "use", "Open the book", "", "", 0.5, _toggle_book)
	book.sort = "book"
	spots.append(book)


# ================================================================================================ the lab tower

func _lab() -> void:
	var c := Vector2(24.0, 8.5)
	var R := 4.0 / (2.0 * tan(PI / 12.0))
	# The passage from the court's east door to the tower's door: two low walls.
	for py in [6.5, 10.5]:
		var n := -1.0 if py < 8.0 else 1.0
		_bay("hub_wall_top", 14.5, py, 0, n)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var d := Vector2(cos(a), sin(a))
		var west := i == 6
		for t in 3:
			var model := "hub_t12_wall"
			if t == 0 and west:
				model = "hub_t12_door"
			elif t > 0:
				model = "hub_t12_win"
			_bay(model, c.x + d.x * R, c.y + d.y * R, d.x, d.y, 5.0 * float(t))
	kit.piece("hub_troof_lab", "stone", HubKit.at(c.x, c.y, 15.0), 0.0, HubKit.cyl(8.0, 7.4), Vector3(0, 3.7, 0), Callable(), Vector3(NAN, 0, 0), 3.0)
	var door := _closed_door(c.x - R - 0.45, c.y, -1, 0, "The Lab Tower")
	door.kind = "use"
	door.sort = "practice"
	door.verb = "Enter the lab"
	door.action = lab_requested.emit
	door.set_meta("lab_door", true)
	if visuals:
		# The one cool-white lamp at the top (neutral, not a school's colour): the lab's sign from the court.
		_lamp(self, HubKit.at(c.x, c.y, 23.2), Color(0.86, 0.9, 1.0), 2.5, 10.0)
		var bead := HubKit.flame(self, HubKit.at(c.x, c.y, 23.2), 0.35, Color(0.85, 0.9, 1.0))
		bead.scale = Vector3(1, 0.7, 1)


# ================================================================================================ the wand house

func _wand_house() -> void:
	var x0 := 14.0
	var x1 := 31.0
	var y0 := -18.0
	var y1 := -5.0
	for c in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), Vector2(x1, y1)]:
		_pier(c.x, c.y, 0.0, 1)
	for i in 4:
		var px := x0 + 2.5 + 4.0 * float(i)
		var model := "hub_door_wall" if absf(px - WAND_DOOR.x) < 0.1 else ("hub_wall_forge" if i == 2 else "hub_wall")
		_bay(model, px, y1, 0, 1)
		_bay("hub_wall_forge" if i == 1 else "hub_wall", px, y0, 0, -1)
	for i in 3:
		var py := y0 + 2.5 + 4.0 * float(i)
		_bay("hub_wall", x0, py, -1, 0)
		_bay("hub_wall", x1, py, 1, 0)
	var pitch := deg_to_rad(35.0)
	var ridge := 5.0 + 6.5 * tan(pitch)
	for gx in [x0, x1]:
		var gab := HubKit.hull([Vector3(-6, 0, -0.4), Vector3(6, 0, -0.4), Vector3(0, 4.2, -0.4), Vector3(-6, 0, 0.4), Vector3(6, 0, 0.4), Vector3(0, 4.2, 0.4)])
		kit.piece("hub_gable_s", "stone", HubKit.at(gx, -11.5, 5.0), HubKit.yaw_to(1, 0), gab, Vector3.ZERO)
	for k in 4:
		var cx := x0 + 2.5 + 4.0 * float(k)
		for side in [-1.0, 1.0]:
			var yaw := HubKit.yaw_to(0, side)
			kit.piece("hub_roof_s", "stone", HubKit.at(cx, -11.5, ridge), yaw, HubKit.box(Vector3(4.0, 0.35, 8.1)), Vector3(0, 0.17, 4.05), Callable(), Vector3(pitch, yaw, 0.0))
	var counter := _closed_door(WAND_DOOR.x, WAND_DOOR.y + 0.45, 0, 1, "The Wand House")
	counter.kind = "use"
	counter.body = ""
	counter.sort = "gear"
	counter.verb = "Build a wand"
	counter.action = workshop_requested.emit
	_banner("wand", WAND_DOOR.x + 4.0, y1 + 0.4, 0, 1)
	if visuals:
		_lamp(self, HubKit.at(24.5, -4.2, 1.8), Color(1.0, 0.45, 0.18), 0.9, 4.5)


# ================================================================================================ the robing room

## The robing room (docs/style/title_and_maker.md 3): 3 m bays round a 6 x 4 m room off the court's east door, a pitched
## slate roof, an oak floor; the three-leaf mirror (the place's use: [E] Change your look), the robing dais before it, the
## cloth wall (bolts in the maker's robe swatches), a robe rack, a hat stand, a wand rack, a cutting table. Every piece a
## Breakable the academy repairs. Lit like the academy: the window's warm light, two candle sconces at the mirror and one
## warm shadowed lamp over the dais, so the look is judged in the academy's own light.
var robing_pieces: Array = []     # the room's Breakables (the overlap test)
var mirror_spot: HubSpot
var robing_dais: Breakable


## Godot 4.7.2's rendering device leaks the six reflection atlas views
## and their colour buffer on shutdown (godotengine/godot#122498). Use
## the same room baked once by tools/bake_robing_mirror.gd on that build.
## The glass still reflects the room as the viewing angle changes.
func _mirror_glass() -> Material:
	var tint := Color(0.55, 0.57, 0.6)
	var roughness := Tuning.f("robing.mirror_roughness")
	var uses_rd := RenderingServer.get_current_rendering_method() in ["forward_plus", "mobile"]
	if Engine.get_version_info().hex == 0x040702 and uses_rd and not probe_skip.has("mirror"):
		var room := load("res://art/shaders/robing_room.res") as Cubemap
		if room != null:
			var baked := ShaderMaterial.new()
			baked.shader = load("res://art/shaders/robing_mirror.gdshader") as Shader
			baked.set_shader_parameter("room", room)
			baked.set_shader_parameter("tint", tint)
			baked.set_shader_parameter("glass_roughness", roughness)
			return baked
	var glass := StandardMaterial3D.new()
	glass.albedo_color = tint
	glass.metallic = 1.0
	glass.roughness = roughness
	return glass


func _robing_room() -> void:
	var before := kit.placed.size()
	var xa := ROBING_X.x + 1.5
	var xb := ROBING_X.y - 1.5
	_bay("hub_wall_r3", xa, ROBING_Y.y, 0, 1)
	_bay("hub_wall_r3_lit", xb, ROBING_Y.y, 0, 1)
	_bay("hub_wall_r3", xa, ROBING_Y.x, 0, -1)
	_bay("hub_wall_r3", xb, ROBING_Y.x, 0, -1)
	_bay("hub_wall_r3", ROBING_X.y - 0.4, (ROBING_Y.x + ROBING_Y.y) * 0.5, 1, 0)
	var half := (ROBING_Y.y - ROBING_Y.x) * 0.5 + 0.4
	var rise := (half - 0.1) * tan(deg_to_rad(35.0))
	var cx := (ROBING_X.x + ROBING_X.y) * 0.5
	var cy := (ROBING_Y.x + ROBING_Y.y) * 0.5
	var roof := HubKit.hull([Vector3(-3.0, 0, -half), Vector3(3.0, 0, -half), Vector3(-3.0, 0, half), Vector3(3.0, 0, half), Vector3(-3.0, rise, 0), Vector3(3.0, rise, 0)])
	kit.piece("hub_robing_roof", "stone", HubKit.at(cx, cy, 5.0), 0.0, roof, Vector3.ZERO, Callable(), Vector3(NAN, 0, 0), 2.0)
	# All three panes and their replacements on repair share the same glass.
	var glass := _mirror_glass() if visuals else null
	var mirror_dress := func(b: Breakable) -> void:
		if not visuals:
			return
		for leaf: Array in [[0.0, 0.0, 0.7, 2.0], [-0.86, 20.0, 0.66, 1.75], [0.86, -20.0, 0.66, 1.75]]:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(float(leaf[2]), float(leaf[3]))
			q.material = glass
			mi.mesh = q
			mi.position = Vector3(float(leaf[0]), 0.2 + float(leaf[3]) * 0.5, 0.025)
			mi.rotation = Vector3(0, deg_to_rad(float(leaf[1])), 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.add_child(mi)
		for side in [-1.0, 1.0]:
			_lamp(b, Vector3(side * 1.25, 1.95, 0.35), Color(1.0, 0.7, 0.42), Tuning.f("robing.sconce_energy"), 3.5)
			HubKit.flame(b, Vector3(side * 1.25, 1.95, 0.35), 0.02, Color(1.0, 0.75, 0.4))
	kit.piece("hub_mirror", "wood", HubKit.at(MIRROR.x, MIRROR.y), HubKit.yaw_to(-1, 0), HubKit.box(Vector3(2.4, 2.5, 0.3)), Vector3(0, 1.25, 0), mirror_dress, Vector3(NAN, 0, 0), 0.8)
	robing_dais = kit.piece("hub_robing_dais", "wood", HubKit.at(ROBING_DAIS.x, ROBING_DAIS.y), 0.0, HubKit.cyl(0.8, Tuning.f("robing.dais_h_m")), Vector3(0, Tuning.f("robing.dais_h_m") * 0.5, 0), Callable(), Vector3(NAN, 0, 0), 1.5)
	robing_dais.name = "RobingDais"
	kit.piece("hub_cloth_shelf", "wood", HubKit.at(14.6, ROBING_Y.y - 0.42), HubKit.yaw_to(0, -1), HubKit.box(Vector3(2.8, 2.4, 0.45)), Vector3(0, 1.2, 0.22))
	kit.piece("hub_wand_rack", "wood", HubKit.at(16.75, ROBING_Y.y - 0.42), HubKit.yaw_to(0, -1), HubKit.box(Vector3(1.0, 0.6, 0.22)), Vector3(0, 1.25, 0.11), Callable(), Vector3(NAN, 0, 0), 0.4)
	kit.piece("hub_robe_rack", "wood", HubKit.at(14.2, ROBING_Y.x + 0.75), HubKit.yaw_to(0, 1), HubKit.box(Vector3(2.0, 1.85, 0.5)), Vector3(0, 0.93, 0), Callable(), Vector3(NAN, 0, 0), 0.5)
	var table_dress := func(b: Breakable) -> void:
		if visuals:
			HubKit.flame(b, Vector3(-0.7, 1.05, 0.2), 0.02, Color(1.0, 0.75, 0.4))
	kit.piece("hub_cutting_table", "wood", HubKit.at(16.9, ROBING_Y.x + 0.83), HubKit.yaw_to(0, 1), HubKit.box(Vector3(1.8, 0.88, 0.8)), Vector3(0, 0.44, 0), table_dress, Vector3(NAN, 0, 0), 0.6)
	kit.piece("hub_hat_stand", "wood", HubKit.at(13.45, -0.35), 0.0, HubKit.cyl(0.25, 1.9), Vector3(0, 0.95, 0), Callable(), Vector3(NAN, 0, 0), 0.4)
	robing_pieces = kit.placed.slice(before)
	mirror_spot = HubSpot.make(self, HubKit.at(MIRROR.x - 0.35, MIRROR.y, 1.5), "use", "Change your look", "", "", 0.9, func() -> void: maker_requested.emit())
	mirror_spot.sort = "gear"
	spots.append(mirror_spot)
	if visuals:
		# The one shadowed lamp, over the dais (hud_hub.md B10's budget), and the window's warm glow from outside.
		_lamp(self, HubKit.at(ROBING_DAIS.x, ROBING_DAIS.y, 3.3), Color(1.0, 0.76, 0.5), Tuning.f("robing.dais_lamp_energy"), 5.5, true)
		_lamp(self, HubKit.at(ROBING_X.y - 1.5, ROBING_Y.y + 0.9, 2.4), Color(1.0, 0.66, 0.36), 0.8, 4.0)
		# The fitting light: a warm lamp high by the door that lights the dais from the front (the robe's own colour
		# reads in the mirror and the maker's view, not the moon's blue ambient), unshadowed.
		_lamp(self, HubKit.at(ROBING_X.x + 1.2, ROBING_DAIS.y, 2.9), Color(1.0, 0.82, 0.62), Tuning.f("robing.front_lamp_energy"), 5.0)
	if glass is StandardMaterial3D and not probe_skip.has("mirror"):
		var probe := ReflectionProbe.new()
		probe.name = "RobingProbe"
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.size = Vector3(ROBING_X.y - ROBING_X.x, 5.0, ROBING_Y.y - ROBING_Y.x)
		probe.position = HubKit.at(cx, cy, 2.5)
		probe.interior = true
		add_child(probe)


## The arrival point he stands within robing.place_m of, or "" (the hub saves it as hub_place: Continue's "last place").
func place_near() -> String:
	var p := player_plan()
	for id: String in ARRIVALS:
		var a: Array = ARRIVALS[id]
		if p.distance_to(a[0] as Vector2) <= Tuning.f("robing.place_m"):
			return id
	return ""


## The robing dais's top, in the world (the maker's stage).
func dais_top() -> Vector3:
	return HubKit.at(ROBING_DAIS.x, ROBING_DAIS.y, Tuning.f("robing.dais_h_m"))


## The player's wizard again, in `look_` (the maker: each change is the real wizard rebuilt), at `arrive`.
func respawn_player(look_: Dictionary, arrive := "dais_robing", controls := true) -> void:
	drop_player()
	spawn_player(arrive, look_, controls)


## No player wizard (the title shows the academy without him).
func drop_player() -> void:
	if wizard != null and is_instance_valid(wizard):
		if Combat.current != null and Combat.current.fighters.has(wizard.f):
			Combat.current.fighters.erase(wizard.f)
		remove_child(wizard)
		wizard.queue_free()
	wizard = null
	for n: Node in [magister, caster]:
		if n != null and is_instance_valid(n):
			remove_child(n)
			n.queue_free()
	magister = null
	caster = null


# ================================================================================================ the practice yard

func _yard() -> void:
	var x0 := YARD.position.x
	var x1 := YARD.end.x
	var y0 := YARD.position.y
	var y1 := YARD.end.y
	for i in 6:
		var px := x0 + 2.0 + 4.0 * float(i)
		var py := y0 + 2.0 + 4.0 * float(i)
		_yard_wall(px, y0, 0, -1)
		_yard_wall(px, y1, 0, 1)
		_yard_wall(x0, py, -1, 0)
		if absf(py - YARD_GATE.y) > 1.0:
			_yard_wall(x1, py, 1, 0)
	for py in [YARD_GATE.y - 2.4, YARD_GATE.y + 2.4]:
		kit.piece("hub_pier", "stone", HubKit.at(x1, py), 0.0, HubKit.box(Vector3(1.0, 5.0, 1.0)), Vector3(0, 2.5, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	_banner("wands", x1 + 0.5, YARD_GATE.y - 2.4, 1, 0)
	_plaque(x1 + 0.5, YARD_GATE.y + 2.4, 1, 0, "The Practice Yard", "Cast freely. What breaks, the academy repairs.")
	var face := Vector2(1, 0)
	for p in [Vector2(-22.5, -11.0), Vector2(-25.0, -15.5), Vector2(-28.5, -11.5), Vector2(-31.0, -18.0), Vector2(-21.0, -19.5)]:
		kit.piece("hub_dummy", "straw", HubKit.at(p.x, p.y), HubKit.yaw_to(face.x, face.y), HubKit.box(Vector3(0.5, 1.85, 0.4)), Vector3(0, 0.92, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	for p in [Vector2(-36.5, -9.0), Vector2(-36.5, -14.0)]:
		kit.piece("hub_target", "straw", HubKit.at(p.x, p.y), HubKit.yaw_to(1, 0), HubKit.box(Vector3(1.2, 1.9, 0.5)), Vector3(0, 0.95, -0.2), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	kit.piece("ac_column", "marble", HubKit.at(-27.0, -23.0), 0.0, HubKit.cyl(0.32, 4.5), Vector3(0, 2.25, 0), Callable(), Vector3(NAN, 0, 0), Tuning.f("cover.column_hp_mul"), "yard")
	kit.piece("ac_low_wall", "stone", HubKit.at(-32.0, -25.5), 0.0, HubKit.box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), Callable(), Vector3(NAN, 0, 0), Tuning.f("cover.wall_hp_mul"), "yard")
	for spec in [[-22.0, -25.0, 0.3], [-19.0, -13.5, 1.57]]:
		kit.piece("hub_screen", "wood", HubKit.at(spec[0], spec[1]), spec[2], HubKit.box(Vector3(2.0, 1.75, 0.12)), Vector3(0, 0.95, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	for p in [Vector2(-37.5, -26.5), Vector2(-36.7, -27.2), Vector2(-16.7, -27.6)]:
		kit.piece("hub_barrel", "wood", HubKit.at(p.x, p.y), 0.0, HubKit.cyl(0.34, 0.9), Vector3(0, 0.45, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	for p in [Vector2(-37.4, -22.0), Vector2(-37.3, -20.9)]:
		kit.piece("hub_crate", "wood", HubKit.at(p.x, p.y), 0.2, HubKit.box(Vector3(0.8, 0.8, 0.8)), Vector3(0, 0.4, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	kit.piece("hub_staves", "wood", HubKit.at(-16.8, -10.5), HubKit.yaw_to(-1, 0), HubKit.box(Vector3(2.0, 1.7, 0.6)), Vector3(0, 0.85, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	var tr := kit.piece("hub_trough", "stone", HubKit.at(-16.8, -17.0), HubKit.yaw_to(-1, 0), HubKit.box(Vector3(1.8, 0.6, 0.7)), Vector3(0, 0.3, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	if visuals:
		HubKit.water(tr, Vector3(0, 0.5, 0), 0.0, Vector2(1.56, 0.46))
	kit.piece("hub_bench", "wood", HubKit.at(-16.6, -21.5), HubKit.yaw_to(-1, 0), HubKit.box(Vector3(2.0, 0.46, 0.44)), Vector3(0, 0.23, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")
	for p in [Vector2(-17.0, -6.4), Vector2(-37.6, -6.6), Vector2(-37.6, -27.6 + 3.0)]:
		_lamp_post(p.x, p.y, 0.0, "yard")
	# The way from the court's south-west gate to the yard: a lamp at the turn.
	_lamp_post(-13.0, -4.6)


func _yard_wall(px: float, py: float, nx: float, ny: float) -> void:
	kit.piece("hub_yard_wall", "stone", HubKit.at(px, py), HubKit.yaw_to(nx, ny), HubKit.box(Vector3(4.0, 1.8, 0.5)), Vector3(0, 0.9, 0), Callable(), Vector3(NAN, 0, 0), 1.0, "yard")


# ================================================================================================ the five towers

func _seat_tower_readers(life: Node3D) -> void:
	if not probe_skip.has("towers"):
		var readers := preload("res://scripts/ordan/hub/tower_pupils.gd").new()
		readers.name = "TowerReaders"
		life.add_child(readers)
		readers.setup(life,spots)


func _towers() -> void:
	var R := 4.0 / (2.0 * tan(PI / 8.0))
	var hall_c := Vector2(0.0, 41.5)
	for spec in TOWERS:
		var fam: String = spec[0]
		var c: Vector2 = spec[1]
		var to := (hall_c - c).normalized()
		var a0 := atan2(to.y, to.x)
		for i in 8:
			var a := a0 + float(i) * TAU / 8.0
			var d := Vector2(cos(a), sin(a))
			for t in 3:
				var model := "hub_t8_wall"
				if t == 0 and i == 0:
					model = "hub_t8_door"
				elif t == 1:
					model = "hub_t8_win"
				elif t == 2:
					model = "hub_t8_lit"
				_bay(model, c.x + d.x * R, c.y + d.y * R, d.x, d.y, 5.0 * float(t))
			if i == 1 or i == 7:
				_banner(fam, c.x + d.x * (R + 0.42), c.y + d.y * (R + 0.42), d.x, d.y)
		kit.piece("hub_troof_" + fam, "stone", HubKit.at(c.x, c.y, 15.0), 0.0, HubKit.cyl(5.2, 2.0), Vector3(0, 1.0, 0), Callable(), Vector3(NAN, 0, 0), 3.0)
		var door := _closed_door(c.x + to.x * (R + 0.45), c.y + to.y * (R + 0.45), to.x, to.y, String(spec[2]))
		door.kind = "use"
		door.sort = "practice"
		door.verb = "Practice glyph"
		door.body = ""
		door.set_meta("tower",fam)
		door.action = tower_requested.emit.bind(door)
		door.rotation.y = HubKit.yaw_to(to.x,to.y)
		if visuals:
			preload("res://scripts/ordan/hub/tower_lesson.gd").inscribe(door)
		if visuals:
			_lamp(self, HubKit.at(c.x + to.x * (R + 1.2), c.y + to.y * (R + 1.2), 12.5), Color(1.0, 0.7, 0.4), 0.8, 5.0)
			_lamp(self, HubKit.at(c.x + to.x * (R + 1.0), c.y + to.y * (R + 1.0), 3.6), Color(1.0, 0.68, 0.4), 0.9, 4.5)


# ================================================================================================ play: casting, the queue, the book

## The yard casts (the stand-in bolt until the spell runtime lands); elsewhere the wand is sheathed (HubInput).
func _on_stroke(stroke: Stroke, lock_point: Vector3) -> void:
	if not in_yard() or wizard == null:
		return
	var res := Recognizer.new().recognize(stroke)
	var tip := wizard.tip()
	if res.subject() == null:
		PracticeBolt.fizzle(tip)
		return
	var col := Wizard.school_color(res.subject().school)
	var bolt := PracticeBolt.fire(self, tip, lock_point, col, magister.own_rids(), visuals)
	bolt.on_ward = func(at: Vector3) -> void: ward.struck(at)
	if yard_relay:
		bolt.prop_struck.connect(yard_relay.contact, CONNECT_ONE_SHOT)


## Fire the stand-in bolt at `target` without a stroke (probes and tests of the repair only; casting goes through
## _on_stroke and the recognizer).
func practice_bolt(target: Vector3, school := "fire") -> PracticeBolt:
	return PracticeBolt.fire(self, wizard.tip(), target, Wizard.school_color(school), magister.own_rids(), visuals)


## How the open spellbook stands on its lectern (from the lectern's foot: its spine's middle, its leaves leant back to the reader).
const BOOK_ON := Transform3D(Basis(Vector3.RIGHT, -0.66), Vector3(0, 1.40, 0.02))


func book_stand() -> Node3D:
	return get_node_or_null("Lectern") as Node3D if visuals else null


## The reader's eyes: over the book, low enough that the library behind it is still seen.
func book_view_from() -> Transform3D:
	var middle := HubKit.at(LECTERN.x - 0.02, LECTERN.y, BOOK_ON.origin.y)
	var eye := middle + Vector3(cos(0.44), sin(0.44), 0.0) * 0.98
	return Transform3D(Basis.looking_at(middle + Vector3(0, 0.035, 0.035) - eye, Vector3.UP), eye)


func _toggle_book() -> void:
	book_open = not book_open
	if visuals:
		if book_open:
			if book_cam == null:
				book_cam = Camera3D.new()
				book_cam.name = "BookCam"
				book_cam.fov = 40.0
				add_child(book_cam)
			book_cam.global_transform = magister.global_transform
			book_cam.current = true
			var tw := create_tween()
			tw.tween_property(book_cam, "global_transform", book_view_from(), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			magister.current = true
	book_toggled.emit(book_open)


func _enter(mode: String) -> void:
	var rematch := queued == "" and mode == _on_dais and (daises[mode].spot as HubSpot).enabled
	if entered or not (rematch or (found and queued == mode)):
		return
	entered = true
	duel_requested.emit(mode)


func leave_queue() -> void:
	queued = ""
	queue_t = 0.0
	found = false
	entered = false
	accept_t = 0.0
	_show_cups()
	_open_arch(false)


## Walk along `path` (plan points) as a player would: the camera turned toward the next point, the forward key held.
func walk_path(path: Array, tol := 0.6) -> void:
	auto_path = path
	auto_i = 0
	auto_tol = tol


func walking() -> bool:
	return auto_i < auto_path.size()


func _autopilot() -> void:
	if not walking() or caster == null or magister == null:
		return
	var p := player_plan()
	var tgt: Vector2 = auto_path[auto_i]
	while p.distance_to(tgt) < auto_tol:
		auto_i += 1
		if not walking():
			caster.keys.w = false
			return
		tgt = auto_path[auto_i]
	var d := HubKit.at(tgt.x, tgt.y) - player_pos()
	magister.yaw = atan2(d.x, d.z)
	caster.keys.w = true


func _physics_process(dt: float) -> void:
	if wizard == null:
		return
	_autopilot()
	var p := player_pos()
	# Standing on a dais joins its queue (no button); the wait shows on the dais itself.
	var on := ""
	for mode in daises:
		var d: Dictionary = daises[mode]
		var dp: Vector3 = d.pos
		if Vector2(p.x - dp.x, p.z - dp.z).length() < Tuning.f("hub.dais_r_m") and absf(p.y - dp.y) < 2.0:
			on = mode
	if on != _on_dais and _on_dais != "" and queued == "":
		(daises[_on_dais].spot as HubSpot).enabled = false
	if on != _on_dais and on != "" and not bool(daises[on].locked) and queued != on:
		if queued != "":
			leave_queue()
		if on == "ranked" and league_available:
			# The lobby is a door, not a local bot queue. An explicit use
			# opens it even while the server still has ranked play locked.
			(daises[on].spot as HubSpot).enabled = true
		else:
			queued = on
			queue_t = 0.0
			found = false
	_on_dais = on
	if queued != "":
		queue_t += dt
		_show_cups()
		if not found and queue_t >= Tuning.f("hub.local_match_s"):
			found = true
			if visuals:
				Sfx.play("bell", HubKit.at(0, 48.0, 10.0), 0.6)
			_open_arch(true)
		(daises[queued].spot as HubSpot).enabled = found
		if found and on == queued:
			accept_t += dt
			if accept_t >= Tuning.f("hub.accept_on_dais_s"):
				_enter(queued)
		else:
			accept_t = 0.0


func _show_cups() -> void:
	var lit := int(queue_t / Tuning.f("hub.queue_cup_s"))
	for mode in daises:
		var d: Dictionary = daises[mode]
		var n := mini(lit, d.cups.size()) if mode == queued else 0
		for k in d.cups.size():
			(d.cups[k] as Node3D).visible = k < n
		if d.light != null:
			(d.light as OmniLight3D).light_energy = 0.15 * float(n)
		(d.spot as HubSpot).enabled = mode == queued and found


## The grille lifts out of the arch onto the lattice light (found), or comes back.
func _open_arch(open_: bool) -> void:
	if arch_grille != null and is_instance_valid(arch_grille):
		for c in arch_grille.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", open_)
		if visuals:
			var tw := create_tween()
			tw.tween_property(arch_grille, "position:y", hall_floor_y + (7.2 if open_ else 0.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if arch_curtain != null:
		var m := (arch_curtain.mesh as QuadMesh).material as ShaderMaterial
		var tw2 := create_tween()
		tw2.tween_method(func(v: float) -> void: m.set_shader_parameter("strength", v), 1.0 - float(open_), float(open_), 0.8)
		var l: OmniLight3D = arch_curtain.get_meta("light")
		if l != null:
			tw2.parallel().tween_property(l, "light_energy", 1.6 if open_ else 0.0, 0.8)


func _process(dt: float) -> void:
	if arrival_shimmer != null and _arrive_t > 0.0:
		_arrive_t = maxf(0.0, _arrive_t - dt)
		var m := (arrival_shimmer.mesh as QuadMesh).material as ShaderMaterial
		m.set_shader_parameter("strength", 0.35 * clampf(_arrive_t / 1.2, 0.0, 1.0))
	if magister != null and magister.overlay != null:
		magister.overlay.visible = in_yard() and not book_open


## The spot the player would use now: one he stands on (a found duel's dais), else the one he looks at best within
## reach (hub.use_cone_deg past its own size). Null: nothing (the calm hub shows no screen element at all).
func pick_spot() -> HubSpot:
	if wizard == null or magister == null:
		return null
	var p := player_pos()
	var best: HubSpot = null
	var best_a := Tuning.f("hub.use_cone_deg")
	for s: HubSpot in spots:
		if not s.enabled:
			continue
		if s.kind == "use" and s.verb in ["Enter the duel", "Duel hall"]:
			var dp := s.global_position
			if Vector2(p.x - dp.x, p.z - dp.z).length() < Tuning.f("hub.dais_r_m"):
				return s
			continue
		var a := s.look_angle(magister, p)
		if a <= best_a:
			best_a = a
			best = s
	return best


## Counts for the budget tests and the probe (docs/style/hud_hub.md B10).
func counts() -> Dictionary:
	var shadowed := 0
	for l in lights:
		if l is Light3D and (l as Light3D).shadow_enabled and not (l is DirectionalLight3D):
			shadowed += 1
	var yard := 0
	for r: HubRepair.Rec in repair.recs:
		if r.zone == "yard":
			yard += 1
	return {"breakables": kit.placed.size(), "yard_breakables": yard, "lights": lights.size(), "shadowed": shadowed, "spots": spots.size()}
