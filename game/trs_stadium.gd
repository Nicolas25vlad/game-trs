extends RefCounted
class_name TRSStadium

const CROWD := preload("res://game/trs_crowd.gd")
const TOWER := preload("res://assets/stadium/arena_floodlight_tower.glb")
const BLUE := Color("#215a92")
const SKY_BLUE := Color("#367ab7")
const YELLOW := Color("#f2bd3a")
const STEEL := Color("#9baeba")
const NAVY := Color("#102842")
const WHITE := Color("#f2f6f1")

var _field: Node3D
var _pitch: Dictionary
var _blocks: Array[Transform3D] = []
var _colors := PackedColorArray()
var _signs := SurfaceTool.new()
var _labels: Dictionary = {}
var _frame := StandardMaterial3D.new()

func build(view: Node3D, state: TRSMatch) -> void:
	build_lighting(view)
	_field = Node3D.new()
	_field.name = "Field"
	view.add_child(_field)
	_pitch = state.P
	_pitch_surface()
	_markings()
	_goals()
	if _pitch.small:
		var campus := preload("res://assets/stadium/germinare_campus.glb").instantiate()
		var campus_material := StandardMaterial3D.new()
		campus_material.vertex_color_use_as_albedo = true
		campus_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		campus_material.roughness = 0.9
		for surface in campus.find_children("*", "MeshInstance3D", true, false):
			(surface as MeshInstance3D).material_override = campus_material
		_field.add_child(campus)
		_school_spectators()
	else:
		_arena(state.teams)
		_build_blocks()

func _school_spectators() -> void:
	var uniforms := [WHITE, WHITE, NAVY, Color("#626871"), Color("#d6813c")]
	var rows: Array[Dictionary] = []
	for row in 5:
		rows.append({"start": Vector3(-13.0, 0.36 + row * 0.42, 15.65 + row * 0.8),
			"direction": Vector3.RIGHT, "facing": Vector3.FORWARD, "count": 16, "spacing": 0.88, "colors": uniforms})
	rows.append({"start": Vector3(-0.7, 0.30, 14.8), "direction": Vector3.RIGHT,
		"facing": Vector3.FORWARD, "count": 23, "spacing": 0.95, "colors": uniforms})
	rows.append({"start": Vector3(-33, 0, -17.8), "direction": Vector3.RIGHT,
		"facing": Vector3.BACK, "count": 30, "spacing": 1.65, "colors": uniforms})
	CROWD.create_rows(_field, rows, 5)

func build_lighting(view: Node3D) -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#224578")
	sky_material.sky_horizon_color = Color("#c0d8ee")
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	sky_material.ground_bottom_color = Color("#587591")
	sky_material.ground_curve = 0.45
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c0d1e2")
	environment.ambient_light_energy = 0.47
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.15
	world.environment = environment
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "ArenaSun"
	sun.light_color = Color("#fff2dc")
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	sun.shadow_bias = 0.032
	sun.directional_shadow_max_distance = 128.0
	sun.directional_shadow_blend_splits = true
	sun.basis = Basis.looking_at(Vector3(0.56, -0.85, -0.32))
	view.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "ArenaFill"
	fill.light_color = Color("#c2e4ff")
	fill.light_energy = 0.16
	fill.basis = Basis.looking_at(Vector3(-0.6, -0.35, 0.73))
	view.add_child(fill)

func _pitch_surface() -> void:
	var length: float = _pitch.L
	var width: float = _pitch.W
	var margin := 1.4 if _pitch.small else 5.0
	var grass := PlaneMesh.new()
	grass.size = Vector2(length + margin, width + margin) * 2.0
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/stadium/turf.gdshader")
	material.set_shader_parameter("half_pitch", Vector2(length, width))
	material.set_shader_parameter("goal_half_width", _pitch.goalHalfW)
	material.set_shader_parameter("penalty_spot", _pitch.penSpot)
	material.set_shader_parameter("synthetic_pitch", _pitch.small)
	var lawn := _mesh("PlayingSurface", grass, material)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _pitch.small:
		_box(Vector3(0, -0.37, 0), Vector3(2 * length + 110, 0.64, 2 * width + 96), Color("#263c49"))

