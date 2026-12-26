extends RefCounted
## Hand-drawn half footprints, in cast radii. The subject approaches the aim
## point from the caster side. The payload leaves it on the far side. Each
## stroke is a flat list of (right, forward) points. Blank space is safe.
const Profile := preload("res://scripts/duel/contact_profile.gd")
const U := Vector3.UP
const MOTIFS := {
	"fire": [[0,0,-0.73,0.85,-0.42,1.68],[0,0,0.81,0.92],[0,0,0.17,1.25,-0.07,2.1]], # Three tongues
	"water": [[0,0,-0.84,0.74,-0.65,1.6,0.16,1.99,0.93,1.66,0.65,1.06]], # Breaking wave
	"earth": [[0,0,0,1.1],[-1.54,1.1,1.54,1.1],[-0.85,1.1,-0.85,1.85,0.85,1.85,0.85,1.1]], # Lintel with a second course
	"air": [[0,0,-1.41,0.82,-0.71,1.3],[0,0,1.41,0.82,0.71,1.3],[0,0,0,1.86]], # Gust and vanes
	"ice": [[0,0,0,2.16],[-1.03,0.6,0,1.25,1.03,0.6],[-0.64,1.3,0,1.82,0.64,1.3]], # Frost spine
	"lightning": [[0,0,0.94,0.88,-0.47,0.88,0.54,2.02],[0.03,0.88,-1.04,1.86]], # Forked discharge
	"telekinesis": [[0,0,-1.25,0.82,-1.25,1.62,-0.58,1.62],[0,0,1.25,0.82,1.25,1.62,0.58,1.62]], # Opposed grips
	"levitation": [[0,0,-0.64,0.9,0,1.85,0.64,0.9,0,0],[-1.26,1.77,0,1.85,1.26,1.77]], # Kite and lifted yard
	"metal": [[0,0,-0.58,1.6],[-1.25,1.22,0.31,1.92,0.89,1.35,-1.06,0.64,-1.25,1.22]], # Angled mallet
	"psychic": [[0,0,0,0.78,-1.25,1.25,0,2.03,1.25,1.25,0,0.78]], # Open eye
	"shadow": [[0,0,0.81,0.44,1.04,1.24,0.43,1.97,-0.36,1.96],[-0.87,0.81,-0.1,1.28]], # Crescent
	"necromancy": [[0,0,0,1.57],[-0.63,2.04,0,1.57,0.63,2.04],[-1,0.47,0,1.04,1,0.47]], # Rising bone
	"life": [[0,0,0,0.63,-1.17,1.31,-0.71,1.99,0,1.36,0.71,1.99,1.17,1.31]], # Paired leaves
	"blood": [[0,0,-0.76,1.48,0,2.16,0.76,1.48,0,0],[0,1.15,0,1.58]], # Cut teardrop
	"arcane": [[0,0,0,2.17],[-1.15,0.61,1.15,1.68],[-1.15,1.68,1.15,0.61]], # Six-point spark
	"time": [[0,0,0.93,0.36,-0.89,1.87,0.89,1.87,-0.93,0.36,0,0]], # Hourglass
	"blades": [[0,0,-0.51,0.73,-1.36,1.62,-1.26,0.96],[0,0,0.84,0.56,1.09,1.79,0.44,1.21]], # Opposite scythes
	"gravity": [[0,0,0,1.82],[-1.4,1.77,0,0.66,1.4,1.77],[-1.28,0.61,0,0.66,1.28,0.61]], # Funnel
	"space": [[0,0,-1.33,0.51,-1.33,1.56,-0.64,1.56],[0.44,0.92,1.29,0.92,1.29,1.94,0.48,1.94]], # Separated door jambs
	"alchemy": [[0,0,0,0.74,-1.02,1.85,1.02,1.85,0,0.74],[-0.64,0.48,0.64,0.48]], # Retort
	"size": [[0,0,0,1.9],[-0.55,0.48,0.55,0.48],[-1.05,1.19,1.05,1.19],[-1.5,1.9,1.5,1.9]], # Growing steps
	"illusion": [[0,0,0.67,0.75,-0.14,1.41],[-1.11,0.52,-0.5,1.17,-1.16,1.84],[0.88,1.68,1.44,1.1]], # False echoes
	"sound": [[0,0,0,0.83],[-0.66,0.44,0,0.83,0.66,0.44],[-1.36,1.14,0,1.87,1.36,1.14]], # Two wave fronts
	"nature": [[0,0,-0.24,0.77,0.41,1.33,0.26,2.1],[-0.24,0.77,-1.31,1.39],[0.41,1.33,1.24,0.75]], # Budding branch
	"light": [[0,0,0,2.19],[0,0,-1.38,1.31],[0,0,1.38,1.31],[-0.99,1.92,-0.72,1.67],[0.99,1.92,0.72,1.67]], # Split sunbeams
	"animation": [[0,0,0,1.28],[-1.35,1.39,-0.73,0.69,0,1.28,0.7,0.69,1.35,1.39],[0,1.28,-0.28,1.97]], # Marionette
	"beasts": [[0,0,-0.66,0.75,0.66,0.75,0,0],[-1.12,1.32,-0.98,1.78],[0,1.4,0,2.12],[1.12,1.32,0.98,1.78]], # Paw and claws
	"chaos": [[0,0,-1.27,0.94,0.64,1.88,0.47,0.71,1.45,1.31],[-0.43,1.33,-0.96,2.01]], # Broken switchback
}


static func path(a: String,b: String,axis: Vector3,span: float) -> Array:
	var out := []
	var side := axis.cross(U)*span
	for head in [false,true]:
		var along := axis * (span if head else -span)
		for stroke: Array in MOTIFS[b if head else a]:
			var p := side*float(stroke[0])+along*float(stroke[1])
			for i in range(2,stroke.size(),2):
				var q := side*float(stroke[i])+along*float(stroke[i+1])
				out.append([p,q,head])
				p = q
	return out


## Each arm is narrower than the old five-metre cross. Preserve the broad
## contact under the aim point without filling in the gaps between prongs.
static func inside(lines: Array, p: Vector3, width: float) -> bool:
	if lines.is_empty():
		return false
	return p.slide(U).length_squared() <= width*width or Profile.inside(lines,p,width*0.56)


static func clip(lines: Array,lab,anchor: Vector3) -> Array:
	var retained := []
	for segment: Array in lines:
		var start: Vector3 = anchor+segment[0]
		var end: Vector3 = anchor+segment[1]
		if lab._clear(anchor,start) and lab._clear(anchor,end) and lab._clear(start,end):
			retained.append(segment)
	return retained
