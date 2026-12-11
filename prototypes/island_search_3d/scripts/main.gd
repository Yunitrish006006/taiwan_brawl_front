extends Node3D
const RunState = preload("res://scripts/run_state.gd")
const Controls = preload("res://scripts/controls.gd")
var run_state := RunState.new()
var player: CharacterBody3D
var camera: Camera3D
var controls: Control
var heading := 0.4
var pitch := -0.12
var spots: Array[Dictionary] = []
var target := -1
var cart_position := Vector3(-5, 0, 3)
var status: Label
var hint: Label
var action: Button
var result_panel: PanelContainer
var result_label: Label
var occluders: Array[MeshInstance3D] = []
var water: MeshInstance3D
var elapsed := 0.0
var fps_sum := 0.0
var fps_samples := 0
var fps_min := 9999.0
var mats: Dictionary = {}

func _ready() -> void:
	_build_materials()
	_build_world()
	_build_player()
	_build_ui()
	_update_status()

func _material(color: Color, textured := true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if textured:
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 82
		for y in 32:
			for x in 32:
				var tone := 1.0
				if rng.randf() < 0.055: tone = 0.91
				img.set_pixel(x, y, color * tone)
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
	else: mat.albedo_color = color
	return mat

func _build_materials() -> void:
	for key in ["sand", "wood", "dark", "leaf", "metal", "shirt", "skin", "shore", "water"]:
		var colors := {"sand": Color("bca77d"), "wood": Color("92633e"), "dark": Color("483e36"), "leaf": Color("517a42"), "metal": Color("526c70"), "shirt": Color("d77b48"), "skin": Color("e6b98a"), "shore": Color("a4b9a0"), "water": Color("438e99")}
		mats[key] = _material(colors[key])

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, solid := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material
	parent.add_child(mesh)
	mesh.position = pos
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collision.shape = box
		mesh.add_child(body)
		body.add_child(collision)
	return mesh

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, solid := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius * 0.9
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 8
	mesh.mesh = cylinder
	mesh.material_override = material
	parent.add_child(mesh)
	mesh.position = pos
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		collision.shape = shape
		mesh.add_child(body)
		body.add_child(collision)
	return mesh

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("92bec6")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("c4d5cf")
	settings.ambient_light_energy = 0.3
	env.environment = settings
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color("fff1db")
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, Vector3(0, -0.3, 26.5), Vector3(120, 0.6, 70), mats.sand, true)
	water = _box(self, Vector3(0, -0.18, -38.5), Vector3(120, 0.15, 60), mats.water)
	_box(self, Vector3(0, -0.10, -8.4), Vector3(120, 0.04, 0.8), mats.shore)
	for z in [-8.6, -9.2, -10.5]:
		_box(self, Vector3(0, -0.07, z), Vector3(120, 0.025, 0.10), _material(Color("b1d3c5"), false))
	# Invisible perimeter stops the prototype leaving its authored terrain.
	for data in [[Vector3(-11, 1, 0), Vector3(0.3, 3, 17)], [Vector3(11, 1, 0), Vector3(0.3, 3, 17)], [Vector3(0, 1, -8), Vector3(22, 3, 0.3)], [Vector3(0, 1, 8.5), Vector3(22, 3, 0.3)]]:
		var wall := _box(self, data[0], data[1], mats.sand, true)
		wall.visible = false
	# Warehouse has full geometry, separate collisions and a fading roof.
	for x in [3.0, 7.0]:
		for z in [-3.0, 1.0]:
			_box(self, Vector3(x, 1.5, z), Vector3(0.22, 3, 0.22), mats.wood, true)
	var roof := _box(self, Vector3(5, 3.1, -1), Vector3(4.8, 0.25, 4.8), mats.wood)
	roof.material_override = roof.material_override.duplicate()
	occluders.append(roof)
	_box(self, Vector3(5, 1, -3), Vector3(4, 2, 0.2), mats.wood, true)
	for y in [0.3, 1.1, 1.9]:
		_box(self, Vector3(6.3, y, -2.4), Vector3(1.1, 0.1, 0.6), mats.dark, true)
	for position in [Vector3(-7, 0, -4), Vector3(-3, 0, -6), Vector3(8.5, 0, 4.5)]:
		_palm(position)
	# Small land-side jetty detail, inaccessible water remains outside bounds.
	for z in range(5):
		_box(self, Vector3(-6, 0.04, -7.5 + z * 0.42), Vector3(2.6, 0.10, 0.38), mats.wood)
	# Low perimeter fencing makes the walkable boundary visible.
	for x in range(-10, 11, 2):
		_box(self, Vector3(x, 0.4, 8.1), Vector3(0.13, 0.8, 0.13), mats.wood)
	_box(self, Vector3(0, 0.5, 8.1), Vector3(20, 0.10, 0.10), mats.wood)
	for side in [-10.6, 10.6]:
		for z in range(-7, 9, 2):
			_box(self, Vector3(side, 0.4, z), Vector3(0.13, 0.8, 0.13), mats.wood)
		_box(self, Vector3(side, 0.5, 0.5), Vector3(0.10, 0.10, 15), mats.wood)
	_build_cart()
	var positions := [Vector3(4, 0, -1), Vector3(0, 0, -5.5), Vector3(-6, 0, -3), Vector3(1, 0, 3), Vector3(7, 0, 2.5), Vector3(-5, 0, -5.5)]
	var names := ["棚下木箱", "海岸木箱", "椰樹下的包裹", "草叢", "舊桶", "碼頭工具箱"]
	for i in positions.size():
		var root := Node3D.new()
		add_child(root)
		root.position = positions[i]

		_box(root, Vector3(0, 0.07, 0), Vector3(0.8, 0.14, 0.7), mats.wood)
		for side in [-1, 1]:
			_box(root, Vector3(side * 0.38, 0.35, 0), Vector3(0.08, 0.6, 0.7), mats.wood, true)
			_box(root, Vector3(0, 0.35, side * 0.32), Vector3(0.7, 0.6, 0.06), mats.wood, true)
		var lid := Node3D.new()
		root.add_child(lid)
		lid.position = Vector3(0, 0.68, -0.35)
		_box(lid, Vector3(0, 0, 0.35), Vector3(0.82, 0.08, 0.72), mats.wood, true)
		var item := _box(root, Vector3(0, 0.2, 0), Vector3(0.25, 0.2, 0.25), mats.metal)
		item.visible = false
		spots.append({"id": RunState.SPOT_IDS[i], "position": positions[i], "lid": lid, "item": item, "opened": false, "has_item": true})

	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	for i in 45:
		var pos := Vector3(rng.randf_range(-10, 10), 0.035, rng.randf_range(-7, 8))
		_box(self, pos, Vector3(0.13, 0.06, 0.18), mats.shore)

