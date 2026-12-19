extends SceneTree
## Launcher of the destruction budget probe (tools/destruction_probe_run.gd: what it measures and how to read it).
## The probe is loaded once the autoloads are in the tree (a --script's own classes are compiled before them).
##   G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=idle n=800
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=wall n=800 wake=blocks
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=wall n=800 wake=chunks [per_tick=4]
##   $G --headless --path . --script res://tools/destruction_probe.gd -- scene=graph n=2000


func _initialize() -> void:
	var holder := Node3D.new()
	holder.name = "ProbeWorld"
	root.add_child(holder)
	var scr: Script = load("res://tools/destruction_probe_run.gd")
	holder.add_child(scr.new())
