extends Node
var done := false
var d: CreatureDirector
var n := 0
var cid := "alchemy_toad"
func _process(_dt: float) -> void:
	if not done:
		done = true
		var args := _ua()
		if not args.is_empty():
			cid = args[0]
		var host := Node3D.new()
		add_child(host)
		d = CreatureDirector.open(host, CreatureDirector.index_of(cid), true)
		d.yard.caster.frame_clock = true
		d.caster.show_placeholder = false
		get_tree().physics_frame.connect(_step)
func _step() -> void:
	n += 1
	if n % 60 == 0 or n < 4:
		var s := ""
		for a: Creature in d.active:
			var b := a.brain
			s += "%s st=%s mem=%s mv=%s pos=%s tel=%.2f | " % [a.cid, b.state if b else "-", a.memory.get("state", ""), a.moves.cur.get("id", "") + ":" + String(a.moves.cur.get("phase", "")) if a.moves and not a.moves.cur.is_empty() else "", a.pos().snapped(Vector3.ONE * 0.01), a.telegraph]
		print("t=%.1f wiz=%s %s" % [n / 120.0, d.player().snapped(Vector3.ONE * 0.01), s])
	if n == 240:
		for a: Creature in d.active:
			print("moves=", a.moves.list.keys(), " ready_at=", a.moves.ready_at, " clock=", a.moves.clock, " tier=", a.brain.tier if a.brain else {})
	if n > 120 * int(_ua()[1] if _ua().size() > 1 else "8"):
		get_tree().quit()

func _ua() -> PackedStringArray:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--probe")
	return a.slice(i + 2) if i >= 0 else a