func _palm(pos: Vector3) -> void:
	_cylinder(self, pos + Vector3(0, 1.65, 0), 0.19, 3.3, mats.wood, true)
	for i in 7:
		var leaf := MeshInstance3D.new()
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var vertices := [Vector3(0, 0, 0), Vector3(-0.38, 0.12, 1.1), Vector3(0, -0.4, 2.6), Vector3(0.38, 0.12, 1.1)]
		for index in [0, 2, 1, 0, 3, 2, 0, 1, 2, 0, 2, 3]:
			surface.add_vertex(vertices[index])
		surface.generate_normals()
		leaf.mesh = surface.commit()
		leaf.material_override = mats.leaf.duplicate()
		add_child(leaf)
		leaf.position = pos + Vector3(0, 3.35, 0)
		leaf.rotation.y = i * TAU / 7
		occluders.append(leaf)

func _build_cart() -> void:
	_box(self, cart_position + Vector3(0, 0.65, 0), Vector3(1.6, 0.18, 1.2), mats.wood, true)
	for x in [-0.75, 0.75]:
		_box(self, cart_position + Vector3(x, 0.95, 0), Vector3(0.1, 0.5, 1.2), mats.wood, true)
		for z in [-0.4, 0.4]:
			var wheel := _cylinder(self, cart_position + Vector3(x, 0.30, z), 0.3, 0.18, mats.dark)
			wheel.rotation.z = PI / 2
	_box(self, cart_position + Vector3(0, 0.9, 1.0), Vector3(1, 0.1, 0.1), mats.metal)

func _build_player() -> void:
	player = CharacterBody3D.new()
	add_child(player)
	player.position = Vector3(-3.3, 0.1, 3)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.5
	collider.shape = shape
	collider.position.y = 0.75
	player.add_child(collider)
	_box(player, Vector3(0, 0.85, 0), Vector3(0.5, 0.65, 0.32), mats.shirt)
	_box(player, Vector3(0, 1.4, 0), Vector3(0.38, 0.4, 0.38), mats.skin)
	_box(player, Vector3(0, 1.65, 0), Vector3(0.58, 0.10, 0.58), mats.wood)
	_box(player, Vector3(0, 0.9, 0.25), Vector3(0.43, 0.5, 0.22), mats.leaf)
	for x in [-0.15, 0.15]: _box(player, Vector3(x, 0.3, 0), Vector3(0.18, 0.6, 0.24), mats.dark)
	for child in player.get_children():
		if child is MeshInstance3D: child.visible = false
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 75
	camera.far = 160
	add_child(camera)
	camera.current = true
	_update_camera()

