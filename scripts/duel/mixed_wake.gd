extends RefCounted
## The subject fans out from the flying body. The payload folds inward
## from its own smaller sculpture. At contact the same two edges open
## in casting order. None of these marks is an aim line or a hit test.
const Profile := preload("res://scripts/duel/school_style.gd")

# In local voxel widths, starting at the centre of the cast. The dominant
# direction evokes the school's contact, e.g. lifted pinions vs a sinking well.
const EDGES := {
	"fire": [Vector2(2,0), Vector2(3,6), Vector2(5,1), Vector2(8,9), Vector2(7,2), Vector2(12,6)], # Three tongues of flame
	"water": [Vector2(2,-3), Vector2(5,-4), Vector2(8,-2), Vector2(9,2), Vector2(7,3), Vector2(6,1), Vector2(10,0), Vector2(13,2)], # Breaking crest
	"earth": [Vector2(3,0), Vector2(3,-3), Vector2(7,-3), Vector2(7,-6), Vector2(12,-6), Vector2(12,-3)], # Stepped retaining wall
	"air": [Vector2(3,2), Vector2(5,6), Vector2(10,7), Vector2(12,4), Vector2(11,1), Vector2(8,2), Vector2(10,4)], # Returning gust
	"ice": [Vector2(3,-2), Vector2(5,3), Vector2(6,-4), Vector2(10,1), Vector2(9,-7), Vector2(13,-3)], # Fractured shelf
	"lightning": [Vector2(3,5), Vector2(6,4), Vector2(4,0), Vector2(10,3), Vector2(8,-2), Vector2(13,7)], # Thunder fork
	"telekinesis": [Vector2(3,1), Vector2(4,4), Vector2(11,4), Vector2(13,1), Vector2(13,-3), Vector2(10,-4), Vector2(8,-2)], # Crooked fingers
	"levitation": [Vector2(2,3), Vector2(4,7), Vector2(4,4), Vector2(8,9), Vector2(7,5), Vector2(11,10)], # Rising pinions
	"metal": [Vector2(2,-3), Vector2(5,-5), Vector2(10,-5), Vector2(11,2), Vector2(8,2), Vector2(8,-2), Vector2(6,-2), Vector2(6,2), Vector2(9,5)], # Horseshoe magnet
	"psychic": [Vector2(3,4), Vector2(8,5), Vector2(13,1), Vector2(8,-2), Vector2(4,-2), Vector2(2,1), Vector2(6,3), Vector2(8,1)], # Open eye
	"shadow": [Vector2(4,1), Vector2(11,0), Vector2(13,-5), Vector2(9,-3), Vector2(8,-7), Vector2(6,-4), Vector2(11,-8)], # Trailing bat wing
	"necromancy": [Vector2(3,-4), Vector2(4,3), Vector2(6,5), Vector2(6,-3), Vector2(8,3), Vector2(10,4), Vector2(11,-5)], # Rib cage
	"life": [Vector2(2,2), Vector2(3,7), Vector2(7,5), Vector2(5,2), Vector2(3,2), Vector2(6,2), Vector2(9,6), Vector2(12,7)], # Sprout
	"blood": [Vector2(4,1), Vector2(8,-3), Vector2(8,-6), Vector2(5,-8), Vector2(3,-6), Vector2(4,-3), Vector2(8,1), Vector2(11,0)], # Heavy teardrop
	"arcane": [Vector2(3,0), Vector2(9,5), Vector2(7,-3), Vector2(3,3), Vector2(12,0), Vector2(9,-3)], # Faceted star
	"time": [Vector2(2,4), Vector2(11,4), Vector2(4,-5), Vector2(12,-5), Vector2(5,3), Vector2(8,3)], # Hourglass
	"blades": [Vector2(4,4), Vector2(3,-1), Vector2(8,5), Vector2(7,-1), Vector2(13,5), Vector2(12,-2)], # Serrated edge
	"gravity": [Vector2(3,2), Vector2(12,2), Vector2(4,-2), Vector2(11,-2), Vector2(6,-5), Vector2(10,-5), Vector2(8,-10)], # Collapsing funnel
	"space": [Vector2(4,-1), Vector2(4,7), Vector2(8,7), Vector2(8,-6), Vector2(12,-6), Vector2(12,1)], # Offset doorway
	"alchemy": [Vector2(4,5), Vector2(7,5), Vector2(7,1), Vector2(12,-4), Vector2(3,-4), Vector2(6,1), Vector2(10,5)], # Flask
	"size": [Vector2(2,0), Vector2(2,2), Vector2(5,2), Vector2(5,6), Vector2(9,6), Vector2(9,10), Vector2(12,10)], # Expanding steps
	"illusion": [Vector2(2,5), Vector2(6,4), Vector2(4,-3), Vector2(8,-3), Vector2(9,4), Vector2(13,3), Vector2(11,-4)], # Double image
	"sound": [Vector2(2,0), Vector2(3,3), Vector2(4,-2), Vector2(6,8), Vector2(8,-6), Vector2(10,4), Vector2(11,-2), Vector2(13,0)], # Pressure wave
	"nature": [Vector2(1,-1), Vector2(4,-6), Vector2(5,-3), Vector2(4,2), Vector2(8,-4), Vector2(11,-3), Vector2(9,-7)], # Barbed root
	"light": [Vector2(4,2), Vector2(6,8), Vector2(7,2), Vector2(13,2), Vector2(7,0), Vector2(6,-5), Vector2(8,1)], # Crossed rays
	"animation": [Vector2(3,6), Vector2(5,1), Vector2(6,-3), Vector2(8,5), Vector2(11,6), Vector2(10,-2)], # Marionette strings
	"beasts": [Vector2(3,5), Vector2(5,-2), Vector2(8,1), Vector2(10,-5), Vector2(13,-1)], # Bounding paws
	"chaos": [Vector2(2,-4), Vector2(11,5), Vector2(6,7), Vector2(4,-2), Vector2(12,-1), Vector2(8,-6), Vector2(10,2)], # Broken spiral
}

