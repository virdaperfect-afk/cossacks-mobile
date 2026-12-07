extends Node3D

# First playable RTS slice: touch camera, selection, movement, economy and construction.
const MAP_SIZE := 80.0
const UNIT_SPEED := 4.2
const START_FOOD := 300
const START_WOOD := 250
const START_GOLD := 150

var camera: Camera3D
var units: Array[CharacterBody3D] = []
var selected_units: Array[CharacterBody3D] = []
var resources := {"food": START_FOOD, "wood": START_WOOD, "gold": START_GOLD}
var touch_origin := Vector2.ZERO
var last_pointer := Vector2.ZERO
var touch_dragging := false
var mouse_camera_drag := false
var status_label: Label
var economy_label: Label
var build_button: Button
var placing_house := false
var house_count := 0

func _ready() -> void:
	_build_world()
	_build_camera()
	_build_ui()
	_spawn_unit(Vector3(-3, 0.8, 0), Color(0.18, 0.42, 0.88), "Пехотинец")
	_spawn_unit(Vector3(-1, 0.8, 1), Color(0.18, 0.42, 0.88), "Пехотинец")
	_spawn_unit(Vector3(1, 0.8, 0), Color(0.18, 0.42, 0.88), "Рабочий")
	_spawn_unit(Vector3(3, 0.8, 1), Color(0.18, 0.42, 0.88), "Пехотинец")
	_spawn_resource(Vector3(-9, 0.5, -5), "Дерево", Color(0.20, 0.48, 0.18), 180)
	_spawn_resource(Vector3(9, 0.5, -7), "Золото", Color(0.88, 0.68, 0.16), 180)
	_spawn_resource(Vector3(10, 0.5, 8), "Еда", Color(0.72, 0.25, 0.16), 180)
	_update_hud()
	_set_status("Выдели отряд касанием. Коснись земли, чтобы отдать приказ. Перетаскивай карту двумя пальцами или за пустое место.")

func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.88)
	env.ambient_light_energy = 0.75
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.1
	add_child(sun)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(MAP_SIZE, MAP_SIZE)
	ground_mesh.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.31, 0.40, 0.23)
	ground_mat.roughness = 1.0
	ground_mesh.material_override = ground_mat
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(MAP_SIZE, 0.2, MAP_SIZE)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.1
	ground.add_child(ground_collision)
	add_child(ground)

	# Decorative paths and field patches make the test map easier to read.
	_add_ground_patch(Vector3(0, 0.012, 0), Vector2(5, 80), Color(0.42, 0.36, 0.24))
	_add_ground_patch(Vector3(0, 0.014, 0), Vector2(80, 5), Color(0.42, 0.36, 0.24))
	for x in range(-32, 33, 8):
		for z in range(-32, 33, 8):
			if abs(x) > 10 or abs(z) > 10:
				_add_ground_patch(Vector3(x, 0.008, z), Vector2(2.2, 2.2), Color(0.35, 0.45, 0.26))

func _add_ground_patch(at: Vector3, size: Vector2, color: Color) -> void:
	var patch := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	patch.mesh = mesh
	patch.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	patch.material_override = mat
	add_child(patch)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 24, 27)
	camera.rotation_degrees = Vector3(-43, 0, 0)
	camera.current = true
	camera.fov = 52
	add_child(camera)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top := PanelContainer.new()
	top.position = Vector2(14, 14)
	top.size = Vector2(680, 92)
	layer.add_child(top)
	var column := VBoxContainer.new()
	top.add_child(column)
	economy_label = Label.new()
	economy_label.add_theme_font_size_override("font_size", 20)
	column.add_child(economy_label)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)

	var build_panel := HBoxContainer.new()
	build_panel.position = Vector2(14, 116)
	layer.add_child(build_panel)
	build_button = Button.new()
	build_button.text = "Построить дом  (100 дерева)"
	build_button.custom_minimum_size = Vector2(250, 54)
	build_button.pressed.connect(_begin_house_placement)
	build_panel.add_child(build_button)
	var cancel_button := Button.new()
	cancel_button.text = "Отмена"
	cancel_button.custom_minimum_size = Vector2(110, 54)
	cancel_button.pressed.connect(func(): placing_house = false; _set_status("Строительство отменено."))
	build_panel.add_child(cancel_button)

func _spawn_unit(at: Vector3, unit_color: Color, unit_type: String) -> void:
	var body := CharacterBody3D.new()
	body.position = at
	body.name = unit_type
	body.set_meta("unit_type", unit_type)
	body.set_meta("move_target", at)
	var visual := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.30 if unit_type != "Рабочий" else 0.27
	capsule.height = 1.45
	visual.mesh = capsule
	visual.position.y = 0.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = unit_color
	mat.roughness = 0.78
	visual.material_override = mat
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.5
	collision.shape = shape
	body.add_child(collision)
	body.set_meta("is_unit", true)
	add_child(body)
	units.append(body)

func _spawn_resource(at: Vector3, title: String, color: Color, amount: int) -> void:
	var node := StaticBody3D.new()
	node.position = at
	node.name = title
	node.set_meta("resource_type", title)
	node.set_meta("amount", amount)
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.85
	mesh.height = 1.7
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	visual.material_override = mat
	node.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.95
	collision.shape = shape
	node.add_child(collision)
	add_child(node)

func _physics_process(delta: float) -> void:
	for unit in units:
		if not is_instance_valid(unit):
			continue
		var target: Vector3 = unit.get_meta("move_target", unit.global_position)
		var flat_target := Vector3(target.x, unit.global_position.y, target.z)
		var offset := flat_target - unit.global_position
		if offset.length() > 0.12:
			unit.velocity = offset.normalized() * UNIT_SPEED
			unit.move_and_slide()
			unit.look_at(Vector3(flat_target.x, unit.global_position.y, flat_target.z), Vector3.UP)
		else:
			unit.velocity = Vector3.ZERO

