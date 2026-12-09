extends Node3D
class_name TRSMatchView

const HOME_ID := "br-flamengo"
const AWAY_ID := "br-corinthians"
const MATCH_MINUTES := 10.0
const ARENA_BLUE := Color("#215a92")
const ARENA_BLUE_LIGHT := Color("#2d6aa6")
const ARENA_YELLOW := Color("#f2bd3a")
const CONCRETE := Color("#9aa6ad")
const WHITE := Color(0.95, 0.97, 0.95)

var match_state: TRSMatch
var human_controller: Dictionary
var actor_nodes: Dictionary = {}
var actor_rigs: Dictionary = {}
var materials: Dictionary = {}
var visual_meshes: Dictionary = {}
var kit_textures: Dictionary = {}
var kit_materials: Dictionary = {}
var ball_node: Node3D
var camera: Camera3D
var animation_driver: TRSAnimation
var hud: Label
var _camera_ready := false
var camera_target := Vector3.ZERO

func _ready() -> void:
	var catalog: Dictionary = TRSData.new().load_catalog()
	var clubs: Array = catalog.get("clubs", [])
	var home := _club_by_id(clubs, HOME_ID)
	var away := _club_by_id(clubs, AWAY_ID)
	if home.is_empty() or away.is_empty():
		push_error("Native match launch clubs are missing from the pinned TRS catalog.")
		set_process(false)
		set_physics_process(false)
		return
	match_state = TRSMatch.new(home, away, {"minutes": MATCH_MINUTES, "mode": "pro"})
	animation_driver = TRSAnimation.new()
	human_controller = match_state.add_human({"id": "local-1", "side": "home"})
	_build_environment()
	_build_actors()
	_build_ball()
	_build_camera()
	_build_hud()
	_sync_actors(1.0)
	_sync_ball(1.0)
	_update_hud()

func _physics_process(_delta: float) -> void:
	if match_state == null or match_state.done:
		return
	match_state.set_command(human_controller["id"], _read_local_command())
	match_state.step()

func _process(_delta: float) -> void:
	if match_state == null:
		return
	var alpha := Engine.get_physics_interpolation_fraction()
	_sync_actors(alpha)
	_sync_ball(alpha)
	_update_camera(_delta)
	_update_hud()

func _read_local_command() -> Dictionary:
	var screen_x := Input.get_axis("move_left", "move_right")
	var screen_y := Input.get_axis("move_up", "move_down")
	var eye := camera.global_position
	var target: Vector3 = eye + camera.global_transform.basis.z * -1.0
	var forward_x := target.x - eye.x
	var forward_z := target.z - eye.z
	var forward_length := Vector2(forward_x, forward_z).length()
	if forward_length > 0.0001:
		forward_x /= forward_length
		forward_z /= forward_length
	else:
		forward_x = 0.0
		forward_z = -1.0
	var right_x := -forward_z
	var right_z := forward_x
	var world_x := right_x * screen_x - forward_x * screen_y
	var world_z := right_z * screen_x - forward_z * screen_y
	var pass_pressed := Input.is_action_pressed("pass")
	var tackle_pressed := Input.is_action_pressed("tackle")
	return {
		"mx": world_x, "mz": world_z,
		"sprint": Input.is_action_pressed("sprint"),
		"pass": pass_pressed, "shoot": Input.is_action_pressed("shoot"),
		"cross": Input.is_action_pressed("cross"), "through": Input.is_action_pressed("through"),
		"tackle": tackle_pressed, "press": pass_pressed or tackle_pressed,
		"switch": Input.is_action_pressed("switch_player"),
		"skill": Input.is_action_pressed("skill"), "support": Input.is_action_pressed("support"),
		"shield": tackle_pressed, "gkRush": Input.is_action_pressed("through"),
		"pause": Input.is_action_pressed("pause"), "rs": null
	}

func _club_by_id(clubs: Array, identifier: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == identifier:
			return club
	return {}

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.05, 0.09, 0.13)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.36, 0.42, 0.48)
	environment.ambient_light_energy = 0.75
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "ArenaSun"
	sun.light_color = Color(0.78, 0.86, 1.0)
	sun.light_energy = 1.04
	sun.shadow_enabled = true
	add_child(sun)
	sun.look_at(Vector3(0.42, -0.82, -0.38), Vector3.UP)
	var field := Node3D.new()
	field.name = "Field"
	add_child(field)
	_build_pitch(field)
	_build_arena(field)

func _build_pitch(field: Node3D) -> void:
	_add_box(field, "Ground", Vector3(0, -0.31, 0), Vector3(220, 0.6, 180), Color("#132a2f"))
	_add_box(field, "OuterGrass", Vector3(0, -0.015, 0), Vector3(122, 0.03, 82), Color("#2a6a42"))
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x_index in range(12):
		for z_index in range(8):
			var x0 := -58.0 + x_index * 116.0 / 12.0
			var x1 := x0 + 116.0 / 12.0
			var z0 := -38.0 + z_index * 76.0 / 8.0
			var z1 := z0 + 76.0 / 8.0
			_add_quad(grass, [Vector3(x0, 0.0, z0), Vector3(x0, 0.0, z1), Vector3(x1, 0.0, z1), Vector3(x1, 0.0, z0)], Color(0.2, 0.5, 0.27))
	_add_surface(field, "PlayingSurface", grass, true)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_line(lines, Vector2(-54, -34), Vector2(54, -34))
	_add_line(lines, Vector2(54, -34), Vector2(54, 34))
	_add_line(lines, Vector2(54, 34), Vector2(-54, 34))
	_add_line(lines, Vector2(-54, 34), Vector2(-54, -34))
	_add_line(lines, Vector2(0, -34), Vector2(0, 34))
	_add_arc(lines, Vector2.ZERO, 9.15, 0.0, TAU, 64)
	_add_arc(lines, Vector2.ZERO, 0.18, 0.0, TAU, 12)
	for side in [-1.0, 1.0]:
		var goal_x: float = side * 54.0
		_add_line(lines, Vector2(goal_x, -20.16), Vector2(goal_x - side * 16.5, -20.16))
		_add_line(lines, Vector2(goal_x - side * 16.5, -20.16), Vector2(goal_x - side * 16.5, 20.16))
		_add_line(lines, Vector2(goal_x - side * 16.5, 20.16), Vector2(goal_x, 20.16))
		_add_line(lines, Vector2(goal_x, -9.16), Vector2(goal_x - side * 5.5, -9.16))
		_add_line(lines, Vector2(goal_x - side * 5.5, -9.16), Vector2(goal_x - side * 5.5, 9.16))
		_add_line(lines, Vector2(goal_x - side * 5.5, 9.16), Vector2(goal_x, 9.16))
		_add_arc(lines, Vector2(goal_x - side * 11.0, 0.0), 0.16, 0.0, TAU, 10)
		var arc_angle := acos(5.5 / 9.15)
		_add_arc(lines, Vector2(goal_x - side * 11.0, 0.0), 9.15, PI - arc_angle if side > 0.0 else -arc_angle, PI + arc_angle if side > 0.0 else arc_angle, 24)
		for corner_z in [-34.0, 34.0]:
			_add_arc(lines, Vector2(goal_x, corner_z), 1.0, _corner_start(side, corner_z), _corner_end(side, corner_z), 10)
	_add_surface(field, "FieldMarkings", lines, true)
	_build_goals(field)

func _corner_start(side: float, corner_z: float) -> float:
	if side > 0.0:
		return PI if corner_z > 0.0 else PI * 0.5
	return -PI * 0.5 if corner_z > 0.0 else 0.0

func _corner_end(side: float, corner_z: float) -> float:
	if side > 0.0:
		return PI * 1.5 if corner_z > 0.0 else PI
	return 0.0 if corner_z > 0.0 else PI * 0.5

func _add_arc(surface: SurfaceTool, center: Vector2, radius: float, start: float, end: float, segments: int) -> void:
	for index in range(segments):
		var a := start + (end - start) * index / segments
		var b := start + (end - start) * (index + 1) / segments
		_add_line(surface, center + Vector2(cos(a), sin(a)) * radius, center + Vector2(cos(b), sin(b)) * radius)

func _add_line(surface: SurfaceTool, a: Vector2, b: Vector2, width := 0.12) -> void:
	var direction := b - a
	var normal := Vector2(-direction.y, direction.x).normalized() * width * 0.5
	_add_quad(surface, [Vector3(a.x + normal.x, 0.012, a.y + normal.y), Vector3(b.x + normal.x, 0.012, b.y + normal.y), Vector3(b.x - normal.x, 0.012, b.y - normal.y), Vector3(a.x - normal.x, 0.012, a.y - normal.y)], WHITE)

func _add_quad(surface: SurfaceTool, points: Array[Vector3], color: Color) -> void:
	for index in [0, 1, 2, 0, 2, 3]:
		surface.set_color(color)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(points[index])

func _add_surface(parent: Node3D, node_name: String, surface: SurfaceTool, vertex_color: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = vertex_color
	material.albedo_color = Color.WHITE
	material.roughness = 0.95
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)

func _build_goals(field: Node3D) -> void:
	for side in [-1.0, 1.0]:
		var goal_x: float = side * 54.0
		var back_x: float = goal_x + side * 2.2
		for z: float in [-3.66, 3.66]:
			_add_bar(field, Vector3(goal_x, 0.0, z), Vector3(goal_x, 2.44, z), 0.06, WHITE)
			_add_bar(field, Vector3(goal_x, 2.44, z), Vector3(back_x, 2.0, z), 0.025, Color("#c9d4d8"))
			_add_bar(field, Vector3(back_x, 0.0, z), Vector3(back_x, 2.0, z), 0.025, Color("#c9d4d8"))
		_add_bar(field, Vector3(goal_x, 2.44, -3.72), Vector3(goal_x, 2.44, 3.72), 0.06, WHITE)
		_add_bar(field, Vector3(back_x, 2.0, -3.66), Vector3(back_x, 2.0, 3.66), 0.025, Color("#c9d4d8"))
		for line_index in range(27):
			var z := lerpf(-3.66, 3.66, float(line_index) / 26.0)
			_add_bar(field, Vector3(back_x, 0.0, z), Vector3(back_x, 2.0, z), 0.009, WHITE)
			var y := 2.44 - 0.44 * absf(z) / 3.66
			_add_bar(field, Vector3(goal_x, y, z), Vector3(back_x, 2.0, z), 0.009, WHITE)
		for z: float in [-3.66, 3.66]:
			for index in range(8):
				var y0 := 2.44 * index / 8.0
				var y1 := 2.44 * (index + 1) / 8.0
				var depth0: float = (y0 / 2.44) * 2.2 * side
				var depth1: float = (y1 / 2.44) * 2.2 * side
				_add_bar(field, Vector3(goal_x + depth0, y0, z), Vector3(goal_x + depth1, y1, z), 0.009, WHITE)
		for corner_z in [-34.0, 34.0]:
			_add_bar(field, Vector3(goal_x, 0.0, corner_z), Vector3(goal_x, 1.55, corner_z), 0.025, WHITE)