func _markings() -> void:
	var length: float = _pitch.L
	var width: float = _pitch.W
	var radius: float = _pitch.arcR
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line(lines, Vector2(0, -width), Vector2(0, width))
	_arc(lines, Vector2.ZERO, radius, 0.0, TAU, 96)
	_spot(lines, Vector2.ZERO)
	for side: float in [-1, 1]:
		var x := side * length
		_line(lines, Vector2(x, -width), Vector2(x, width))
		_line(lines, Vector2(-length, side * width), Vector2(length, side * width))
		_box_lines(lines, x, side * _pitch.boxDepth, _pitch.boxHalfW)
		var spot := Vector2(x - side * _pitch.penSpot, 0)
		_spot(lines, spot)
		if not _pitch.small:
			_box_lines(lines, x, side * _pitch.sixDepth, _pitch.sixHalfW)
			var angle := acos((_pitch.boxDepth - _pitch.penSpot) / radius)
			var axis := PI if side > 0.0 else 0.0
			_arc(lines, spot, radius, axis - angle, axis + angle, 32)
			for z: float in [-width, width]:
				var start := atan2(-z / width, -side) - PI * 0.25
				_arc(lines, Vector2(x, z), 1.0, start, start + PI * 0.5, 12)
				_box(Vector3(x, 0.78, z), Vector3(0.038, 1.56, 0.038), WHITE)
				_box(Vector3(x + side * 0.2, 1.43, z), Vector3(0.4, 0.26, 0.022), YELLOW)
	var chalk := ShaderMaterial.new()
	chalk.shader = preload("res://assets/stadium/chalk.gdshader")
	if _pitch.small:
		chalk.set_shader_parameter("line_color", Vector3(0.18, 0.27, 0.12))
	var markings := _mesh("FieldMarkings", lines.commit(), chalk)
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _box_lines(lines: SurfaceTool, x: float, depth: float, half_width: float) -> void:
	_line(lines, Vector2(x - depth, -half_width), Vector2(x - depth, half_width))
	for z: float in [-half_width, half_width]:
		_line(lines, Vector2(x, z), Vector2(x - depth, z))

func _arc(lines: SurfaceTool, center: Vector2, radius: float, start: float, end: float, segments: int) -> void:
	var last := Vector2.from_angle(start)
	for i in range(1, segments + 1):
		var direction := Vector2.from_angle(lerpf(start, end, float(i) / segments))
		_stripe(lines, center + last * radius, center + direction * radius, last, direction)
		last = direction

func _spot(lines: SurfaceTool, center: Vector2) -> void:
	lines.set_uv(Vector2.ZERO)
	lines.set_uv2(Vector2.ZERO)
	var last := center + Vector2.RIGHT * 0.12
	for i in range(1, 17):
		var next := center + Vector2.from_angle(TAU * i / 16.0) * 0.12
		for point: Vector2 in [center, last, next]:
			lines.add_vertex(Vector3(point.x, 0.012, point.y))
		last = next

