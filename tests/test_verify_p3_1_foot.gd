extends Node
## Verifier probe for P3-1 (not in the gate): one strong blow low on a column (doc: cover breaks in TWO strong hits).

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_one_strong_blow_low_on_a_column() -> void:
	for hy in [0.15, 0.3, 0.45, 0.6, 1.0]:
		var c := Courtyard.open(self, true)
		await _steps(2)
		var col: Breakable = c.columns[0]
		var n0 := col._chunks.size()
		var before: Array = Breakable.pieces.duplicate()
		var at := col.global_position + Vector3(0, hy, 0) - Vector3(0.3, 0, 0)
		col.struck(at, Tuning.f("cover.strong_hit_J"), Vector3(1, 0, 0))
		var shaft := false
		for ch in c.get_children():
			if ch is FallingShaft:
				shaft = true
		await _steps(240)
		var loose := Breakable.pieces.filter(func(p): return is_instance_valid(p) and not before.has(p)).size()
		var standing := is_instance_valid(col) and not col.broken
		var left := col._chunks.filter(func(ch): return ch.alive).size() if is_instance_valid(col) else 0
		print("     one strong blow at %.2f m: column still standing %s (%d of %d pieces on it), %d loose pieces, shaft %s" % [hy, standing, left, n0, loose, shaft])
		t.check(standing, "one strong blow at %.2f m does not bring a column down (doc: two strong hits)" % hy)
		c.queue_free()
		Physique.forced = ""
		await _steps(2)