func _build_arena(field: Node3D) -> void:
	for side in [-1.0, 1.0]:
		for row in range(14):
			var y := 0.9 + row * 0.62
			var z: float = side * (40.2 + row * 0.95)
			var color := ARENA_YELLOW if row % 6 == 5 else ARENA_BLUE if row % 2 == 1 else ARENA_BLUE_LIGHT
			_add_box(field, "LowerStand", Vector3(0, y, z), Vector3(118, 0.62, 0.95), color * 0.92)
			_add_box(field, "SeatRow", Vector3(0, y + 0.33, z - side * 0.285), Vector3(118, 0.05, 0.209), color.lightened(0.18))
		_add_box(field, "LowerConcourse", Vector3(0, 9.7, side * 55.2), Vector3(120, 0.6, 3.2), CONCRETE)
		for row in range(12):
			var y := 11.0 + row * 0.72
			var z: float = side * (57.5 + row * 1.05)
			var color := ARENA_YELLOW if row % 6 == 5 else ARENA_BLUE if row % 2 == 1 else ARENA_BLUE_LIGHT
			_add_box(field, "UpperStand", Vector3(0, y, z), Vector3(124, 0.72, 1.05), color * 0.92)
		for row in range(13):
			var x: float = side * (61.5 + row * 0.95)
			var color := ARENA_YELLOW if row % 6 == 5 else ARENA_BLUE if row % 2 == 1 else ARENA_BLUE_LIGHT
			_add_box(field, "EndStand", Vector3(x, 0.9 + row * 0.62, 0), Vector3(0.95, 0.62, 76), color * 0.92)
		_add_box(field, "ArenaRoof", Vector3(0, 22.5, side * 65.5), Vector3(140, 0.5, 13), Color("#24527e"))
		_add_box(field, "RoofTrim", Vector3(0, 22.8, side * 65.5), Vector3(140, 0.15, 13.2), Color("#a8c2d2"))
		_add_box(field, "RoofStripe", Vector3(0, 23.6, side * 59.1), Vector3(140, 1.2, 0.4), ARENA_YELLOW)
		for beam_index in range(8):
			var x := -63.0 + beam_index * 18.0
			_add_bar(field, Vector3(x, 10, side * 71), Vector3(x, 22.4, side * 71.5), 0.35, CONCRETE)
			_add_bar(field, Vector3(x, 22.4, side * 59.2), Vector3(x, 22.4, side * 71.5), 0.22, CONCRETE)
			_add_bar(field, Vector3(x, 22.4, side * 59.2), Vector3(x, 25.5, side * 65.5), 0.18, CONCRETE)
			_add_bar(field, Vector3(x, 25.5, side * 65.5), Vector3(x, 22.4, side * 71.5), 0.18, CONCRETE)
	for sign_x in [-1.0, 1.0]:
		for sign_z in [-1.0, 1.0]:
			for row in range(10):
				_add_box(field, "ArenaCorner", Vector3(sign_x * (62 + row * 0.6), 1 + row * 0.62, sign_z * (43 + row * 0.6)), Vector3(5.5, 0.62, 5.5), ARENA_YELLOW if row % 5 == 4 else ARENA_BLUE)
	for side in [-1.0, 1.0]:
		_add_box(field, "TechnicalBench", Vector3(side * 10, 0.55, -39.4), Vector3(9, 1.1, 1.6), Color("#1b3647"))
		_add_box(field, "BenchRoof", Vector3(side * 10, 1.18, -39.6), Vector3(9.4, 0.12, 2.1), Color("#9fd0ff"))
		_add_box(field, "BenchSeat", Vector3(side * 10, 0.35, -39.1), Vector3(8.6, 0.5, 0.6), Color("#c74b3b"))
	_add_box(field, "Tunnel", Vector3(0, 1.2, -41.5), Vector3(6, 2.4, 4), Color("#162a35"))
	_add_box(field, "TunnelSign", Vector3(0, 2.5, -40.6), Vector3(6.6, 0.3, 2.4), ARENA_YELLOW)
	for x in [-80.0, 80.0]:
		for z in [-60.0, 60.0]:
			_add_box(field, "CornerTower", Vector3(x, 13, z), Vector3(6, 26, 6), ARENA_BLUE)
			_add_box(field, "TowerCap", Vector3(x, 26.2, z), Vector3(7.4, 0.5, 7.4), Color("#bed8e9"))
			for level in range(4):
				_add_box(field, "TowerStripe", Vector3(x, 6 + level * 5.5, z - signf(z) * 3.05), Vector3(5, 0.4, 0.15), ARENA_YELLOW)
	for x in [-70.0, 70.0]:
		for z in [-50.0, 50.0]:
			_add_bar(field, Vector3(x, 0, z), Vector3(x, 31, z), 0.5, CONCRETE)
			_add_box(field, "Floodlight", Vector3(x, 32, z), Vector3(7, 3, 0.6), Color("#11232b"))

func _add_box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	parent.add_child(instance)

func _add_bar(parent: Node3D, start: Vector3, finish: Vector3, radius: float, color: Color) -> void:
	var direction := finish - start
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	mesh.radial_segments = 8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = (start + finish) * 0.5
	instance.quaternion = Quaternion(Vector3.UP, direction.normalized())
	instance.material_override = _material(color)
	parent.add_child(instance)

func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.88
		materials[key] = material
	return materials[key]

func _source_kit_shorts_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var shorts_color: Color = _color(kit.get("shortsColor", kit.get("secondary", "#ffffff")), Color.WHITE)
	var detail_color: Color = _color(kit.get("shortsColor2", kit.get("primary", "#ffffff")), Color.WHITE)
	var pattern: String = str(kit.get("shortsPattern", "side"))
	var color: Color = shorts_color
	match pattern:
		"side":
			if x < 10 or x >= 118 and x < 138 or x >= 246:
				color = detail_color
		"stripe":
			if x >= 58 and x < 70 or x >= 186 and x < 198:
				color = detail_color
		"hoop":
			if y >= 106 and y < 120:
				color = detail_color
		"split":
			if x >= 64 and x < 128 or x >= 192 and x < 256:
				color = detail_color
	if y < 7:
		color = color.lerp(Color.BLACK, 0.2)
	return color

func _source_kit_socks_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var socks_color: Color = _color(kit.get("socksColor", kit.get("primary", "#ffffff")), Color.WHITE)
	var detail_color: Color = _color(kit.get("socksColor2", kit.get("secondary", "#ffffff")), Color.WHITE)
	var pattern: String = str(kit.get("socksPattern", "top"))
	var color: Color = socks_color
	match pattern:
		"top":
			if y < 18:
				color = detail_color
		"hoops":
			if y % 20 < 10:
				color = detail_color
		"band":
			if y >= 28 and y < 45:
				color = detail_color
		"split":
			if x >= 128:
				color = detail_color
	if y % 4 == 0:
		color = color.lerp(Color.WHITE, 0.1)
	return color

func _source_kit_texture(kit: Dictionary) -> ImageTexture:
	var cache_key: String = JSON.stringify(kit, "", true)
	if kit_textures.has(cache_key):
		return kit_textures[cache_key]
	var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for panel in 2:
		for y in 320:
			for x in 256:
				image.set_pixel(panel * 256 + x, y, _source_kit_pixel(kit, x, y, panel == 1))
	for y in 96:
		for x in 128:
			var sleeve_pixel: Color = _source_kit_sleeve_pixel(kit, x, y)
			image.set_pixel(x, 320 + y, sleeve_pixel)
			image.set_pixel(x + 128, 320 + y, sleeve_pixel)
	for y in 128:
		for x in 256:
			image.set_pixel(256 + x, 320 + y, _source_kit_shorts_pixel(kit, x, y))
	for y in 96:
		for x in 256:
			image.set_pixel(x, 416 + y, _source_kit_socks_pixel(kit, x, y))
	var texture := ImageTexture.create_from_image(image)
	kit_textures[cache_key] = texture
	return texture

func _source_kit_material(kit: Dictionary) -> StandardMaterial3D:
	var cache_key: String = JSON.stringify(kit, "", true)
	if kit_materials.has(cache_key):
		return kit_materials[cache_key]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.albedo_texture = _source_kit_texture(kit)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.88
	kit_materials[cache_key] = material
	return material

func _source_kit_pattern_color(pattern: String, primary: Color, secondary: Color, accent: Color, size: float, px: float, py: float, width: float, height: float, mirror: bool) -> Color:
	var color: Color = primary
	match pattern:
		"stripes":
			if fposmod(px + size - (size * 0.5 if mirror else 0.0), size * 2.0) < size:
				color = secondary
		"pinstripes":
			if fposmod(px, size * 1.3) < maxf(1.5, size * 0.14):
				color = secondary
		"hoops":
			if fposmod(py, size * 2.0) >= size * 0.5 and fposmod(py, size * 2.0) < size * 1.5:
				color = secondary
		"diagonal":
			var diagonal_x: float = cos(0.55) * px - sin(0.55) * py
			var diagonal_y: float = sin(0.55) * px + cos(0.55) * py
			if diagonal_y >= -height and diagonal_y <= height * 2.0 and fposmod(diagonal_x + height * 2.0, size * 2.2) < size:
				color = secondary
		"sash":
			var angle: float = 0.62 if mirror else -0.62
			var sash_y: float = -sin(angle) * (px - width * 0.5) + cos(angle) * (py - height * 0.45)
			if absf(sash_y) < size * 1.4:
				color = secondary
		"band":
			if py >= height * 0.36 and py < height * 0.36 + size * 2.6:
				color = secondary
				if absf(py - height * 0.36) <= 3.0 or absf(py - (height * 0.36 + size * 2.6)) <= 3.0:
					color = accent
		"gradient":
			color = primary.lerp(secondary, py / height)
		"half":
			if (px >= width * 0.5) != mirror:
				color = secondary
		"thirds":
			if px >= width / 3.0 and px < width * 2.0 / 3.0:
				color = secondary
			elif (mirror and px < width / 3.0) or (not mirror and px >= width * 2.0 / 3.0):
				color = accent
		"quarters":
			if (mirror and px < width * 0.5 and py < height * 0.5) or (mirror and px >= width * 0.5 and py >= height * 0.5) or (not mirror and px >= width * 0.5 and py < height * 0.5) or (not mirror and px < width * 0.5 and py >= height * 0.5):
				color = secondary
		"checker":
			var cell: float = size * 1.6
			if (int(floor(px / cell)) + int(floor(py / cell))) % 2 == 1:
				color = secondary
		"chevron":
			var top: float = height * 0.15 + (px / width if px < width * 0.5 else (width - px) / width) * height * 0.27
			if py >= top and py < top + size * 1.8:
				color = secondary
		"diamonds":
			var cell: float = size * 2.0
			var row: int = int(floor(py / cell))
			var center_y: float = (float(row) + 0.5) * cell
			var offset_x: float = cell * 0.5 if row % 2 == 1 else 0.0
			var center_x: float = roundf((px - offset_x) / cell) * cell + offset_x
			if absf(px - center_x) / (cell * 0.3) + absf(py - center_y) / (cell * 0.35) <= 1.0:
				color = secondary
		"triangles":
			var cell: float = size * 2.0
			var local_x: float = fposmod(px, cell)
			var local_y: float = fposmod(py, cell)
			var edge_y: float = cell - absf(local_x - cell * 0.5) * 2.0
			if local_y >= edge_y:
				color = secondary
		"waves":
			var wave_row: float = roundf((py + size) / (size * 2.2))
			var wave_y: float = wave_row * size * 2.2 - size + sin(px / width * PI * 3.0) * size * 0.6
			if absf(py - wave_y) <= size * 0.35:
				color = secondary
	return color

