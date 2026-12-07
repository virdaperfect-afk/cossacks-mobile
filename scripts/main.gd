extends Node3D

const MAP_SIZE := 80.0
const MOVE_SPEED := 5.0

var camera: Camera3D
var selected_units: Array[Node3D] = []
var units: Array[Node3D] = []
var dragging_camera := false
var last_pointer := Vector2.ZERO
var touch_start := Vector2.ZERO
var touch_moved := false
var status_label: Label

func _ready() -> void:
	_build_world()
	_build_camera()
	_build_ui()
	_spawn_unit(Vector3(-3, 0.65, 0), Color(0.20, 0.48, 0.95))
	_spawn_unit(Vector3(-1, 0.65, 1), Color(0.20, 0.48, 0.95))
	_spawn_unit(Vector3(1, 0.65, 0), Color(0.20, 0.48, 0.95))
	_spawn_unit(Vector3(3, 0.65, 1), Color(0.20, 0.48, 0.95))
	_update_status("Коснись отряда, затем коснись земли для приказа. Перетаскивай пустое место для движения камеры.")

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.88)
	env.ambient_light_energy = 0.7
	environment.environment = env
	add_child(environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.15
	add_child(sun)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(MAP_SIZE, MAP_SIZE)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.43, 0.25)
	mat.roughness = 1.0
	mesh.material_override = mat
	ground.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(MAP_SIZE, 0.2, MAP_SIZE)
	shape.shape = box
	shape.position.y = -0.1
	ground.add_child(shape)
	add_child(ground)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 22, 24)
	camera.rotation_degrees = Vector3(-42, 0, 0)
	camera.current = true
	camera.fov = 55
	add_child(camera)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(430, 72)
	layer.add_child(panel)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.text = "Cossacks Mobile"
	panel.add_child(status_label)

func _spawn_unit(at: Vector3, unit_color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.name = "Infantry"
	var visual := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.3
	visual.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = unit_color
	material.roughness = 0.82
	visual.material_override = material
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.35
	capsule_shape.height = 1.35
	collision.shape = capsule_shape
	body.add_child(collision)
	body.set_meta("is_unit", true)
	add_child(body)
	units.append(body)

func _process(delta: float) -> void:
	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_A): direction.x -= 1
	if Input.is_key_pressed(KEY_D): direction.x += 1
	if Input.is_key_pressed(KEY_W): direction.z -= 1
	if Input.is_key_pressed(KEY_S): direction.z += 1
	if direction.length() > 0:
		camera.position += direction.normalized() * 14.0 * delta
	for unit in selected_units:
		if is_instance_valid(unit):
			var target: Vector3 = unit.get_meta("move_target", unit.global_position)
			unit.global_position = unit.global_position.move_toward(target, MOVE_SPEED * delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.position.y = maxf(8.0, camera.position.y - 2.0)
			camera.position.z = maxf(8.0, camera.position.z - 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.position.y = minf(42.0, camera.position.y + 2.0)
			camera.position.z = minf(48.0, camera.position.z + 2.0)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging_camera = event.pressed
			last_pointer = event.position
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_select_at(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_move_selected(event.position)
	elif event is InputEventMouseMotion and dragging_camera:
		var delta := event.position - last_pointer
		camera.position.x -= delta.x * 0.035
		camera.position.z -= delta.y * 0.035
		last_pointer = event.position
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			last_pointer = event.position
			touch_moved = false
		elif not touch_moved:
			_handle_touch_tap(event.position)
	elif event is InputEventScreenDrag:
		if event.index == 0:
			var delta := event.position - last_pointer
			if delta.length() > 4: touch_moved = true
			camera.position.x -= delta.x * 0.035
			camera.position.z -= delta.y * 0.035
			last_pointer = event.position

func _raycast_at(screen_position: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0)
	return get_world_3d().direct_space_state.intersect_ray(query)

func _handle_touch_tap(screen_position: Vector2) -> void:
	var hit := _raycast_at(screen_position)
	if hit and hit.collider is Node and hit.collider.get_meta("is_unit", false):
		_select_at(screen_position)
	elif not selected_units.is_empty():
		_move_selected(screen_position)
	else:
		_update_status("Сначала коснись своего отряда, затем коснись места назначения.")

func _select_at(screen_position: Vector2) -> void:
	var hit := _raycast_at(screen_position)
	if hit and hit.collider is Node and hit.collider.get_meta("is_unit", false):
		var unit: Node3D = hit.collider
		if not Input.is_key_pressed(KEY_SHIFT):
			_clear_selection()
		if not selected_units.has(unit):
			selected_units.append(unit)
			_set_unit_selected(unit, true)
		_update_status("Выбрано юнитов: %d. Отдай приказ перемещения." % selected_units.size())
	else:
		_clear_selection()

func _move_selected(screen_position: Vector2) -> void:
	if selected_units.is_empty(): return
	var hit := _raycast_at(screen_position)
	if hit.is_empty(): return
	var point: Vector3 = hit.position
	for i in selected_units.size():
		var offset := Vector3(float(i % 3) * 1.2, 0, float(i / 3) * 1.2)
		selected_units[i].set_meta("move_target", point + offset)
	_update_status("Приказ отдан. Отрядов в движении: %d" % selected_units.size())

func _clear_selection() -> void:
	for unit in selected_units:
		if is_instance_valid(unit):
			_set_unit_selected(unit, false)
	selected_units.clear()

func _set_unit_selected(unit: Node3D, enabled: bool) -> void:
	var visual := unit.get_child(0) as MeshInstance3D
	var mat := visual.material_override as StandardMaterial3D
	mat.albedo_color = Color(1.0, 0.78, 0.22) if enabled else Color(0.20, 0.48, 0.95)

func _update_status(message: String) -> void:
	if status_label:
		status_label.text = "COSSACKS MOBILE  |  " + message
