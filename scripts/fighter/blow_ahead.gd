extends RefCounted
## What the next blow on a man will ask of his look, answered before it comes: a little each frame, never more than BUDGET_US of it, from
## the moment he is dressed. What is asked for before its turn is worked out then, in the blow, as it was: the answers are the same, only
## the frame that pays is another. (FineBody._shut_in: which voxels behind a wound may be drawn. Two fifths of what a wounding blow cost
## was that one question, asked anew for each voxel near the first wounds of a part. docs/tech/blow_cost.md)
const BUDGET_US := 400

static var _todo := []   # [what answers (a Callable that takes the time to stop at and says whether it is done)]
static var _on := false


static func want(work: Callable) -> void:
	_todo.append(work)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or _on:
		return
	_on = true
	tree.process_frame.connect(_step)


static func _step() -> void:
	run(BUDGET_US)
	if _todo.is_empty():
		_on = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_step)


## Works for `us` microseconds, or until nothing is left. Whether nothing is.
static func run(us: int) -> bool:
	var end := Time.get_ticks_usec() + us
	while not _todo.is_empty():
		if not (_todo[0] as Callable).call(end):
			return false
		_todo.pop_front()
	return true