func _source_kit_sleeve_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var primary: Color = _color(kit.get("primary", "#ffffff"), Color.WHITE)
	var secondary: Color = _color(kit.get("secondary", "#ffffff"), Color.WHITE)
	var accent: Color = _color(kit.get("accent", "#ffffff"), Color.WHITE)
	var pattern: String = str(kit.get("pattern", "plain"))
	var sleeve_color: String = str(kit.get("sleeveColor", "main"))
	var color: Color = secondary if sleeve_color == "secondary" else accent if sleeve_color == "accent" else primary
	if sleeve_color == "main" and pattern != "plain":
		var size_value: float = float(kit.get("patternSize", 15.0))
		var size: float = clampf(size_value if size_value else 15.0, 4.0, 40.0)
		var pattern_pixel: Color = _source_kit_pattern_color(pattern, primary, secondary, accent, size, float(x) + 0.5, float(y) + 0.5, 128.0, 96.0 * 2.4, false)
		if y % 3 == 0:
			pattern_pixel = pattern_pixel.lerp(Color.WHITE, 0.06)
		color = color.lerp(pattern_pixel, 0.85)
	var py: float = float(y) + 0.5
	var sleeve_detail: String = str(kit.get("sleeveDetail", "none"))
	if sleeve_detail == "stripe" and (py >= 96.0 * 0.62 and py < 96.0 * 0.62 + 6.0 or py >= 96.0 * 0.74 and py < 96.0 * 0.74 + 6.0):
		color = accent
	elif sleeve_detail == "band" and py >= 96.0 * 0.55 and py < 96.0 * 0.73:
		color = accent
	elif sleeve_detail == "tip" and py >= 96.0 * 0.8:
		color = secondary
	if kit.get("cuffs", true) and y >= 87:
		color = accent
	return color

func _source_kit_pixel(kit: Dictionary, x: int, y: int, mirror: bool) -> Color:
	var width := 256.0
	var height := 320.0
	var px := float(x) + 0.5
	var py := float(y) + 0.5
	var primary: Color = _color(kit.get("primary", "#ffffff"), Color.WHITE)
	var secondary: Color = _color(kit.get("secondary", "#ffffff"), Color.WHITE)
	var accent: Color = _color(kit.get("accent", "#ffffff"), Color.WHITE)
	var pattern: String = str(kit.get("pattern", "plain"))
	var size_value: float = float(kit.get("patternSize", 15.0))
	var size: float = clampf(size_value if size_value else 15.0, 4.0, 40.0)
	var color: Color = _source_kit_pattern_color(pattern, primary, secondary, accent, size, px, py, width, height, mirror)
	var sides: String = str(kit.get("sides", "none"))
	if sides == "panel" and (px < 22.0 or px >= width - 22.0):
		color = secondary
	elif sides == "stripe" and ((px >= 10.0 and px < 17.0) or (px >= width - 17.0 and px < width - 10.0)):
		color = accent
	var shoulders: String = str(kit.get("shoulders", "none"))
	if shoulders == "stripes":
		for stripe in 3:
			if py >= 8.0 + stripe * 9.0 and py < 12.0 + stripe * 9.0 and (px < width * 0.28 or px >= width * 0.72):
				color = accent
	elif shoulders == "panel" and py < 34.0:
		color = secondary
	elif shoulders == "yoke":
		var yoke_edge: float = 26.0 + (1.0 - absf(px - width * 0.5) / (width * 0.5)) * 26.0
		if py < yoke_edge:
			color = secondary
	if mirror and py < 8.0 and px >= width * 0.5 - 46.0 and px < width * 0.5 + 46.0:
		color = accent
	elif not mirror:
		color = _source_kit_collar_pixel(str(kit.get("collar", "round")), px, py, width * 0.5, color, accent)
	if kit.get("stitch", true) and ((absf(px - 4.0) <= 0.5 or absf(px - (width - 4.0)) <= 0.5 or absf(py - (height - 8.0)) <= 0.5) and int(py) % 6 < 3):
		color = color.lerp(Color.BLACK, 0.18)
	if int(py) % 3 == 0:
		color = color.lerp(Color.WHITE, 0.06)
	if py >= height - 5.0:
		color = accent
	return color

func _source_kit_collar_pixel(collar: String, x: float, y: float, center: float, color: Color, accent: Color) -> Color:
	if collar == "polo" and x >= center - 44.0 and x < center + 44.0 and y < 12.0:
		return accent
	if collar == "polo" and absf(x - center) < 5.0 and y >= 10.0 and y < 48.0:
		return accent
	if collar == "henley" and absf(x - center) < 4.0 and y >= 16.0 and y < 46.0:
		return accent
	if collar == "henley" and absf((x - center) / 42.0) < 1.0 and y < 18.0:
		var ellipse: float = sqrt(pow((x - center) / 42.0, 2.0) + pow(y / 18.0, 2.0))
		if absf(ellipse - 1.0) * 18.0 <= 3.5:
			return accent
	if collar == "wrap":
		if _source_kit_line_distance(Vector2(x, y), Vector2(center - 44.0, 0), Vector2(center + 8.0, 40.0)) <= 3.5 or _source_kit_line_distance(Vector2(x, y), Vector2(center + 44.0, 0), Vector2(center - 8.0, 40.0)) <= 3.5:
			return accent
	if collar == "v":
		if _source_kit_line_distance(Vector2(x, y), Vector2(center - 40.0, 0), Vector2(center, 44.0)) <= 3.5 or _source_kit_line_distance(Vector2(x, y), Vector2(center, 44.0), Vector2(center + 40.0, 0)) <= 3.5:
			return accent
	if collar == "crew" or collar == "henley":
		var rx: float = 52.0 if collar == "crew" else 42.0
		var ry: float = 22.0 if collar == "crew" else 18.0
		var ellipse: float = sqrt(pow((x - center) / rx, 2.0) + pow(y / ry, 2.0))
		if y >= 0.0 and absf(ellipse - 1.0) * ry <= (5.0 if collar == "crew" else 3.5):
			return accent
	if collar == "henley":
		for button in 3:
			if Vector2(x - center, y - (22.0 + button * 9.0)).length() <= 2.0:
				return Color.WHITE
	if collar == "polo":
		for button in 2:
			if Vector2(x - center, y - (20.0 + button * 13.0)).length() <= 2.4:
				return Color("#a6a6a6")
	if collar == "round":
		var round_ellipse: float = sqrt(pow((x - center) / 44.0, 2.0) + pow(y / 20.0, 2.0))
		if y >= 0.0 and absf(round_ellipse - 1.0) * 20.0 <= 3.5:
			return accent
	return color