func _label(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f8efcf"))
	label.add_theme_color_override("font_shadow_color", Color("183637"))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	controls = Controls.new()
	var ui_theme := Theme.new()
	ui_theme.default_font = load("res://assets/NotoSansCJKtc-Regular.otf")
	controls.theme = ui_theme
	layer.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.action_requested.connect(_interact)
	var title := _label("島嶼時光  /  海岸搜尋", 28)
	controls.add_child(title)
	title.position = Vector2(28, 20)
	status = _label("", 21)
	controls.add_child(status)
	status.position = Vector2(28, 60)
	var instructions := _label("左側移動 · 右側拖曳轉視角\n獨立試玩版 · 離開不保存", 18)
	controls.add_child(instructions)
	instructions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	instructions.offset_left = -375
	instructions.offset_right = -24
	instructions.offset_top = 24
	instructions.offset_bottom = 80
	hint = _label("", 23)
	controls.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -310
	hint.offset_right = 310
	hint.offset_top = -80
	hint.offset_bottom = -35
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action = Button.new()
	action.text = "互動"
	action.add_theme_font_size_override("font_size", 24)
	controls.add_child(action)
	action.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	action.offset_left = -260
	action.offset_top = -125
	action.offset_right = -30
	action.offset_bottom = -35
	action.pressed.connect(_interact)
	result_panel = PanelContainer.new()
	controls.add_child(result_panel)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.offset_left = -290
	result_panel.offset_right = 290
	result_panel.offset_top = -140
	result_panel.offset_bottom = 140
	var column := VBoxContainer.new()
	result_panel.add_child(column)
	result_label = _label("", 26)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result_label)
	var restart := Button.new()
	restart.text = "再探索一次"
	restart.custom_minimum_size.y = 65
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	column.add_child(restart)
	result_panel.hide()

func _physics_process(delta: float) -> void:
	if result_panel.visible: return
	var motion: Vector2 = controls.move_vector
	motion += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	motion = motion.limit_length()
	heading += controls.orbit_delta
	pitch = clampf(pitch + controls.pitch_delta, -1.25, 1.1)
	controls.orbit_delta = 0
	controls.pitch_delta = 0
	var forward := Vector3(-sin(heading), 0, -cos(heading))
	var right := Vector3(cos(heading), 0, -sin(heading))
	var direction := right * motion.x - forward * motion.y
	player.velocity.x = direction.x * 3.2
	player.velocity.z = direction.z * 3.2
	player.velocity.y -= 18 * delta
	player.rotation.y = heading
	player.move_and_slide()
	_update_camera()
	_update_target()

func _update_camera() -> void:
	camera.position = player.position + Vector3(0, 1.55, 0)
	camera.rotation = Vector3(pitch, heading, 0)

func _reachable(pos: Vector3) -> bool:
	var offset := pos - player.position
	offset.y = 0
	if offset.length() > 1.8: return false
	if offset.length() > 0.65 and (-player.global_basis.z).dot(offset.normalized()) < 0.3: return false
	var start := player.position + Vector3(0, 1.2, 0)
	var end := pos + Vector3(0, 1.2, 0)
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _update_target() -> void:
	target = -1
	action.disabled = false
	action.text = "互動"
	var origin := camera.global_position
	var direction := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.3)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var point: Vector3 = hit.position
	if point.distance_to(cart_position + Vector3(0, 0.7, 0)) < 1.5:
		target = -2
		return
	for i in spots.size():
		var spot := spots[i]
		if point.distance_to(spot.position + Vector3(0, 0.4, 0)) < 0.7:
			target = i
			return

func _interact() -> void:
	_update_target()
	if target == -2:
		var count := run_state.unload()
		hint.text = "已卸下 %d 件物品" % count
		if run_state.complete():
			result_label.text = "探索完成！\n已交付 %d / %d 件物品" % [run_state.delivered.size(), RunState.SPOT_IDS.size()]
			result_panel.show()
	elif target >= 0:
		var spot := spots[target]
		if not spot.opened:
			spot.opened = true
			create_tween().tween_property(spot.lid, "rotation:x", -1.8, 0.45)
			if spot.has_item: spot.item.visible = true
			run_state.search(spot.id)
			hint.text = ""
		elif spot.has_item and spot.item.visible:
			if run_state.pickup(spot.id):
				spot.item.hide()
				hint.text = "已收進背包"
			else:
				hint.text = "背包已滿"
	_update_status()

func _update_status() -> void:
	status.text = "背包 %d / 6" % run_state.bag.size()

func _process(delta: float) -> void:
	elapsed += delta
	water.position.y = -0.18 + sin(elapsed * 0.8) * 0.025
	if elapsed > 3:
		var fps := float(Engine.get_frames_per_second())
		fps_sum += fps
		fps_samples += 1
		fps_min = minf(fps_min, fps)
	if int(elapsed) % 60 == 0 and elapsed - delta < floor(elapsed) and fps_samples > 0:
		print("PERF seconds=", int(elapsed), " average_fps=", fps_sum / fps_samples, " min_fps=", fps_min)