func _process(delta: float) -> void:
	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_A): direction.x -= 1
	if Input.is_key_pressed(KEY_D): direction.x += 1
	if Input.is_key_pressed(KEY_W): direction.z -= 1
	if Input.is_key_pressed(KEY_S): direction.z += 1
	if direction.length() > 0:
		_pan_camera(direction.normalized() * 18.0 * delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_camera(-2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_camera(2.0)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			mouse_camera_drag = event.pressed
			last_pointer = event.position
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_tap(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_issue_move(event.position)
	elif event is InputEventMouseMotion and mouse_camera_drag:
		var delta := event.position - last_pointer
		_pan_camera(Vector3(-delta.x, 0, -delta.y) * 0.045)
		last_pointer = event.position
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_origin = event.position
			last_pointer = event.position
			touch_dragging = false
		elif not touch_dragging:
			_handle_tap(event.position)
	elif event is InputEventScreenDrag:
		var delta := event.position - last_pointer
		if delta.length() > 3.0:
			touch_dragging = true
			_pan_camera(Vector3(-delta.x, 0, -delta.y) * 0.045)
		last_pointer = event.position
	elif event is InputEventMagnifyGesture:
		_zoom_camera(-event.factor * 2.0)

func _pan_camera(amount: Vector3) -> void:
	camera.position.x = clampf(camera.position.x + amount.x, -MAP_SIZE * 0.42, MAP_SIZE * 0.42)
	camera.position.z = clampf(camera.position.z + amount.z, -MAP_SIZE * 0.42, MAP_SIZE * 0.42)

func _zoom_camera(amount: float) -> void:
	camera.position.y = clampf(camera.position.y + amount, 10.0, 42.0)
	camera.position.z = clampf(camera.position.z + amount * 0.85, 11.0, 48.0)

func _raycast_at(screen_position: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 250.0)
	return get_world_3d().direct_space_state.intersect_ray(query)

func _handle_tap(screen_position: Vector2) -> void:
	var hit := _raycast_at(screen_position)
	if hit.is_empty():
		return
	var collider: Object = hit.collider
	if collider is Node and collider.has_meta("is_unit"):
		var unit := collider as CharacterBody3D
		if not Input.is_key_pressed(KEY_SHIFT):
			_clear_selection()
		if not selected_units.has(unit):
			selected_units.append(unit)
			_set_unit_selected(unit, true)
		_set_status("Выделено: %d. Коснись земли для приказа." % selected_units.size())
	elif collider is Node and collider.has_meta("resource_type"):
		_set_status("%s: запас %d. Отправь рабочего к месторождению." % [collider.get_meta("resource_type"), collider.get_meta("amount")])
	elif placing_house:
		_place_house(hit.position)
	elif not selected_units.is_empty():
		_issue_move(screen_position)
	else:
		_clear_selection()
		_set_status("Выбери своих юнитов касанием.")

func _issue_move(screen_position: Vector2) -> void:
	if selected_units.is_empty():
		return
	var hit := _raycast_at(screen_position)
	if hit.is_empty():
		return
	var point: Vector3 = hit.position
	var count := selected_units.size()
	var columns := int(ceil(sqrt(float(count))))
	for i in range(count):
		var row := i / columns
		var col := i % columns
		var offset := Vector3((float(col) - float(columns - 1) / 2.0) * 1.15, 0, float(row) * 1.15)
		selected_units[i].set_meta("move_target", point + offset)
	_set_status("Приказ отдан: %d юнитов движутся к точке." % count)

func _clear_selection() -> void:
	for unit in selected_units:
		if is_instance_valid(unit):
			_set_unit_selected(unit, false)
	selected_units.clear()

func _set_unit_selected(unit: CharacterBody3D, enabled: bool) -> void:
	var visual := unit.get_child(0) as MeshInstance3D
	var mat := visual.material_override as StandardMaterial3D
	mat.albedo_color = Color(1.0, 0.78, 0.20) if enabled else (Color(0.90, 0.65, 0.22) if unit.get_meta("unit_type") == "Рабочий" else Color(0.18, 0.42, 0.88))

func _begin_house_placement() -> void:
	if resources["wood"] < 100:
		_set_status("Недостаточно дерева: нужно 100.")
		return
	placing_house = true
	_set_status("Режим строительства: коснись свободного места на карте.")

func _place_house(at: Vector3) -> void:
	if resources["wood"] < 100:
		placing_house = false
		_set_status("Недостаточно дерева.")
		return
	resources["wood"] -= 100
	house_count += 1
	var building := StaticBody3D.new()
	building.name = "Дом_%d" % house_count
	building.position = Vector3(at.x, 0.9, at.z)
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(3.2, 1.8, 2.8)
	mesh_instance.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.34, 0.18)
	material.roughness = 0.95
	mesh_instance.material_override = material
	building.add_child(mesh_instance)
	var roof := MeshInstance3D.new()
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(3.6, 1.3, 3.2)
	roof.mesh = roof_mesh
	roof.position.y = 1.45
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.32, 0.16, 0.12)
	roof.material_override = roof_mat
	building.add_child(roof)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 2.8, 2.8)
	collision.shape = shape
	building.add_child(collision)
	add_child(building)
	placing_house = false
	_update_hud()
	_set_status("Дом построен. Дерево потрачено: 100.")

func _update_hud() -> void:
	if economy_label:
		economy_label.text = "Еда: %d     Дерево: %d     Золото: %d     Дома: %d" % [resources["food"], resources["wood"], resources["gold"], house_count]

func _set_status(message: String) -> void:
	if status_label:
		status_label.text = message