func _source_kit_line_distance(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var line := finish - start
	var projection: float = clampf((point - start).dot(line) / line.length_squared(), 0.0, 1.0)
	return point.distance_to(start + line * projection)

func _add_mesh_material(parent: Node3D, node_name: String, mesh: Mesh, position: Vector3, scale: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.scale = scale
	instance.material_override = material
	parent.add_child(instance)

func _build_actors() -> void:
	var actors := match_state.all_players()
	actors.append(match_state.ref)
	actors.append_array(match_state.ars)
	var actor_root := Node3D.new()
	actor_root.name = "Actors"
	add_child(actor_root)
	for actor: Dictionary in actors:
		var visual := _create_actor_visual(actor)
		actor_root.add_child(visual)
		actor_nodes[actor["id"]] = visual

func _create_actor_visual(actor: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(actor["id"]).replace("-", "_")
	var model := Node3D.new()
	model.name = "ProceduralTRSCharacter"
	root.add_child(model)
	var pitch_root := Node3D.new()
	pitch_root.name = "PosePitch"
	model.add_child(pitch_root)
	var roll_root := Node3D.new()
	roll_root.name = "PoseRoll"
	pitch_root.add_child(roll_root)
	var appearance: Dictionary = actor.get("data", {}).get("appearance", {})
	if actor.get("official", false):
		appearance = {"height": 1.02, "headSize": 1.05, "bodyWidth": 1.0, "shoulders": 1.0, "torso": 1.0, "legLength": 1.0, "skin": "#c98c62", "hairColor": "#1d1d1d", "hairStyle": "short", "bootColor": "#111111"}
	var proportions := _proportions(appearance)
	model.position.y = proportions["hipY"]
	var shirt := Color("#1b2733")
	var shorts := Color("#18212b")
	var socks := Color("#f2f2f2")
	var trim := Color("#f2f2f2")
	var skin := _color(appearance.get("skin", "#dcb08c"), Color("#dcb08c"))
	var hair := _color(appearance.get("hairColor", "#30241e"), Color("#30241e"))
	var boot := _color(appearance.get("bootColor", "#14202b"), Color("#14202b"))
	var selected_kit: Dictionary = {}
	if not actor.get("official", false):
		var team: Dictionary = match_state.teams[actor["team"]]
		var club: Dictionary = team["club"]
		var kits: Dictionary = club.get("kits", {})
		var kit: Dictionary = kits.get("gk" if actor["gk"] else "home", kits.get("home", {}))
		if actor["team"] == 1:
			kit = kits.get("away", kit)
		selected_kit = kit
		shirt = _color(kit.get("primary", club.get("primary", "#ffffff")), Color.WHITE)
		shorts = _color(kit.get("shortsColor", kit.get("secondary", "#111111")), Color("#111111"))
		socks = _color(kit.get("socksColor", kit.get("primary", "#ffffff")), Color.WHITE)
		trim = _color(kit.get("accent", kit.get("secondary", "#ffffff")), Color.WHITE)
	if actor.get("official", false):
		shirt = Color("#202832")
		shorts = Color("#202832")
		socks = Color("#ece8d7")
		selected_kit = {"primary": shirt.to_html(false), "secondary": shorts.to_html(false), "accent": trim.to_html(false), "pattern": "plain", "patternSize": 15}
	var rig: Dictionary = _add_source_character_parts(roll_root, proportions, appearance, shirt, shorts, socks, trim, skin, hair, boot, selected_kit)
	rig["model"] = model
	rig["pitch"] = pitch_root
	rig["roll"] = roll_root
	rig["hip_y"] = float(proportions["hipY"])
	rig["height"] = float(proportions["H"])
	rig["seed"] = animation_driver.seed_for(str(actor["id"]))
	var pose: Array[float] = []
	pose.resize(TRSAnimation.JOINT_COUNT)
	rig["pose"] = pose
	var face_pose: Array[float] = []
	face_pose.resize(8)
	rig["face_pose"] = face_pose
	actor_rigs[actor["id"]] = rig
	return root

func _proportions(appearance: Dictionary) -> Dictionary:
	var height := clampf(float(appearance.get("height", 1.0)) if appearance.get("height", 1.0) else 1.0, 0.65, 1.6)
	var leg_factor := clampf(float(appearance.get("legLength", 1.0)) if appearance.get("legLength", 1.0) else 1.0, 0.55, 1.65)
	var body_width := clampf(float(appearance.get("bodyWidth", 1.0)) if appearance.get("bodyWidth", 1.0) else 1.0, 0.55, 2.0)
	var shoulders := clampf(float(appearance.get("shoulders", 1.0)) if appearance.get("shoulders", 1.0) else 1.0, 0.65, 1.8)
	var torso_factor := clampf(float(appearance.get("torso", 1.0)) if appearance.get("torso", 1.0) else 1.0, 0.7, 1.45)
	var shape: String = str(appearance.get("bodyShape", "normal"))
	var stub := 0.75 if shape == "sponge" else 1.0
	var upper_leg := 0.45 * height * leg_factor * stub
	var lower_leg := 0.43 * height * leg_factor * stub
	var foot_height := 0.075 * height
	var torso_height := 0.5 * height * torso_factor * (0.95 if shape == "round" else 1.0)
	var torso_width := 0.43 * sqrt(shoulders) * pow(body_width, 0.85) * (1.08 if shape == "strong" else 0.88 if shape == "slim" else 1.4 if shape == "sponge" else 1.25 if shape == "star" else 1.0)
	var torso_depth := 0.5 * pow(body_width, 0.75) * (1.25 if shape == "round" else 0.8 if shape == "sponge" else 1.0)
	var head_radius := 0.118 * clampf(float(appearance.get("headSize", 1.1)) if appearance.get("headSize", 1.1) else 1.1, 0.65, 2.3) * (0.55 + 0.45 * height)
	var head_width := clampf(float(appearance.get("headWidth", 1.0)) if appearance.get("headWidth", 1.0) else 1.0, 0.7, 1.6)
	var neck := 0.085 * height
	var upper_arm := 0.29 * height * clampf(float(appearance.get("armLength", 1.0)) if appearance.get("armLength", 1.0) else 1.0, 0.6, 1.65)
	var forearm := 0.26 * height * clampf(float(appearance.get("armLength", 1.0)) if appearance.get("armLength", 1.0) else 1.0, 0.6, 1.65)
	var leg_thick := clampf(float(appearance.get("legThick", 1.0)) if appearance.get("legThick", 1.0) else 1.0, 0.6, 1.8)
	return {"H": height, "shape": shape, "TL": upper_leg, "SL": lower_leg, "FH": foot_height, "hipY": upper_leg + lower_leg + foot_height, "torso": torso_height, "TW": torso_width, "TD": torso_depth, "R": head_radius, "hw": head_width, "neck": neck, "UA": upper_arm, "FA": forearm, "rUA": 0.052 * sqrt(body_width), "rFA": 0.044 * pow(body_width, 0.35), "rT": 0.082 * leg_thick * pow(body_width, 0.45), "rS": 0.058 * leg_thick, "foot": 0.27 * clampf(float(appearance.get("feet", 1.0)) if appearance.get("feet", 1.0) else 1.0, 0.6, 1.9), "hipW": 0.1 * pow(body_width, 0.8) * (1.6 if shape == "sponge" else 1.0)}

func _add_source_character_parts(model: Node3D, p: Dictionary, appearance: Dictionary, shirt: Color, shorts: Color, socks: Color, trim: Color, skin: Color, hair: Color, boot: Color, kit: Dictionary) -> Dictionary:
	var rig: Dictionary = {}
	var shape := str(p["shape"])
	var belly := clampf(float(appearance.get("belly", 0.0)), 0.0, 1.6)
	var chest := Node3D.new()
	chest.name = "Chest"
	chest.position = Vector3(0, 0.08, 0)
	model.add_child(chest)
	var kit_material: StandardMaterial3D = _source_kit_material(kit)
	_add_mesh_material(chest, "Torso", _torso_mesh(shape), Vector3.ZERO, Vector3.ONE, kit_material)
	_add_mesh_material(model, "Shorts", _shorts_mesh(), Vector3(0, -0.17, 0), Vector3(p["hipW"] * 3.7, 0.3, p["hipW"] * 2.9), kit_material)
	if belly > 0.0:
		_add_ellipsoid(chest, "Belly", Vector3(0, p["torso"] * 0.3, p["TD"] * 0.12 + belly * 0.035), Vector3(p["TW"] * 0.36 * (1.0 + belly * 0.25), p["torso"] * 0.28, p["TD"] * 0.2 + belly * 0.07), shirt)
	var neck_base: float = float(p["torso"]) * 0.96
	var neck := Node3D.new()
	neck.name = "NeckRoot"
	neck.position = Vector3(0, neck_base, 0)
	chest.add_child(neck)
	_add_cylinder(neck, "Neck", Vector3(0, p["neck"] * 0.5, 0), p["neck"] * 0.11, p["neck"], skin)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, p["neck"] + p["R"] * 0.92, 0.01)
	neck.add_child(head)
	_add_mesh(head, "HeadMesh", _head_mesh(str(appearance.get("headShape", "round"))), Vector3.ZERO, Vector3(p["R"] * p["hw"], p["R"], p["R"] * 0.98), skin)
	_add_source_hair_parts(head, p, appearance, hair, skin)
	rig["face_parts"] = _add_source_face_parts(head, p, appearance, skin, hair)
	_add_source_beard_parts(head, p, appearance, hair, skin)
	_add_ellipsoid(chest, "Collar", Vector3(0, p["torso"] * 0.94, 0), Vector3(p["TW"] * 0.28, 0.025, p["TD"] * 0.32), trim)
	rig["chest"] = chest
	rig["head"] = head
	var shoulder_y: float = p["torso"] * 0.86
	var limbs: Array[Dictionary] = []
	var limb_mesh: Mesh = _limb_mesh(0.74)
	for side in [-1.0, 1.0]:
		var is_left: bool = side > 0.0
		var side_name: String = "Left" if is_left else "Right"
		var shoulder := Node3D.new()
		shoulder.name = side_name + "Shoulder"
		shoulder.position = Vector3(side * p["TW"] * 0.47, shoulder_y, 0)
		chest.add_child(shoulder)
		var sleeve_uv_x: float = 0.0 if is_left else 128.0 / 512.0
		var sleeve_uv := Rect2(sleeve_uv_x, 320.0 / 512.0, 128.0 / 512.0, 96.0 / 512.0)
		_add_mesh_material(shoulder, "Sleeve", _limb_mesh(0.74, sleeve_uv), Vector3.ZERO, Vector3(p["rUA"] * 2.45, p["UA"] * 0.56, p["rUA"] * 2.45), kit_material)
		_add_mesh(shoulder, "UpperArm", limb_mesh, Vector3(0, -p["UA"] * 0.3, 0), Vector3(p["rUA"] * 2.0, p["UA"] * 0.72, p["rUA"] * 2.0), skin)
		var elbow := Node3D.new()
		elbow.name = side_name + "Elbow"
		elbow.position.y = -p["UA"]
		shoulder.add_child(elbow)
		_add_mesh(elbow, "Forearm", limb_mesh, Vector3(0, -p["FA"] * 0.3, 0), Vector3(p["rFA"] * 2.0, p["FA"] * 0.72, p["rFA"] * 2.0), skin)
		_add_ellipsoid(elbow, "Hand", Vector3(0, -p["FA"], 0), Vector3(0.095, 0.12, 0.06), skin)
		var hip := Node3D.new()
		hip.name = side_name + "Hip"
		hip.position = Vector3(side * p["hipW"] * 0.95, -0.02, 0)
		model.add_child(hip)
		_add_mesh(hip, "ShortsLeg", limb_mesh, Vector3.ZERO, Vector3(p["rT"] * 2.55, p["TL"] * 0.5, p["rT"] * 2.55), shorts)
		_add_mesh(hip, "Thigh", limb_mesh, Vector3(0, -p["TL"] * 0.25, 0), Vector3(p["rT"] * 2.0, p["TL"] * 0.8, p["rT"] * 2.0), skin)
		var knee := Node3D.new()
		knee.name = side_name + "Knee"
		knee.position = Vector3(0, -p["TL"], 0)
		hip.add_child(knee)
		_add_ellipsoid(knee, "KneeMesh", Vector3(0, 0, 0.01), Vector3(p["rT"] * 0.9, p["rT"] * 0.95, p["rT"] * 0.9), skin)
		_add_mesh(knee, "LowerLeg", limb_mesh, Vector3(0, 0.02, 0), Vector3(p["rS"] * 2.0, p["SL"] * 0.28, p["rS"] * 2.0), skin)
		_add_mesh_material(knee, "Shin", _limb_mesh(0.74, Rect2(0.0, 416.0 / 512.0, 256.0 / 512.0, 96.0 / 512.0)), Vector3(0, -p["SL"] * 0.15, 0), Vector3(p["rS"] * 2.25, p["SL"] * 0.86, p["rS"] * 2.1), kit_material)
		var ankle := Node3D.new()
		ankle.name = side_name + "Ankle"
		ankle.position.y = -p["SL"]
		knee.add_child(ankle)
		_add_ellipsoid(ankle, "Boot", Vector3(0, -p["FH"] * 0.55, p["foot"] * 0.25), Vector3(0.1, p["FH"] * 0.42, p["foot"] * 0.55), boot)
		limbs.append({
			"side": side,
			"shoulder_y": shoulder_y,
			"shoulder": shoulder,
			"elbow": elbow,
			"hip": hip,
			"knee": knee,
			"ankle": ankle,
			"shoulder_flex": TRSAnimation.LSF if is_left else TRSAnimation.RSF,
			"shoulder_abduct": TRSAnimation.LSA if is_left else TRSAnimation.RSA,
			"elbow_flex": TRSAnimation.LE if is_left else TRSAnimation.RE,
			"hip_flex": TRSAnimation.LHF if is_left else TRSAnimation.RHF,
			"hip_abduct": TRSAnimation.LHA if is_left else TRSAnimation.RHA,
			"knee_flex": TRSAnimation.LK if is_left else TRSAnimation.RK,
			"ankle_flex": TRSAnimation.LA if is_left else TRSAnimation.RA,
		})
	rig["limbs"] = limbs
	return rig

func _add_source_face_parts(head: Node3D, p: Dictionary, appearance: Dictionary, skin: Color, hair: Color) -> Dictionary:
	var radius: float = float(p["R"])
	var head_width: float = float(p["hw"])
	var head_shape: String = str(appearance.get("headShape", "round"))
	var eye_size: float = float(appearance.get("eyeSize", 1.0)) if appearance.get("eyeSize", 1.0) else 1.0
	var brow_scale: float = float(appearance.get("brows", 1.0)) if appearance.get("brows", 1.0) else 1.0
	var brow_color: Color = hair * 0.85
	var eye_color: Color = _color(appearance.get("eyeColor", "#245486"), Color("#245486"))
	var mouth_source: Color = _color(appearance.get("mouthColor", "#9a5048"), Color("#9a5048"))
	var lip_color: Color = mouth_source.lerp(skin, 0.5)
	var mouth_y: float = -radius * 0.44
	var mouth_z: float = _head_surface_depth(0.0, mouth_y, radius, head_width, head_shape) - radius * 0.035
	var eyes: Array[Dictionary] = []
	var brows: Array[Dictionary] = []
	var upper_lips: Array[MeshInstance3D] = []
	var lower_lips: Array[MeshInstance3D] = []
	for side in [1.0, -1.0]:
		var eye_x: float = side * radius * 0.36
		var eye_y: float = radius * 0.12
		var eye_z: float = _head_surface_depth(eye_x, eye_y, radius, head_width, head_shape)
		var eye_root := Node3D.new()
		eye_root.name = "EyeLeft" if side > 0.0 else "EyeRight"
		eye_root.position = Vector3(eye_x, eye_y, eye_z)
		head.add_child(eye_root)
		_add_ellipsoid(eye_root, "White", Vector3(0, 0, -radius * 0.05), Vector3(radius * 0.17 * eye_size, radius * 0.2 * eye_size, radius * 0.1), Color("#fafaf7"))
		_add_ellipsoid(eye_root, "Iris", Vector3(0, -radius * 0.01, radius * 0.025), Vector3(radius * 0.105 * eye_size, radius * 0.11 * eye_size, radius * 0.05), eye_color)
		_add_ellipsoid(eye_root, "Pupil", Vector3(side * radius * 0.004, -radius * 0.01, radius * 0.055), Vector3(radius * 0.055 * eye_size, radius * 0.058 * eye_size, radius * 0.025), Color("#0a0a0f"))
		_add_ellipsoid(eye_root, "Highlight", Vector3(-radius * 0.03, radius * 0.03, radius * 0.075), Vector3(radius * 0.025, radius * 0.025, radius * 0.01), Color("#ffffff"))
		_add_ellipsoid(eye_root, "UpperLid", Vector3.ZERO, Vector3(radius * 0.185 * eye_size, radius * 0.01, radius * 0.11), skin)
		eyes.append({
			"side": side,
			"eye_size": eye_size,
			"white": eye_root.get_node("White"),
			"iris": eye_root.get_node("Iris"),
			"pupil": eye_root.get_node("Pupil"),
			"highlight": eye_root.get_node("Highlight"),
			"lid": eye_root.get_node("UpperLid"),
		})
		var brow_y: float = radius * 0.37
		var brow_z: float = _head_surface_depth(eye_x, brow_y, radius, head_width, head_shape) + radius * 0.005
		var brow_root := Node3D.new()
		brow_root.name = "EyebrowLeft" if side > 0.0 else "EyebrowRight"
		brow_root.position = Vector3(eye_x, brow_y, brow_z)
		head.add_child(brow_root)
		_add_box(brow_root, "BrowMesh", Vector3.ZERO, Vector3(radius * 0.27, radius * 0.055 * brow_scale, radius * 0.06), brow_color)
		brows.append({"side": side, "root": brow_root})
		for lip_side in [side]:
			var upper := Vector3(lip_side * radius * 0.1, mouth_y + radius * 0.022, mouth_z + radius * 0.025)
			var lower := Vector3(lip_side * radius * 0.1, mouth_y - radius * 0.025, mouth_z + radius * 0.02)
			_add_ellipsoid(head, "UpperLipLeft" if lip_side > 0.0 else "UpperLipRight", upper, Vector3(radius * 0.13, radius * 0.024, radius * 0.04), lip_color)
			_add_ellipsoid(head, "LowerLipLeft" if lip_side > 0.0 else "LowerLipRight", lower, Vector3(radius * 0.12, radius * 0.028, radius * 0.04), lip_color)
			upper_lips.append(head.get_node("UpperLipLeft" if lip_side > 0.0 else "UpperLipRight") as MeshInstance3D)
			lower_lips.append(head.get_node("LowerLipLeft" if lip_side > 0.0 else "LowerLipRight") as MeshInstance3D)
	_add_ellipsoid(head, "Nose", Vector3(0, -radius * 0.06, _head_surface_depth(0.0, -radius * 0.06, radius, head_width, head_shape) + radius * 0.02), Vector3(radius * 0.1, radius * 0.15, radius * 0.13), skin.darkened(0.1))
	_add_ellipsoid(head, "Mouth", Vector3(0, mouth_y, mouth_z), Vector3(radius * 0.2, radius * 0.018, radius * 0.06), Color(0.25, 0.07, 0.07))
	_add_box(head, "MouthTeeth", Vector3(0, mouth_y + radius * 0.05, mouth_z + radius * 0.03), Vector3(radius * 0.26, radius * 0.06, radius * 0.02), Color(0.96, 0.95, 0.9))
	return {
		"radius": radius,
		"head_width": head_width,
		"head_shape": head_shape,
		"brow_y": radius * 0.37,
		"eyes": eyes,
		"brows": brows,
		"mouth": head.get_node("Mouth"),
		"teeth": head.get_node("MouthTeeth"),
		"upper_lips": upper_lips,
		"lower_lips": lower_lips,
	}

func _head_surface_depth(x: float, y: float, radius: float, head_width: float, head_shape: String) -> float:
	var flat: float = 0.93 if head_shape == "square" else 0.97 if head_shape == "wide" else 1.0
	var width_factor: float = 0.78 + 0.22 * (y / radius + 1.0) * 0.5 if head_shape == "heart" else 1.0
	var height_factor: float = 1.24 if head_shape == "long" else 1.1 if head_shape == "oval" else 1.0
	var nx: float = x / (radius * head_width * width_factor)
	var ny: float = y / (radius * height_factor)
	var profile: float = sqrt(maxf(0.0, 1.0 - nx * nx * 0.85 - ny * ny))
	return radius * 0.97 * (0.92 if head_shape == "long" else 1.0) * maxf(flat * 0.6, profile)

func _apply_face_pose(rig: Dictionary, face: Array[float], pose: Array[float], time: float) -> void:
	var parts: Dictionary = rig["face_parts"]
	var radius: float = float(parts["radius"])
	var mouth_open: float = clampf(face[3] + pose[TRSAnimation.MO], 0.0, 1.1)
	var mouth_width: float = face[5]
	var smile: float = face[4]
	var mouth: MeshInstance3D = parts["mouth"]
	mouth.scale = Vector3(radius * 0.2 * mouth_width, radius * (0.018 + 0.17 * mouth_open), radius * 0.06)
	mouth.position.y = -radius * 0.44 - mouth_open * radius * 0.04
	var teeth: MeshInstance3D = parts["teeth"]
	teeth.visible = mouth_open > 0.2 and smile > 0.3
	teeth.position = Vector3(0, -radius * 0.44 + radius * 0.05, mouth.position.z + radius * 0.03)
	teeth.scale.x = radius * 0.26 * mouth_width
	var upper_lips: Array = parts["upper_lips"]
	var lower_lips: Array = parts["lower_lips"]
	for index in 2:
		var side: float = 1.0 if index == 0 else -1.0
		var upper: MeshInstance3D = upper_lips[index]
		upper.position = Vector3(side * radius * 0.1 * mouth_width, -radius * 0.44 + radius * (0.022 + 0.07 * mouth_open) + smile * radius * 0.035, mouth.position.z + radius * 0.025)
		upper.rotation.z = side * smile * 0.42
		upper.scale = Vector3(radius * 0.13 * mouth_width, radius * 0.024, radius * 0.04)
		var lower: MeshInstance3D = lower_lips[index]
		lower.position = Vector3(side * radius * 0.1 * mouth_width, -radius * 0.44 - radius * (0.025 + 0.11 * mouth_open) + smile * radius * 0.02, mouth.position.z + radius * 0.02)
		lower.rotation.z = -side * smile * 0.2
		lower.scale = Vector3(radius * 0.12 * mouth_width, radius * 0.028, radius * 0.04)
	var blink: float = 0.12 if sin(time * 1.1 + float(rig["seed"]) * 7.0) > 0.985 else 1.0
	var eye_open: float = clampf(face[2], 0.08, 1.35) * blink
	for eye: Dictionary in parts["eyes"]:
		var eye_size: float = float(eye["eye_size"])
		var white: MeshInstance3D = eye["white"]
		white.scale.y = radius * 0.2 * eye_size * eye_open
		var iris: MeshInstance3D = eye["iris"]
		iris.scale.y = radius * 0.11 * eye_size * minf(1.0, eye_open * 1.05)
		var pupil: MeshInstance3D = eye["pupil"]
		pupil.scale.y = radius * 0.058 * eye_size * minf(1.0, eye_open * 1.1)
		var highlight: MeshInstance3D = eye["highlight"]
		highlight.visible = eye_open > 0.3
		var lid: MeshInstance3D = eye["lid"]
		lid.visible = eye_open < 0.95
		lid.position.y = radius * 0.2 * eye_size * eye_open
		lid.scale = Vector3(radius * 0.185 * eye_size, radius * 0.13 * eye_size * (1.05 - eye_open), radius * 0.11)
	for brow: Dictionary in parts["brows"]:
		var side: float = float(brow["side"])
		var brow_root: Node3D = brow["root"]
		var brow_y: float = radius * 0.37 + face[0] * radius * 0.1
		brow_root.position.y = brow_y
		brow_root.position.z = _head_surface_depth(side * radius * 0.36, brow_y, radius, float(parts["head_width"]), str(parts["head_shape"])) + radius * 0.005
		brow_root.rotation.z = -side * face[1] * 0.42

func _add_source_hair_parts(head: Node3D, p: Dictionary, appearance: Dictionary, hair: Color, skin: Color) -> void:
	var radius: float = float(p["R"])
	var head_width: float = float(p["hw"])
	var volume: float = float(appearance.get("hairVolume", 1.0)) if appearance.get("hairVolume", 1.0) else 1.0
	var style: String = str(appearance.get("hairStyle", "short"))
	var shaved_color: Color = hair.lerp(skin, 0.45)
	var index := 0
	match style:
		"bald":
			return
		"shaved":
			_add_source_part(head, "HairPart_", index, "hemi", Vector3(0, radius * 0.06, -radius * 0.03), Vector3(-0.42, 0, 0), Vector3(radius * 1.025 * head_width, radius, radius * 1.025), shaved_color)
		"fade":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.07, 0.2, -0.05, 0.85, 0.35)
			_add_source_part(head, "HairPart_", index, "hemi", Vector3(0, radius * 0.04, -radius * 0.03), Vector3(-0.42, 0, 0), Vector3(radius * 1.02 * head_width, radius, radius * 1.02), shaved_color)
		"short":
			_add_source_hair_cap(head, index, radius, head_width, volume, hair)
		"medium":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.09, 0.06, -0.08)
			for side in [1.0, -1.0]:
				index = _add_source_part(head, "HairPart_", index, "sphere", Vector3(side * radius * 0.78 * head_width, -radius * 0.05, -radius * 0.18), Vector3.ZERO, Vector3(radius * 0.32, radius * 0.5, radius * 0.55), hair)
			_add_source_part(head, "HairPart_", index, "sphere", Vector3(0, -radius * 0.18, -radius * 0.62), Vector3.ZERO, Vector3(radius * 0.8 * head_width, radius * 0.55, radius * 0.38), hair)
		"long":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.1, 0.05, -0.1)
			index = _add_source_part(head, "HairPart_", index, "box", Vector3(0, -radius * 0.85, -radius * 0.62), Vector3(0.15, 0, 0), Vector3(radius * 1.7 * head_width, radius * 1.9 * volume, radius * 0.45), hair)
			for side in [1.0, -1.0]:
				index = _add_source_part(head, "HairPart_", index, "box", Vector3(side * radius * 0.82 * head_width, -radius * 0.55, -radius * 0.12), Vector3(0, 0, side * 0.06), Vector3(radius * 0.3, radius * 1.4 * volume, radius * 0.75), hair)
		"straight":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.08, 0.08, -0.08)
			index = _add_source_part(head, "HairPart_", index, "box", Vector3(0, radius * 0.55, radius * 0.74), Vector3(-0.5, 0, 0), Vector3(radius * 1.35 * head_width, radius * 0.28, radius * 0.2), hair)
			for side in [1.0, -1.0]:
				index = _add_source_part(head, "HairPart_", index, "box", Vector3(side * radius * 0.86 * head_width, radius * 0.05, -radius * 0.05), Vector3.ZERO, Vector3(radius * 0.22, radius * 0.9, radius * 1.3), hair)
		"mohawk":
			index = _add_source_part(head, "HairPart_", index, "hemi", Vector3(0, radius * 0.06, -radius * 0.03), Vector3(-0.42, 0, 0), Vector3(radius * 1.02 * head_width, radius, radius * 1.02), shaved_color)
			for spike_index in 6:
				var z: float = radius * (0.75 - spike_index * 0.3)
				index = _add_source_part(head, "HairPart_", index, "box", Vector3(0, radius * (0.95 + cos(spike_index * 0.45) * 0.06), z - radius * 0.05), Vector3(-0.25 + spike_index * 0.12, 0, 0), Vector3(radius * 0.22, radius * 0.55 * volume, radius * 0.32), hair)
		"spiky":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.05, 0.15)
			for spike_index in 8:
				var angle: float = float(spike_index) / 8.0 * TAU
				index = _add_source_part(head, "HairPart_", index, "cone", Vector3(cos(angle) * radius * 0.45, radius * 0.7, sin(angle) * radius * 0.4 - radius * 0.05), Vector3(sin(angle) * 0.5, 0, -cos(angle) * 0.5), Vector3(radius * 0.32, radius * 0.6 * volume, radius * 0.32), hair)
			_add_source_part(head, "HairPart_", index, "cone", Vector3(0, radius * 0.85, 0), Vector3.ZERO, Vector3(radius * 0.35, radius * 0.7 * volume, radius * 0.35), hair)
		"curly":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.06, 0.12)
			for curl_index in 11:
				var angle: float = float(curl_index) / 11.0 * TAU
				index = _add_source_part(head, "HairPart_", index, "sphere", Vector3(cos(angle) * radius * 0.72 * head_width, radius * 0.62 + sin(curl_index * 1.7) * radius * 0.06, sin(angle) * radius * 0.66 - radius * 0.08), Vector3.ZERO, Vector3(radius * 0.26 * volume, radius * 0.24 * volume, radius * 0.26 * volume), hair)
		"kinky":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.1, 0.14)
			for curl_index in 14:
				var angle: float = float(curl_index) / 14.0 * TAU
				var ring_radius: float = 0.55 if curl_index % 2 == 1 else 0.8
				index = _add_source_part(head, "HairPart_", index, "sphere", Vector3(cos(angle) * radius * ring_radius * head_width, radius * 0.72, sin(angle) * radius * ring_radius - radius * 0.06), Vector3.ZERO, Vector3(radius * 0.2 * volume, radius * 0.17 * volume, radius * 0.2 * volume), hair)
		"wavy":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.08, 0.1)
			for wave_index in 3:
				_add_source_part(head, "HairPart_", index, "sphere", Vector3((wave_index - 1) * radius * 0.45 * head_width, radius * 0.78, radius * (0.25 - wave_index * 0.05)), Vector3(0, 0, (wave_index - 1) * 0.3), Vector3(radius * 0.42 * volume, radius * 0.22 * volume, radius * 0.65), hair)
				index += 1
		"afro":
			index = _add_source_part(head, "HairPart_", index, "sphere", Vector3(0, radius * 0.62, -radius * 0.42), Vector3.ZERO, Vector3(radius * 1.32 * volume * head_width, radius * 1.15 * volume, radius * 1.22 * volume), hair)
			_add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.05, 0.1, -0.04, 1.0, 0.42)
		"braids":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.06, 0.1, -0.06)
			for braid_index in 8:
				var angle: float = PI * 0.15 + float(braid_index) / 7.0 * PI * 0.7
				index = _add_source_part(head, "HairPart_", index, "limb", Vector3(cos(angle) * radius * 0.85 * head_width, -radius * 0.1, -sin(angle) * radius * 0.7), Vector3(0.15, 0, 0), Vector3(radius * 0.12, radius * 1.4 * volume, radius * 0.12), hair)
		"dreads":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.08, 0.1, -0.06)
			for dread_index in 10:
				var angle: float = -PI * 0.05 + float(dread_index) / 9.0 * PI * 1.1
				index = _add_source_part(head, "HairPart_", index, "limb", Vector3(cos(angle) * radius * 0.86 * head_width, radius * 0.05, -sin(angle) * radius * 0.75 + radius * 0.05), Vector3(0.1, 0, cos(angle) * 0.2), Vector3(radius * 0.2, radius * 1.7 * volume, radius * 0.2), hair)
		"bun":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.04, 0.1)
			_add_source_part(head, "HairPart_", index, "sphere", Vector3(0, radius * 0.9, -radius * 0.55), Vector3.ZERO, Vector3(radius * 0.38 * volume, radius * 0.36 * volume, radius * 0.38 * volume), hair)
		"ponytail":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.05, 0.1)
			index = _add_source_part(head, "HairPart_", index, "sphere", Vector3(0, radius * 0.45, -radius * 0.92), Vector3.ZERO, Vector3.ONE * radius * 0.16, Color(0.9, 0.2, 0.3))
			_add_source_part(head, "HairPart_", index, "limb", Vector3(0, radius * 0.42, -radius), Vector3(0.35, 0, 0), Vector3(radius * 0.28, radius * 1.15 * volume, radius * 0.28), hair)
		"quiff":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.04, 0.12)
			_add_source_part(head, "HairPart_", index, "sphere", Vector3(0, radius * 0.92, radius * 0.45), Vector3(-0.5, 0, 0), Vector3(radius * 0.62 * head_width, radius * 0.36 * volume, radius * 0.52), hair)
		"fringe":
			index = _add_source_hair_cap(head, index, radius, head_width, volume, hair, 1.07, 0.1)
			_add_source_part(head, "HairPart_", index, "box", Vector3(0, radius * 0.55, radius * 0.78), Vector3(-0.25, 0, 0), Vector3(radius * 1.45 * head_width, radius * 0.42, radius * 0.22), hair)
		"parted":
			for side in [1.0, -1.0]:
				index = _add_source_part(head, "HairPart_", index, "hemi", Vector3(side * radius * 0.05, radius * 0.1, -radius * 0.04), Vector3(-0.4, 0, -side * 0.1), Vector3(radius * head_width, radius * 1.05 * (0.9 + 0.1 * volume), radius * 1.06), hair)
		"cap":
			index = _add_source_part(head, "HairPart_", index, "hemi", Vector3(0, radius * 0.22, -radius * 0.02), Vector3(-0.2, 0, 0), Vector3(radius * 1.1 * head_width, radius, radius * 1.1), hair)
			_add_source_part(head, "HairPart_", index, "boxSharp", Vector3(0, radius * 0.4, radius), Vector3(-0.12, 0, 0), Vector3(radius * 1.2, radius * 0.07, radius * 0.75), hair)
		_:
			_add_source_hair_cap(head, index, radius, head_width, volume, hair)

