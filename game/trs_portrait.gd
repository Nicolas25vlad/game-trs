extends RefCounted

const LIBRARY := preload("res://assets/players/portrait/portrait.glb")
const COMPLEXION := preload("res://assets/players/portrait/complexion.gdshader")
const FEATURES := {"Nose": "nose", "Ears": "ears", "EyeSize": "eyeSize", "BrowSize": "brows"}
const SHAPES := {"round": Vector3(0.12, -0.23, 1.02), "oval": Vector3(-0.12, 0.18, 0.98), "square": Vector3(0.75, 0.22, 1.04), "long": Vector3(-0.13, 0.77, 0.94), "heart": Vector3(-0.66, 0.26, 1.03), "wide": Vector3(0.48, -0.3, 1.12)}

var _library: Dictionary = {}
var _strand_materials: Dictionary = {}

func _init() -> void:
	var gallery := LIBRARY.instantiate()
	for piece: MeshInstance3D in gallery.find_children("*", "MeshInstance3D", true, false):
		_library[piece.name] = piece.mesh
	gallery.free()

func _part(head: Node3D, label: String, key: String, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = _library[key]
	piece.material_override = material
	head.add_child(piece)
	return piece

func _strands(tint: Color) -> StandardMaterial3D:
	if not _strand_materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_texture = _library.Hair_short.surface_get_material(0).albedo_texture
		material.albedo_color = (tint.srgb_to_linear() / Color(0.049, 0.024, 0.014)).linear_to_srgb()
		material.roughness = 0.8
		material.metallic_specular = 0.2
		_strand_materials[tint] = material
	return _strand_materials[tint]

func build(head: Node3D, appearance: Dictionary) -> Dictionary:
	var material := ShaderMaterial.new()
	material.shader = COMPLEXION
	material.set_shader_parameter("complexion", _library.Face.surface_get_material(0).albedo_texture)
	material.set_shader_parameter("skin", Color.from_string(appearance.get("skin", ""), Color("#dcb08c")))
	material.set_shader_parameter("eyes", Color.from_string(appearance.get("eyeColor", ""), Color("#563c28")))
	material.set_shader_parameter("lips", Color.from_string(appearance.get("mouthColor", ""), Color("#9a5048")))
	var face := _part(head, "Face", "Face", material)
	var shape: Vector3 = SHAPES.get(appearance.get("headShape", "round"), SHAPES.round)
	head.scale.x *= shape.z
	var style: String = appearance.get("hairStyle", "short")
	var hair := Color.from_string(appearance.get("hairColor", ""), Color("#30241e"))
	if style != "bald":
		var cut := _part(head, "Hair", "Hair_" + style if _library.has("Hair_" + style) else "Hair_short", _strands(hair))
		var volume := clampf(appearance.get("hairVolume", 1.0), 0.5, 2.0) - 1.0
		cut.scale += Vector3(0.08, 0.22, 0.08) * volume
	var band: String = appearance.get("headband", "")
	if not band.is_empty():
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = Color.from_string(band, Color.WHITE)
		_part(head, "Headband", "Headband", fabric)
	var trim: String = appearance.get("beardStyle", "none")
	var jaw := clampf(shape.x + (float(appearance.get("jaw", 1.0)) - 1.0) * 2.0, -1.0, 1.0)
	var chin := clampf(shape.y + (float(appearance.get("chin", 1.0)) - 1.0) * 2.0, -1.0, 1.0)
	var parts := {"face": face, "beard": null}
	if _library.has("Beard_" + trim):
		var tint := Color.from_string(appearance.get("beardColor", ""), hair)
		if trim == "stubble":
			tint = tint.lerp(material.get_shader_parameter("skin"), 0.46)
		parts.beard = _part(head, "Beard", "Beard_" + trim, _strands(tint))
		parts.beard.set("blend_shapes/Jaw", jaw)
		parts.beard.set("blend_shapes/Chin", chin)
	face.set("blend_shapes/Jaw", jaw)
	face.set("blend_shapes/Chin", chin)
	for key in FEATURES:
		face.set("blend_shapes/" + key, clampf((float(appearance.get(FEATURES[key], 1.0)) - 1.0) * 2.0, -1.0, 1.0))
	return parts

func animate(parts: Dictionary, face: Array[float], time: float) -> void:
	var blink := 1.0 - smoothstep(0.012, 0.079, absf(fposmod(time, 3.73) - 1.82))
	var skin: MeshInstance3D = parts.face
	skin.set("blend_shapes/Blink", maxf(blink, 1.0 - face[2]))
	skin.set("blend_shapes/Raise", face[0])
	skin.set("blend_shapes/Furrow", face[1])
	_mouth(skin, face)
	if parts.beard != null:
		_mouth(parts.beard, face)

func _mouth(mesh: MeshInstance3D, face: Array[float]) -> void:
	mesh.set("blend_shapes/Open", face[3])
	mesh.set("blend_shapes/Smile", face[4])
	mesh.set("blend_shapes/Width", face[5] - 1.0)