var points := PackedVector3Array()
var delay := 0.0
var school := ""


func _init(id: String, answer: bool) -> void:
	school = id
	var row := Profile.definition(id)
	delay = float(row[2])
	var side := 1.0 if answer else -1.0
	var edge: Array = EDGES[id]
	points.append(Vector3.ZERO)
	# The school's lateral, lift and push components incline its outline.
	# In bolt space forward is -Z. Apply the lean progressively from the root.
	var lean := Vector3(float(row[3]), float(row[4]), -float(row[5])) * 1.4
	for p: Vector2 in edge:
		points.append(Vector3(side * p.x, p.y, 0.0) + lean * (float(points.size()) / edge.size()))


func sample(u: float) -> Vector3:
	var cursor := clampf(u, 0.0, 1.0) * (points.size() - 1)
	var i := mini(floori(cursor), points.size() - 2)
	return points[i].lerp(points[i + 1], cursor - i)


## Lab effects are children of the court. A classroom projectile is
## nested under its own SpellFx and director.
static func reduced(owner_node: Node) -> bool:
	var node := owner_node
	while node != null:
		if node.has_method("reduce_spell_motion"):
			return bool(node.call("reduce_spell_motion"))
		node = node.get_parent()
	return false


## Replace loose sparks with a tapered, two-tone edge and a moving jewel.
## Even the longest design fits in the original 70 triangle spark budget.
func draw(fx, t: float, still: bool) -> void:
	var reach := 1.0 if still else smoothstep(0.0, 0.32, t)
	var cursor := maxf(0.01, reach) * (points.size() - 1)
	var last := Vector3(0.0, 0.39, 0.34)
	var origin := last
	var size := Vector3(0.079, 0.047, 0.064)
	for i in ceili(cursor):
		var p := points[i].lerp(points[i + 1], minf(1.0, cursor - i))
		var tip := origin + p * size
		var taper := 1.0 - 0.56 * float(i) / points.size()
		fx._line(last, tip, 0.088 * taper, fx.tint.darkened(0.26))
		fx._line(last, tip, 0.036 * taper, fx.glow)
		if i % 3 == 1 and i + 1 < cursor:
			fx._facet(tip, Vector3(0.044, 0.055, 0.044), fx.tint)
		last = tip
	fx._facet(last, Vector3(0.059, 0.08, 0.059), fx.glow)