func _add_source_hair_cap(head: Node3D, index: int, radius: float, head_width: float, volume: float, hair: Color, scale_factor: float = 1.06, height: float = 0.1, back: float = -0.04, low: float = 1.0, tilt: float = 0.4) -> int:
	var scale := Vector3(radius * scale_factor * head_width * (1.0 + 0.04 * (volume - 1.0)), radius * scale_factor * low * (0.92 + 0.12 * volume), radius * scale_factor * (1.0 + 0.03 * (volume - 1.0)))
	return _add_source_part(head, "HairPart_", index, "hemi", Vector3(0, radius * height, radius * back), Vector3(-tilt, 0, 0), scale, hair)

func _add_source_beard_parts(head: Node3D, p: Dictionary, appearance: Dictionary, hair: Color, skin: Color) -> void:
	var style: String = str(appearance.get("beardStyle", "none"))
	if style == "none":
		return
	var radius: float = float(p["R"])
	var head_width: float = float(p["hw"])
	var jaw_scale: float = float(appearance.get("jaw", 1.0)) if appearance.get("jaw", 1.0) else 1.0
	var chin_scale: float = float(appearance.get("chin", 1.0)) if appearance.get("chin", 1.0) else 1.0
	var beard_color: Color = _color(appearance.get("beardColor", ""), hair)
	var stubble_color: Color = beard_color.lerp(skin, 0.55)
	var index := 0
	match style:
		"stubble":
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.42, radius * 0.18), Vector3.ZERO, Vector3(radius * 0.66 * head_width * jaw_scale * 1.03, radius * 0.5 * chin_scale * 1.03, radius * 0.68 * 1.03), stubble_color)
		"short":
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.45, radius * 0.18), Vector3.ZERO, Vector3(radius * 0.66 * head_width * jaw_scale * 1.06, radius * 0.5 * chin_scale * 1.06, radius * 0.68 * 1.06), beard_color)
		"full":
			index = _add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.5, radius * 0.18), Vector3.ZERO, Vector3(radius * 0.66 * head_width * jaw_scale * 1.1, radius * 0.5 * chin_scale * 1.1, radius * 0.68 * 1.1), beard_color)
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.31, radius * 0.88), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.04 * 1.6, radius * 0.07), beard_color)
		"long":
			index = _add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.5, radius * 0.18), Vector3.ZERO, Vector3(radius * 0.66 * head_width * jaw_scale * 1.1, radius * 0.5 * chin_scale * 1.1, radius * 0.68 * 1.1), beard_color)
			index = _add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.31, radius * 0.88), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.064, radius * 0.07), beard_color)
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 1.05, radius * 0.42), Vector3(0.3, 0, 0), Vector3(radius * 0.42, radius * 0.5, radius * 0.3), beard_color)
		"goatee":
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.78, radius * 0.62), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.2, radius * 0.22), beard_color)
		"thinMustache":
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.31, radius * 0.88), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.04 * 0.9, radius * 0.07), beard_color)
		"thickMustache":
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.31, radius * 0.88), Vector3.ZERO, Vector3(radius * 0.3, radius * 0.09, radius * 0.1), beard_color)
		"mustacheGoatee":
			index = _add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.31, radius * 0.88), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.04 * 1.4, radius * 0.07), beard_color)
			_add_source_part(head, "BeardPart_", index, "sphere", Vector3(0, -radius * 0.78, radius * 0.62), Vector3.ZERO, Vector3(radius * 0.24, radius * 0.2, radius * 0.22), beard_color)
		"sideburns":
			for side in [1.0, -1.0]:
				index = _add_source_part(head, "BeardPart_", index, "box", Vector3(side * radius * 0.86 * head_width, -radius * 0.12, radius * 0.12), Vector3.ZERO, Vector3(radius * 0.12, radius * 0.5, radius * 0.25), beard_color)