func _line(lines: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var normal := (b - a).normalized().orthogonal()
	_stripe(lines, a, b, normal, normal)

func _stripe(lines: SurfaceTool, a: Vector2, b: Vector2, na: Vector2, nb: Vector2) -> void:
	var width := 0.047 if _pitch.small else 0.06
	for index: int in [0, 1, 2, 0, 2, 3]:
		var at_a := index == 0 or index == 3
		var side := 1.0 if index < 2 else -1.0
		var outward := (na if at_a else nb) * side
		var point := (a if at_a else b) + outward * width
		lines.set_normal(Vector3.UP)
		lines.set_uv(outward)
		lines.set_uv2(Vector2(width * side, 0))
		lines.add_vertex(Vector3(point.x, 0.012, point.y))

func _goals() -> void:
	var half: float = _pitch.goalHalfW
	var height: float = _pitch.goalH
	var depth: float = _pitch.netDepth
	_frame.albedo_color = WHITE
	_frame.roughness = 0.46
	var net := ShaderMaterial.new()
	net.shader = preload("res://assets/stadium/net.gdshader")
	for side: float in [-1, 1]:
		var x: float = side * _pitch.L
		var rear := x + side * depth
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var across := Vector3.BACK * half * 2.0
		var up := Vector3.UP * height
		var to_back := Vector3.RIGHT * side * depth
		_net_panel(surface, Vector3(rear, 0, -half), across, up)
		_net_panel(surface, Vector3(x, height, -half), across, to_back)
		for z: float in [-half, half]:
			var foot := Vector3(x, 0, z)
			_post(foot, foot + up)
			_net_panel(surface, foot, to_back, up)
			_beam(foot, foot + to_back, 0.048, WHITE)
			_beam(foot + to_back, foot + up + to_back, 0.037, STEEL)
			_beam(foot + up, foot + up + to_back, 0.035, WHITE)
		_post(Vector3(x, height, -half - 0.06), Vector3(x, height, half + 0.06))
		_beam(Vector3(rear, height, -half), Vector3(rear, height, half), 0.035, WHITE)
		_beam(Vector3(rear, 0, -half), Vector3(rear, 0, half), 0.048, WHITE)
		var mesh := _mesh("GoalNet%d" % int(side), surface.commit(), net)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _net_panel(surface: SurfaceTool, origin: Vector3, a: Vector3, b: Vector3) -> void:
	var squares := Vector2(roundf(a.length() / 0.13), roundf(b.length() / 0.13))
	for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		surface.set_uv(uv * squares)
		surface.add_vertex(origin + a * uv.x + b * uv.y)

func _post(start: Vector3, end: Vector3) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.06
	tube.bottom_radius = 0.06
	tube.height = start.distance_to(end)
	tube.radial_segments = 16
	var post := _mesh("GoalFrame", tube, _frame)
	post.position = (start + end) * 0.5
	post.quaternion = Quaternion(Vector3.UP, start.direction_to(end))

func _arena(teams: Array) -> void:
	var rows: Array[Dictionary] = []
	var palettes: Array[Array] = []
	for team: Dictionary in teams:
		var club: Dictionary = team.club
		var kit: Dictionary = club.get("kits", {}).get("home", {})
		var main := Color.from_string(kit.get("primary", club.get("primary", "")), BLUE)
		var trim := Color.from_string(kit.get("secondary", club.get("secondary", "")), YELLOW)
		palettes.append([main, main, main, trim, WHITE, NAVY, SKY_BLUE])
	_signs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var small: bool = _pitch.small
	var length: float = _pitch.L
	var width: float = _pitch.W
	for side: float in [-1, 1]:
		# Each stand faces local +Z; rotate the full layout, including aisles and signs.
		var touch := Basis(Vector3.UP, 0.0 if side < 0 else PI)
		var ends := Basis(Vector3.UP, -side * PI * 0.5)
		var front := width + (4.7 if small else 6.2)
		var span := length + (2.1 if small else 5.0)
		var end_front := length + (3.8 if small else 7.5)
		var end_span := width + (2.0 if small else 4.0)
		_tier(rows, palettes, touch, span, front, 1.24, 6 if small else 14, 4 if small else 8, side < 0)
		_tier(rows, palettes, ends, end_span, end_front, 1.24, 5 if small else 13, 3 if small else 5, false)
		_boards(touch, length + (1.8 if small else 3.6), width + (2.1 if small else 3.5), 6 if small else 12)
		_boards(ends, width + (1.7 if small else 3.2), length + (2.35 if small else 3.9), 4 if small else 8)
		if not small:
			_tier(rows, palettes, touch, 62.0, 57.5, 11.32, 12, 8, false, true)
			_box(Vector3(0, 9.74, side * 55), Vector3(124, 0.78, 4.5), STEEL)
			_box(Vector3(0, 10.25, side * 53), Vector3(124, 1.14, 0.3), NAVY)
			_roof(side)
		for sign_x: float in [-1, 1]:
			_corner(sign_x, side, span, end_span)
	_benches()
	CROWD.create_rows(_field, rows, 1)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = WHITE
	var signs := _mesh("Signage", _signs.commit(), ink)
	signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _tier(rows: Array[Dictionary], palettes: Array[Array], basis: Basis, span: float, front: float, base: float, count: int, sections: int, tunnel: bool, upper := false) -> void:
	var rise := 0.72 if upper else 0.62
	var run := 1.05 if upper else 0.95
	var bay := 2.0 * span / sections
	var aisle := 1.7 if _pitch.small else 2.0
	var seats := floori((bay - aisle) / 0.74)
	var spacing := (bay - aisle) / seats
	_box(basis * Vector3(0, base * 0.5, -front), Vector3(span * 2, base, run), NAVY, basis)
	for row in count:
		var y := base + row * rise
		var z := -front - row * run
		var color := YELLOW if row % 6 == 5 else BLUE if row % 2 == 1 else SKY_BLUE
		if row > 0:
			_box(basis * Vector3(0, y * 0.5, z), Vector3(span * 2, y, run), BLUE, basis)
		for section in sections:
			var x := -span + bay * (section + 0.5)
			var seats_here := seats - (3 if tunnel and row < 3 and absf(x) < bay else 0)
			var center := x + signf(x) * (seats - seats_here) * spacing * 0.5
			var seat_pos := basis * Vector3(center, y + 0.03, z)
			var palette := palettes[0 if seat_pos.x < 0 else 1]
			_box(seat_pos, Vector3(spacing * seats_here, 0.06, run * 0.9), color, basis)
			_box(basis * Vector3(center, y + 0.26, z - 0.33), Vector3(spacing * seats_here, 0.44, 0.09), color, basis)
			rows.append({"start": basis * Vector3(center - spacing * (seats_here - 1) * 0.5, y + 0.06, z),
				"direction": basis.x, "facing": basis.z, "count": seats_here, "spacing": spacing, "colors": palette})
			if section > 0:
				_box(basis * Vector3(x - bay * 0.5, y + 0.012, z), Vector3(aisle - 0.1, 0.024, run), STEEL, basis)
				_box(basis * Vector3(x - bay * 0.5, y - rise * 0.25, z + run * 0.72), Vector3(aisle - 0.1, rise * 0.5, run * 0.46), YELLOW, basis)
	var rail_y := base + 0.52
	_box(basis * Vector3(0, rail_y, -front + 0.55), Vector3(span * 2, 0.052, 0.052), STEEL, basis)
	for i in sections * 4 + 1:
		_box(basis * Vector3(-span + bay * i * 0.25, base + 0.15, -front + 0.55), Vector3(0.052, 0.74, 0.052), STEEL, basis)
	for i in sections:
		var x := -span + (i + 0.5) * bay
		var flag_pos := basis * Vector3(x, base - 0.02, -front + 0.62)
		var palette := palettes[0 if flag_pos.x < 0 else 1]
		var flag_width := bay * 0.61
		_box(flag_pos, Vector3(flag_width, 1.0, 0.055), palette[0], basis)
		for level: float in [-0.33, 0.33]:
			_box(basis * Vector3(x, base + level, -front + 0.66), Vector3(flag_width, 0.13, 0.045), palette[3], basis)

func _boards(basis: Basis, span: float, distance: float, count: int) -> void:
	var size := 2.0 * span / count
	var venue := "GERMINARE" if _pitch.small else "ARENA BARUERI"
	for i in count:
		var x := -span + (i + 0.5) * size
		_box(basis * Vector3(x, 0.47, -distance), Vector3(size - 0.035, 0.94, 0.22), NAVY if i % 2 else BLUE, basis)
		_label(basis, Vector3(x + 0.32, 0.48, -distance + 0.13), venue if i % 2 else "TRS   26", 0.44 if i % 2 else 0.58)
		for stripe in 3:
			var mark := Vector3(x - size * 0.46 + stripe * 0.24, 0.48, -distance + 0.13)
			_box(basis * mark, Vector3(0.12, 0.8, 0.025), WHITE if stripe == 0 else YELLOW, basis * Basis(Vector3.BACK, -0.28))

func _label(basis: Basis, center: Vector3, text: String, height: float) -> void:
	if not _labels.has(text):
		var label := TextMesh.new()
		label.font = ThemeDB.fallback_font
		label.font_size = 48
		label.text = text
		label.depth = 0.0
		_labels[text] = label
	var letters: TextMesh = _labels[text]
	var bounds := letters.get_aabb()
	var scale := height / bounds.size.y
	_signs.append_from(letters, 0, Transform3D(basis.scaled(Vector3.ONE * scale), basis * (center - bounds.get_center() * scale)))

func _roof(side: float) -> void:
	_box(Vector3(0, 22.5, side * 65.5), Vector3(140, 0.5, 13), BLUE)
	_box(Vector3(0, 22.8, side * 65.5), Vector3(140, 0.15, 13.2), STEEL)
	_box(Vector3(0, 23.4, side * 59.1), Vector3(140, 1.2, 0.4), YELLOW)
	for i in 9:
		var x := -66.0 + i * 16.5
		var back := Vector3(x, 22.2, side * 71.5)
		var ridge := Vector3(x, 25.5, side * 65.5)
		var lip := Vector3(x, 22.2, side * 59.2)
		_beam(Vector3(x, 0, side * 71), back, 0.6, STEEL)
		_beam(lip, back, 0.35, STEEL)
		_beam(lip, ridge, 0.27, STEEL)
		_beam(ridge, back, 0.27, STEEL)
		_beam(Vector3(x, 18.5, side * 71.5), Vector3(x, 22.2, side * 64), 0.22, STEEL)

func _corner(sx: float, sz: float, span: float, end_span: float) -> void:
	var small: bool = _pitch.small
	var basis := Basis.looking_at(Vector3(sx, 0, sz))
	for row in (5 if small else 12):
		var height := 1.24 + row * 0.62
		var center := Vector3(sx * (span + 0.85 + row * 0.67), height * 0.5, sz * (end_span + 0.85 + row * 0.67))
		_box(center, Vector3((2.3 if small else 3.2) + row * 1.25, height, 0.95), YELLOW if row % 5 == 3 else BLUE, basis)
	if not small:
		var corner := Vector3(sx * 80, 0, sz * 60)
		_box(corner + Vector3.UP * 13, Vector3(6, 26, 6), BLUE)
		_box(corner + Vector3.UP * 26.2, Vector3(7.4, 0.5, 7.4), STEEL)
		for level in 4:
			_box(corner + Vector3(0, 6 + level * 5.5, -sz * 3.05), Vector3(5, 0.4, 0.15), YELLOW)
	var tower := Node3D.new()
	tower.position = Vector3(sx * (30.0 if small else 70.0), 0, sz * (23.0 if small else 50.0))
	tower.name = "FloodlightTower_%d_%d" % [int(tower.position.x), int(tower.position.z)]
	tower.scale = Vector3.ONE * (0.46 if small else 1.0)
	_field.add_child(tower)
	tower.add_child(TOWER.instantiate())

func _benches() -> void:
	var z: float = -_pitch.W - (3.62 if _pitch.small else 5.0)
	var span := 5.0 if _pitch.small else 9.0
	for side: float in [-1, 1]:
		var x := side * (span * 0.5 + 5.0)
		_box(Vector3(x, 1.0, z - 0.55), Vector3(span, 2, 0.1), NAVY)
		_box(Vector3(x, 2.0, z), Vector3(span + 0.24, 0.12, 1.55), SKY_BLUE)
		for edge: float in [-0.5, 0.5]:
			_box(Vector3(x + edge * span, 1, z), Vector3(0.12, 2, 1.23), BLUE)
		for seat in int(span):
			var seat_x := x - span * 0.5 + seat + 0.5
			_box(Vector3(seat_x, 0.46, z), Vector3(0.82, 0.15, 0.58), Color("#c74b3b"))
			_box(Vector3(seat_x, 0.75, z - 0.25), Vector3(0.82, 0.63, 0.12), Color("#c74b3b"))
			_box(Vector3(seat_x, 0.2, z), Vector3(0.15, 0.4, 0.15), STEEL)
	_box(Vector3(0, 1.32, z - 0.83), Vector3(5.7, 2.64, 0.3), Color("#071321"))
	_box(Vector3(0, 2.88, z - 0.4), Vector3(6, 0.58, 1.45), NAVY)
	_box(Vector3(0, 3.23, z - 0.4), Vector3(6, 0.12, 1.45), YELLOW)
	_label(Basis.IDENTITY, Vector3(0, 2.88, z + 0.35), "GERMINARE" if _pitch.small else "ARENA BARUERI", 0.35)
	for x: float in [-2.86, 2.86]:
		_box(Vector3(x, 1.3, z - 0.4), Vector3(0.24, 2.6, 1.45), BLUE)

func _beam(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	_box((a + b) * 0.5, Vector3(width, a.distance_to(b), width), color, Basis(Quaternion(Vector3.UP, a.direction_to(b))))

func _box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	_blocks.append(Transform3D(basis.scaled_local(size), center))
	_colors.append(color.srgb_to_linear())

func _build_blocks() -> void:
	var blocks := MultiMesh.new()
	blocks.transform_format = MultiMesh.TRANSFORM_3D
	blocks.use_colors = true
	blocks.mesh = BoxMesh.new()
	blocks.instance_count = _blocks.size()
	for i in _blocks.size():
		blocks.set_instance_transform(i, _blocks[i])
		blocks.set_instance_color(i, _colors[i])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.91
	var batch := MultiMeshInstance3D.new()
	batch.name = "Architecture"
	batch.multimesh = blocks
	batch.material_override = material
	_field.add_child(batch)
	_blocks.clear()
	_colors.clear()

func _mesh(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	_field.add_child(instance)
	return instance
