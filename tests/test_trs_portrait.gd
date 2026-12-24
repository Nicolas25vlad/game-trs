extends SceneTree

var failed := 0

func _check(ok: bool, description: String) -> void:
	if not ok:
		failed += 1
		push_error(description)

func _initialize() -> void:
	var script := load("res://game/trs_portrait.gd") as GDScript
	if script == null or not script.can_instantiate():
		quit(1)
		return
	var portrait: RefCounted = script.new()
	var head := Node3D.new()
	var parts: Dictionary = portrait.build(head, {"hairStyle":"bald", "skin":"#5e3726"})
	var face: MeshInstance3D = parts.face
	var bounds := face.mesh.get_aabb()
	_check(bounds.size.y > 0.22 and bounds.size.y < 0.26 and bounds.size.x < 0.2, "Head fits a real player in metres")
	_check(head.get_child_count() == 1, "Bare head has no hair or beard")
	var open: Array[float] = [0.62, 0.1, 1.15, 1.0, 0.75, 1.05, -0.2, 0.0]
	var calm: Array[float] = [0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0]
	portrait.animate(parts, open, 0.0)
	_check(face.get("blend_shapes/Open") > 0.9 and face.get("blend_shapes/Smile") > 0.5, "Goal opens the mouth and lifts its corners")
	var blink := false
	var awake := false
	for frame in 360:
		portrait.animate(parts, calm, frame / 60.0)
		blink = blink or face.get("blend_shapes/Blink") > 0.9
		awake = awake or face.get("blend_shapes/Blink") < 0.1
	_check(blink and awake and face.get("blend_shapes/Open") == 0.0, "Neutral recovers from a shout and blinks at 60 Hz")
	var styles := ["short", "medium", "long", "shaved", "mohawk", "curly", "kinky", "wavy", "straight", "afro", "braids", "dreads", "bun", "ponytail", "quiff", "fringe", "spiky", "parted", "fade", "cap"]
	var beards := ["short", "full", "long", "goatee", "thinMustache", "thickMustache", "mustacheGoatee", "sideburns", "stubble"]
	var cuts := {}
	var trims := {}
	for i in styles.size():
		var other := Node3D.new()
		var look: Dictionary = portrait.build(other, {"hairStyle": styles[i], "beardStyle": beards[i % beards.size()], "skin":"#f4c8a8", "headShape":"heart", "nose":1.2})
		var instance: MeshInstance3D = look.face
		_check(instance.mesh == face.mesh and instance.material_override != face.material_override, "Skin tints are independent on shared geometry")
		_check(instance.get("blend_shapes/Nose") > 0.0 and instance.get("blend_shapes/Jaw") < 0.0, "Nose and heart jaw customize the mesh")
		cuts[other.get_node("Hair").mesh] = true
		trims[other.get_node("Beard").mesh] = true
		portrait.animate(look, open, 0.5)
		_check(face.get("blend_shapes/Open") == 0.0, "Expressions cannot leak across teammates")
		other.free()
	_check(cuts.size() == styles.size() and trims.size() == beards.size(), "Each cut and trim selects distinct geometry")
	head.free()
	print("Portrait: %d cuts, %d trims, %d failures" % [cuts.size(), trims.size(), failed])
	quit(int(failed > 0))