func _add_source_part(parent: Node3D, prefix: String, index: int, shape: String, position: Vector3, rotation: Vector3, scale: Vector3, color: Color) -> int:
	var instance := MeshInstance3D.new()
	instance.name = prefix + str(index)
	instance.mesh = _source_character_mesh(shape)
	instance.position = position
	instance.rotation = rotation
	instance.scale = scale
	instance.material_override = _material(color)
	parent.add_child(instance)
	return index + 1

func _source_character_mesh(shape: String) -> Mesh:
	var cache_key := "source_character:" + shape
	if visual_meshes.has(cache_key):
		return visual_meshes[cache_key]
	var mesh: Mesh
	match shape:
		"sphere":
			var sphere := SphereMesh.new()
			sphere.radial_segments = 20
			sphere.rings = 14
			mesh = sphere
		"sphereLow":
			var sphere_low := SphereMesh.new()
			sphere_low.radial_segments = 10
			sphere_low.rings = 7
			mesh = sphere_low
		"hemi":
			mesh = _source_hemisphere_mesh()
		"box":
			mesh = _source_rounded_box_mesh(0.16, 2)
		"boxSharp":
			mesh = _source_rounded_box_mesh(0.04, 1)
		"cone":
			mesh = _source_cone_mesh()
		"limb":
			mesh = _limb_mesh(0.74)
		_:
			mesh = _source_rounded_box_mesh(0.16, 2)
	visual_meshes[cache_key] = mesh
	return mesh

