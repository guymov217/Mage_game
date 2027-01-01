extends Node
## What the player sees is Ordan, never Wrecksmith: the default scene (main.gd -> Courtyard.open) builds no Arena, Match, Hud
## (Ordan's own OrdanHud, the mana and focus bars, is allowed), menu, beast or crowd and plays no crowd murmur; no Wrecksmith art is in the project (art/voxel holds only Ordan's kits: ac_* courtyard,
## lib_* Great Library, sp_* spell walls, env_* dressing, ms_*/dr_* masonry and the destruction test room, hub_* academy hub;
## no sky, textures, splash or icon) and none is loaded; the project is called Ordan and has no boot splash.

var t

## Ordan's own model prefixes (tools/gen_*_art.py): ac_ courtyard, lib_ Great Library, env_ environment dressing,
## sp_ spell walls, ms_ masonry, dr_ the destruction test room, hub_ the academy hub (tools/gen_hub_art.py),
## party_ the social maps' furniture (tools/gen_furniture_art.py), grave_ what lies in the tombs (tools/gen_grave_art.py).
const KITS := ["ac_", "lib_", "env_", "sp_", "ms_", "dr_", "hub_", "party_", "grave_"]

static func _ours(f: String) -> bool:
	for k in KITS:
		if f.begins_with(k):
			return true
	return false

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _all(n: Node, out: Array) -> void:
	out.append(n)
	for ch in n.get_children():
		_all(ch, out)

func test_the_default_scene_builds_nothing_of_wrecksmith() -> void:
	var c := Courtyard.open(self, true)
	await _steps(60)
	var nodes := []
	_all(get_tree().root, nodes)
	var bad := []
	for n in nodes:
		if n is OrdanHud:
			continue   # (Ordan's own textless mana and focus bars, the doc's HUD: not Wrecksmith's arena Hud)
		if n is Arena or n is Match or n is Beast or n is ArenaMap or n is Spectacle:
			bad.append(n.name)
			continue
		var scr: Script = n.get_script()
		if scr != null:
			var path := scr.resource_path
			if path.begins_with("res://scripts/ui/") or path.contains("hud") or path.contains("menu") or path.contains("/beast/"):
				bad.append("%s (%s)" % [n.name, path])
		var nm := String(n.name).to_lower()
		if nm.contains("crowd") or nm.contains("hud") or nm.contains("menu") or nm.contains("arena"):
			bad.append(n.name)
	t.check(bad.is_empty(), "no Arena, Match, Hud, menu, beast or crowd in the tree (%s)" % [bad])
	t.check(Sfx._ambience == null, "no crowd murmur")
	t.check(Sfx.music == null and nodes.all(func(n): return not n is Music), "no old soundtrack or procedural player")
	t.check(c.wizards.size() == 2 and c.wizards.all(func(w): return String(w.f.get_meta("physique", "")) == "human"), "the wizards are drawn in the detailed look, never the classic or strong blocks")
	t.check(c.wizards.all(func(w): return String(w.f.build_pref) == WizardLook.build_of(w)), "in the build WizardLook picks, not a gladiator's (hero, brute)")
	c.queue_free()
	Physique.forced = ""

func test_no_wrecksmith_art_is_in_the_project_or_loaded() -> void:
	var c := Courtyard.open(self, true)
	await _steps(4)
	var d := DirAccess.open("res://art/voxel")
	var other := []
	if d != null:
		for f in d.get_files():
			if not _ours(f):
				other.append(f)
	t.check(d != null and other.is_empty(), "art/voxel holds only Ordan's kit (%s)" % [other])
	for p in ["res://art/sky", "res://art/textures", "res://art/intro", "res://art/achievements", "res://art/icon", "res://art/splash.png", "res://icon.png"]:
		t.check(not FileAccess.file_exists(p) and not DirAccess.dir_exists_absolute(p), "no %s" % p)
	var loaded := []
	for k in VoxelArt._templates:
		if not _ours(String(k)):
			loaded.append(k)
	t.check(loaded.is_empty(), "no Wrecksmith model loaded (%s)" % [loaded])
	t.eq(String(ProjectSettings.get_setting("application/config/name")), "Ordan", "the project is Ordan")
	t.check(String(ProjectSettings.get_setting("application/boot_splash/image", "")) == "", "no boot splash")
	t.eq(String(ProjectSettings.get_setting("application/run/main_scene")), "res://scenes/main.tscn", "the main scene is Ordan's entry")
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	t.check(src.contains("Courtyard.open") and not src.contains("Arena.") and not src.contains("Match.new") and not src.contains("Loc.apply"), "main.gd opens the courtyard and nothing of Wrecksmith's")
	c.queue_free()
	Physique.forced = ""
