extends Node
var t


class ExitSpy extends AcademySession:
	var requests := 0

	func _exit_application() -> void:
		requests += 1


# Observe the default and private names without opening either save.
class ProfileSpy extends "res://scripts/autoload/save.gd":
	var selected := ""
	var migrated := false

	func load_save() -> void:
		selected = path

	func _migrate_old_name() -> void:
		migrated = true

	func check_migration(scratch: String) -> void:
		path = scratch
		super.load_save()


func test_quit_on_the_title_exits_instead_of_reopening_the_title() -> void:
	var s := ExitSpy.new()
	s.boot = "title"
	s.headless = true
	add_child(s)
	await get_tree().process_frame
	var first := s.title
	first.chosen.emit("quit")
	t.eq(s.requests,1,"one exit request from the title")
	t.check(first == s.title and not s.ui.paused and not s._busy, "no pause or second title")
	s.queue_free()
	await get_tree().process_frame


func test_playtest_slot_is_fixed_and_does_not_import_a_previous_campaign() -> void:
	if not t.check(Save._scratch,"isolated observer"):
		return
	var standard := ProfileSpy.new()
	standard._open_profile(PackedStringArray([]))
	t.eq(standard.selected, Save.PATH, "ordinary boot keeps its slot")
	var private := ProfileSpy.new()
	private._open_profile(PackedStringArray(["--playtest-save","custom.json","--hub"]))
	t.eq(private.selected,"user://academy_playtest.json","no arbitrary path")
	t.check(not private._scratch and private.path != standard.path, "a persistent independent name")
	private.check_migration(Save.path + ".extra")
	t.check(not private.migrated, "no imports for a new private or scratch profile")
	var demo := ProfileSpy.new()
	demo._open_profile(PackedStringArray(["--playtest-save","--demo"]))
	t.check(demo.path.is_empty(), "demo stays in memory")
	demo.free()
	private.free()
	standard.free()