func _source_hemisphere_mesh() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 18
	var rings := 7
	for row in range(rings + 1):
		var phi: float = float(row) / float(rings) * PI * 0.5
		for column in range(around + 1):
			var theta: float = float(column) / float(around) * TAU
			var normal := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			surface.set_normal(normal)
			surface.add_vertex(normal)
	for row in rings:
		for column in around:
			var a: int = row * (around + 1) + column
			var b: int = a + 1
			var c: int = a + around + 1
			var d: int = c + 1
			surface.add_index(a)
			surface.add_index(c)
			surface.add_index(b)
			surface.add_index(b)
			surface.add_index(c)
			surface.add_index(d)
	return surface.commit()

func _source_rounded_box_mesh(radius: float, divisions: int) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = divisions * 2
	var stride: int = segments + 1
	var vertices_per_face: int = stride * stride
	var faces: Array = [[0, 1, 2, 1], [0, 1, 2, -1], [1, 2, 0, 1], [1, 2, 0, -1], [2, 0, 1, 1], [2, 0, 1, -1]]
	for face: Array in faces:
		var axis: int = int(face[0])
		var axis_one: int = int(face[1])
		var axis_two: int = int(face[2])
		var face_sign: float = float(face[3])
		var base: int = faces.find(face) * vertices_per_face
		for row in range(stride):
			for column in range(stride):
				var point := Vector3.ZERO
				point[axis] = 0.5 * face_sign
				point[axis_one] = (float(column) / float(segments) - 0.5) * face_sign
				point[axis_two] = float(row) / float(segments) - 0.5
				var closest := Vector3(
					clampf(point.x, -0.5 + radius, 0.5 - radius),
					clampf(point.y, -0.5 + radius, 0.5 - radius),
					clampf(point.z, -0.5 + radius, 0.5 - radius)
				)
				var normal: Vector3 = (point - closest).normalized()
				surface.set_normal(normal)
				surface.add_vertex(closest + normal * radius)
		for row in segments:
			for column in segments:
				var a: int = base + row * stride + column
				var b: int = a + 1
				var c: int = a + stride
				var d: int = c + 1
				surface.add_index(a)
				surface.add_index(c)
				surface.add_index(b)
				surface.add_index(b)
				surface.add_index(c)
				surface.add_index(d)
	return surface.commit()

func _source_cone_mesh() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 10
	for row in 2:
		var vertical: float = 1.0 - float(row)
		var radius: float = 0.5 * float(row)
		for column in range(segments + 1):
			var angle: float = float(column) / float(segments) * TAU
			var normal := Vector3(cos(angle), 0.5, sin(angle)).normalized()
			surface.set_normal(normal)
			surface.add_vertex(Vector3(cos(angle) * radius, vertical, sin(angle) * radius))
	for column in segments:
		var a: int = column
		var b: int = a + 1
		var c: int = a + segments + 1
		var d: int = c + 1
		surface.add_index(a)
		surface.add_index(c)
		surface.add_index(b)
		surface.add_index(b)
		surface.add_index(c)
		surface.add_index(d)
	return surface.commit()

func _shorts_mesh() -> Mesh:
	var cache_key := "source_shorts"
	if visual_meshes.has(cache_key):
		return visual_meshes[cache_key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in range(2):
		var base: int = half * 55
		for row in 5:
			var v: float = float(row) / 4.0
			var y: float = 1.0 - v
			var width: float = 0.5 + 0.04 * v
			var depth: float = 0.36 + 0.02 * v
			for column in 11:
				var u: float = float(column) / 10.0
				var theta: float = -u * PI if half == 1 else PI - u * PI
				var cx: float = cos(theta)
				var sz: float = sin(theta)
				surface.set_uv(Vector2(0.5 + (0.25 if half == 1 else 0.0) + u * 0.25, 320.0 / 512.0 + v * (128.0 / 512.0)))
				surface.set_normal(Vector3(cx / width, 0, sz / depth).normalized())
				surface.add_vertex(Vector3(cx * width, y, sz * depth))
		for row in 4:
			for column in 10:
				var a: int = base + row * 11 + column
				var b: int = a + 1
				var c: int = a + 11
				var d: int = c + 1
				surface.add_index(a)
				surface.add_index(c)
				surface.add_index(b)
				surface.add_index(b)
				surface.add_index(c)
				surface.add_index(d)
	var mesh := surface.commit()
	visual_meshes[cache_key] = mesh
	return mesh

func _torso_mesh(shape: String) -> Mesh:
	var cache_key := "torso:" + shape
	if visual_meshes.has(cache_key):
		return visual_meshes[cache_key]
	var profiles := {
		"normal": [0.55, 0.4, 0.1, 0.26, 0.03], "slim": [0.6, 0.36, 0.06, 0.22, 0.02],
		"strong": [0.5, 0.4, 0.16, 0.28, 0.05], "square": [0.18, 0.5, 0.0, 0.33, 0.0],
		"round": [0.95, 0.32, 0.2, 0.25, 0.15], "sponge": [0.12, 0.52, 0.0, 0.3, 0.0],
		"star": [0.55, 0.4, 0.1, 0.26, 0.03]
	}
	var profile: Array = profiles.get(shape, profiles["normal"])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in range(2):
		var base := half * 169
		for row in range(13):
			var v := float(row) / 12.0
			var y := 1.0 - v
			var width := float(profile[1]) + float(profile[2]) * sin(minf(1.0, y * 1.15) * PI / 2.0)
			var depth := float(profile[3]) + float(profile[4]) * sin(y * PI)
			if y > 0.86:
				width *= 1.0 - pow((y - 0.86) / 0.14, 2.0) * 0.35
			if y > 0.9:
				depth *= 1.0 - pow((y - 0.9) / 0.1, 2.0) * 0.4
			for column in range(13):
				var u := float(column) / 12.0
				surface.set_uv(Vector2((0.5 if half == 1 else 0.0) + u * 0.5, v * (320.0 / 512.0)))
				var theta := -u * PI if half == 1 else PI - u * PI
				var exponent: float = profile[0]
				var cx := cos(theta)
				var sz := sin(theta)
				var x := _signed_power(cx, exponent) * width
				var z := _signed_power(sz, exponent) * depth
				var normal_y := (y - 0.9) * 6.0 if y > 0.9 else 0.0
				surface.set_normal(Vector3(cx, normal_y, sz).normalized())
				surface.add_vertex(Vector3(x, y, z))
		for row in range(12):
			for column in range(12):
				var a := base + row * 13 + column
				var b := a + 1
				var c := a + 13
				var d := c + 1
				surface.add_index(a)
				surface.add_index(c)
				surface.add_index(b)
				surface.add_index(b)
				surface.add_index(c)
				surface.add_index(d)
	var mesh := surface.commit()
	visual_meshes[cache_key] = mesh
	return mesh


func _head_mesh(shape: String) -> Mesh:
	var kind := shape if shape in ["round", "oval", "square", "long", "heart", "wide"] else "round"
	var cache_key := "head:" + kind
	if visual_meshes.has(cache_key):
		return visual_meshes[cache_key]
	var exponent := Vector2.ONE
	match kind:
		"square":
			exponent = Vector2(0.42, 0.42)
		"wide":
			exponent = Vector2(0.8, 0.8)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(17):
		var v := float(row) / 16.0
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		for column in range(23):
			var theta := float(column) / 22.0 * TAU
			var cx := cos(theta)
			var sz := sin(theta)
			var x := _signed_power(sp, exponent.x) * _signed_power(cx, exponent.y)
			var y := _signed_power(cp, exponent.x)
			var z := _signed_power(sp, exponent.x) * _signed_power(sz, exponent.y)
			match kind:
				"oval":
					x *= 0.9
					y *= 1.1
					z *= 0.94
				"long":
					x *= 0.84
					y *= 1.24
					z *= 0.92
				"heart":
					x *= 0.78 + 0.22 * (y + 1.0) / 2.0
					y *= 1.06
					z *= 0.95
				"wide":
					x *= 1.13
					y *= 0.96
				"square":
					x *= 0.98
					y *= 1.02
					z *= 0.92
			var normal := Vector3(
				_signed_power(sp, 2.0 - exponent.x) * _signed_power(cx, 2.0 - exponent.y),
				_signed_power(cp, 2.0 - exponent.x),
				_signed_power(sp, 2.0 - exponent.x) * _signed_power(sz, 2.0 - exponent.y)
			).normalized()
			surface.set_normal(normal)
			surface.add_vertex(Vector3(x, y, z))
	for row in range(16):
		for column in range(22):
			var a := row * 23 + column
			var b := a + 1
			var c := a + 23
			var d := c + 1
			surface.add_index(a)
			surface.add_index(c)
			surface.add_index(b)
			surface.add_index(b)
			surface.add_index(c)
			surface.add_index(d)
	var mesh := surface.commit()
	visual_meshes[cache_key] = mesh
	return mesh

func _limb_mesh(taper: float, uv_region: Rect2 = Rect2(0, 0, 1, 1)) -> Mesh:
	var cache_key := "limb:" + str(taper) + ":" + str(uv_region)
	if visual_meshes.has(cache_key):
		return visual_meshes[cache_key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(13):
		var y: float
		var radius: float
		var normal_y := 0.0
		var angle := float(row) * PI / 4.0
		if row <= 2:
			y = -0.12 * (1.0 - sin(angle))
			radius = 0.5 * sin(angle) + 0.001
			normal_y = cos(angle)
		elif row >= 10:
			angle = float(12 - row) * PI / 4.0
			y = -1.0 + 0.12 * (1.0 - sin(angle))
			radius = 0.5 * taper * sin(angle) + 0.001
			normal_y = -cos(angle)
		else:
			var t := float(row - 2) / 8.0
			y = -0.12 - t * 0.76
			radius = 0.5 * (1.0 + (taper - 1.0) * t) * (1.0 + sin(t * PI) * 0.06)
		for column in range(13):
			var u := float(column) / 12.0
			surface.set_uv(uv_region.position + Vector2(u, float(row) / 12.0) * uv_region.size)
			var theta := u * TAU
			var cx := cos(theta)
			var sz := sin(theta)
			var normal := Vector3(cx * (1.0 - absf(normal_y)), normal_y, sz * (1.0 - absf(normal_y))).normalized()
			surface.set_normal(normal)
			surface.add_vertex(Vector3(cx * radius, y, sz * radius))
	for row in range(12):
		for column in range(12):
			var a := row * 13 + column
			var b := a + 1
			var c := a + 13
			var d := c + 1
			surface.add_index(a)
			surface.add_index(c)
			surface.add_index(b)
			surface.add_index(b)
			surface.add_index(c)
			surface.add_index(d)
	var mesh := surface.commit()
	visual_meshes[cache_key] = mesh
	return mesh
func _signed_power(value: float, exponent: float) -> float:
	return signf(value) * pow(absf(value), exponent)

func _add_ellipsoid(parent: Node3D, node_name: String, position: Vector3, scale: Vector3, color: Color) -> void:
	var mesh: SphereMesh
	if visual_meshes.has("sphere"):
		mesh = visual_meshes["sphere"]
	else:
		mesh = SphereMesh.new()
		mesh.radial_segments = 14
		mesh.rings = 8
		visual_meshes["sphere"] = mesh
	_add_mesh(parent, node_name, mesh, position, scale, color)

func _add_cylinder(parent: Node3D, node_name: String, position: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh: CylinderMesh
	if visual_meshes.has("cylinder"):
		mesh = visual_meshes["cylinder"]
	else:
		mesh = CylinderMesh.new()
		mesh.radial_segments = 10
		visual_meshes["cylinder"] = mesh
	_add_mesh(parent, node_name, mesh, position, Vector3(radius * 2.0, height, radius * 2.0), color)

func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, position: Vector3, scale: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.scale = scale
	instance.material_override = _material(color)
	parent.add_child(instance)

func _color(value: Variant, fallback: Color) -> Color:
	return Color.from_string(str(value), fallback)

func _build_ball() -> void:
	ball_node = Node3D.new()
	ball_node.name = "Ball"
	var mesh := SphereMesh.new()
	mesh.radius = TRSMatch.BALL_RADIUS
	mesh.height = TRSMatch.BALL_RADIUS * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var instance := MeshInstance3D.new()
	instance.name = "BallMesh"
	instance.mesh = mesh
	instance.material_override = _material(Color("#f6f5ed"))
	ball_node.add_child(instance)
	add_child(ball_node)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "BroadcastCamera"
	camera.fov = 38.0
	camera.position = Vector3(0, 17.5, 50)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera_target = Vector3(0, 0.4, -2)
	camera.look_at(camera_target, Vector3.UP)
	camera.current = true
	_camera_ready = true

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	hud = Label.new()
	hud.name = "ScoreClock"
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_top = 20
	hud.offset_bottom = 66
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.add_theme_font_size_override("font_size", 28)
	hud.add_theme_color_override("font_color", Color.WHITE)
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud)

func _sync_actors(alpha: float) -> void:
	for player: Dictionary in match_state.all_players():
		var node: Node3D = actor_nodes[player["id"]]
		node.position = Vector3(lerpf(player["px"], player["x"], alpha), 0.0, lerpf(player["pz"], player["z"], alpha))
		node.rotation.y = PI * 0.5 - lerp_angle(player["pf"], player["f"], alpha)
		node.visible = not player["off"]
		_update_actor_animation(player, alpha)
	for official: Dictionary in [match_state.ref, match_state.ars[0], match_state.ars[1]]:
		var node: Node3D = actor_nodes[official["id"]]
		node.position = Vector3(lerpf(official["px"], official["x"], alpha), 0.0, lerpf(official["pz"], official["z"], alpha))
		node.rotation.y = PI * 0.5 - lerp_angle(official["pf"], official["f"], alpha)
		_update_actor_animation(official, alpha)

func _update_actor_animation(actor: Dictionary, alpha: float) -> void:
	var rig: Dictionary = actor_rigs[actor["id"]]
	var pose: Array[float] = rig["pose"]
	var animation_time: float = float(match_state.time) + TRSMatch.DT * alpha
	var face_pose: Array[float] = rig["face_pose"]
	var actor_info: Dictionary = actor.get("info", {})
	var base_emotion: String = "neutral" if actor.get("official", false) else "tired" if float(actor_info.get("energy", actor.get("stamina", 1.0))) < 0.45 else "concentrated"
	animation_driver.face(face_pose, actor.get("emos", []), animation_time, base_emotion)
	animation_driver.locomotion(
		pose,
		float(actor.get("sp", 0.0)),
		float(actor.get("dist", 0.0)),
		animation_time,
		float(rig["seed"]),
		float(actor.get("turn", 0.0))
	)
	animation_driver.apply_action(pose, actor.get("act"), animation_time)
	var ball: Dictionary = match_state.ball
	var look_angle: float = atan2(float(ball["z"]) - float(actor["z"]), float(ball["x"]) - float(actor["x"])) - float(actor["f"])
	look_angle = atan2(sin(look_angle), cos(look_angle))
	pose[TRSAnimation.HY] += clampf(look_angle, -1.1, 1.1) * 0.6 * (1.0 - minf(1.0, absf(pose[TRSAnimation.RP])))
	var model: Node3D = rig["model"]
	model.position = Vector3(pose[TRSAnimation.RS], float(rig["hip_y"]) + pose[TRSAnimation.RY] * (0.6 + 0.4 * float(rig["height"])), pose[TRSAnimation.RF])
	model.rotation.y = pose[TRSAnimation.RW]
	var pitch: Node3D = rig["pitch"]
	pitch.rotation.x = pose[TRSAnimation.RP]
	var roll: Node3D = rig["roll"]
	roll.rotation.z = pose[TRSAnimation.RR]
	var chest: Node3D = rig["chest"]
	chest.rotation = Vector3(pose[TRSAnimation.SB], pose[TRSAnimation.ST], pose[TRSAnimation.SS])
	var head: Node3D = rig["head"]
	head.rotation = Vector3(pose[TRSAnimation.HP] + face_pose[6] * 0.45, pose[TRSAnimation.HY], pose[TRSAnimation.HR])
	for limb: Dictionary in rig["limbs"]:
		var side: float = float(limb["side"])
		var shoulder: Node3D = limb["shoulder"]
		shoulder.rotation.x = -pose[limb["shoulder_flex"]]
		shoulder.rotation.z = side * (pose[limb["shoulder_abduct"]] + 0.08)
		shoulder.position.y = float(limb["shoulder_y"]) - face_pose[7] * 0.03
		var elbow: Node3D = limb["elbow"]
		elbow.rotation.x = -pose[limb["elbow_flex"]]
		var hip: Node3D = limb["hip"]
		hip.rotation.x = -pose[limb["hip_flex"]]
		hip.rotation.z = side * pose[limb["hip_abduct"]] + side * 0.02
		var knee: Node3D = limb["knee"]
		knee.rotation.x = pose[limb["knee_flex"]]
		var ankle: Node3D = limb["ankle"]
		ankle.rotation.x = -pose[limb["ankle_flex"]]
	_apply_face_pose(rig, face_pose, pose, animation_time)

func _sync_ball(alpha: float) -> void:
	ball_node.position = Vector3(lerpf(match_state.ball["px"], match_state.ball["x"], alpha), lerpf(match_state.ball["py"], match_state.ball["y"], alpha), lerpf(match_state.ball["pz"], match_state.ball["z"], alpha))

func _update_camera(delta: float) -> void:
	var ball: Dictionary = match_state.ball
	var eye := Vector3(ball["x"] * 0.8, 17.5, 50.0)
	var target := Vector3(ball["x"] * 0.93 + ball["vx"] * 0.3, 0.4, ball["z"] * 0.4 - 2.0)
	if not _camera_ready:
		camera.position = eye
		camera_target = target
		camera.look_at(camera_target, Vector3.UP)
		_camera_ready = true
	else:
		var eye_blend := 1.0 - exp(-delta * 2.6)
		var target_blend := 1.0 - exp(-delta * 3.4)
		camera.position = camera.position.lerp(eye, eye_blend)
		camera_target = camera_target.lerp(target, target_blend)
		camera.look_at(camera_target, Vector3.UP)

func _update_hud() -> void:
	var home: String = str(match_state.teams[0]["club"].get("short", "HOME"))
	var away: String = str(match_state.teams[1]["club"].get("short", "AWAY"))
	hud.text = "%s  %d  —  %d  %s     %s" % [home, match_state.score[0], match_state.score[1], away, match_state.clock_text()]
