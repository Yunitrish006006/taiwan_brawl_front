extends RefCounted
# Authored geometry in metres; every prop is fully modelled for close inspection.
var host: Node3D
var m: Dictionary
func _init(scene: Node3D) -> void:
	host = scene
	m = scene.mats
func box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, solid := false) -> MeshInstance3D:
	return host._box(parent, pos, size, material, solid)
func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, solid := false) -> MeshInstance3D:
	return host._cylinder(parent, pos, radius, height, material, solid)
func crate(parent: Node3D) -> Node3D:
	# Hollow inside: floor and four collision walls, with independent hinged lid.
	box(parent, Vector3(0, 0.07, 0), Vector3(0.8, 0.12, 0.7), m.dark, true)
	for side in [-1, 1]:
		box(parent, Vector3(side * 0.37, 0.35, 0), Vector3(0.06, 0.6, 0.7), m.wood, true)
		box(parent, Vector3(0, 0.35, side * 0.32), Vector3(0.68, 0.6, 0.06), m.wood, true)
		for level in [0.19, 0.39, 0.59]:
			box(parent, Vector3(0, level, side * 0.355), Vector3(0.81, 0.018, 0.016), m.dark)
			box(parent, Vector3(side * 0.405, level, 0), Vector3(0.016, 0.018, 0.71), m.dark)
		for corner in [-1, 1]:
			box(parent, Vector3(side * 0.36, 0.35, corner * 0.37), Vector3(0.10, 0.72, 0.06), m.light_wood)
			for level in [0.12, 0.57]: box(parent, Vector3(side * 0.36, level, corner * 0.405), Vector3(0.035, 0.035, 0.015), m.metal)
	var lid := Node3D.new()
	parent.add_child(lid)
	lid.position = Vector3(0, 0.68, -0.35)
	for n in 4: box(lid, Vector3(-0.3 + n * 0.2, 0, 0.35), Vector3(0.192, 0.07, 0.74), m.light_wood if n % 2 == 0 else m.wood)
	for z in [0.13, 0.57]: box(lid, Vector3(0, 0.055, z), Vector3(0.85, 0.06, 0.08), m.dark)
	box(lid, Vector3(0, 0.065, 0.71), Vector3(0.13, 0.08, 0.06), m.metal)
	return lid
func barrel(parent: Node3D) -> Node3D:
	cylinder(parent, Vector3(0, 0.48, 0), 0.43, 0.94, m.wood, true)
	for y in [0.10, 0.48, 0.85]: cylinder(parent, Vector3(0, y, 0), 0.445, 0.065, m.metal)
	var lid := Node3D.new()
	parent.add_child(lid)
	lid.position = Vector3(0, 0.97, -0.40)
	cylinder(lid, Vector3(0, 0, 0.40), 0.43, 0.06, m.dark)
	box(lid, Vector3(0, 0.065, 0.40), Vector3(0.35, 0.06, 0.08), m.metal)
	return lid
func grass(parent: Node3D) -> Node3D:
	var clump := Node3D.new()
	parent.add_child(clump)
	for n in 16:
		var blade := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var h := 0.40 + (n % 4) * 0.09
		for point in [Vector3(-0.07, 0, 0), Vector3(0.10, h, 0.06), Vector3(0.07, 0, 0), Vector3(0.07, 0, 0), Vector3(0.10, h, 0.06), Vector3(-0.07, 0, 0)]: st.add_vertex(point)
		st.generate_normals()
		blade.mesh = st.commit()
		blade.material_override = m.leaf if n % 2 == 0 else m.light_leaf
		clump.add_child(blade)
		blade.position = Vector3(sin(n * 2.3) * 0.34, 0, cos(n * 2.3) * 0.34)
		blade.rotation.y = n * 2.3
	return clump
func loot(parent: Node3D, index: int) -> Node3D:
	var item := Node3D.new()
	parent.add_child(item)
	item.position.y = 0.22
	if index == 4: item.position.y = 1.02
	elif index == 3: item.position.y = 0.07
	if index % 3 == 0:
		for x in [-0.08, 0.08]:
			var rod := cylinder(item, Vector3(x, 0.07, 0), 0.035, 0.32, m.metal)
			rod.rotation.x = PI / 2
	elif index % 3 == 1:
		cylinder(item, Vector3(0, 0.12, 0), 0.07, 0.22, m.glass)
		cylinder(item, Vector3(0, 0.25, 0), 0.035, 0.06, m.dark)
	else:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.08
		torus.outer_radius = 0.16
		torus.rings = 12
		torus.ring_segments = 6
		var rope := MeshInstance3D.new()
		rope.mesh = torus
		rope.material_override = m.rope
		item.add_child(rope)
	item.hide()
	return item
func palm(pos: Vector3) -> void:
	cylinder(host, pos + Vector3(0, 1.65, 0), 0.19, 3.3, m.wood, true)
	for i in 11: cylinder(host, pos + Vector3(0, 0.18 + i * 0.29, 0), 0.198 - i * 0.004, 0.045, m.light_wood)
	for i in 3: cylinder(host, pos + Vector3(sin(i * 2.1) * 0.23, 3.18, cos(i * 2.1) * 0.23), 0.15, 0.25, m.dark)
	for i in 9:
		var leaf := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for segment in 7:
			var t0 := segment / 7.0
			var t1 := (segment + 1) / 7.0
			var center0 := Vector3(0, sin(t0 * PI) * 0.45 - t0 * t0 * 0.7, t0 * 2.5)
			var center1 := Vector3(0, sin(t1 * PI) * 0.45 - t1 * t1 * 0.7, t1 * 2.5)
			var width := sin(t1 * PI) * 0.40 + 0.015
			for side in [-1, 1]:
				var edge := center1 + Vector3(side * width, -0.07, -0.10)
				for vertex in [center0, edge, center1, center0, center1, edge]: st.add_vertex(vertex)
		st.generate_normals()
		leaf.mesh = st.commit()
		leaf.material_override = (m.leaf if i % 2 == 0 else m.light_leaf).duplicate()
		host.add_child(leaf)
		leaf.position = pos + Vector3(0, 3.4, 0)
		leaf.rotation.y = i * TAU / 9
		host.occluders.append(leaf)
func shed() -> void:
	for x in [3.0, 7.0]:
		for z in [-3.0, 1.0]:
			box(host, Vector3(x, 1.5, z), Vector3(0.22, 3, 0.22), m.wood, true)
			box(host, Vector3(x, 0.15, z), Vector3(0.32, 0.3, 0.32), m.metal)
		box(host, Vector3(x, 2.85, -1), Vector3(0.22, 0.22, 4.3), m.dark)
	for z in [-3.0, 1.0]:
		box(host, Vector3(5, 2.85, z), Vector3(4.4, 0.22, 0.22), m.dark)
		for side in [-1, 1]:
			var brace := box(host, Vector3(5 + side * 1.65, 2.5, z), Vector3(0.13, 0.9, 0.13), m.light_wood)
			brace.rotation.z = -side * PI / 4
	for side in [-1, 1]:
		for n in 12:
			var roof := box(host, Vector3(5 + side * 1.2, 3.35, -3.25 + n * 0.41), Vector3(2.52, 0.10, 0.395), m.roof if n % 3 else m.metal)
			roof.rotation.z = -side * 0.23
			roof.material_override = roof.material_override.duplicate()
			host.occluders.append(roof)
	box(host, Vector3(5, 3.67, -1), Vector3(0.14, 0.13, 5), m.dark)
	var wall := box(host, Vector3(5, 1, -3), Vector3(4, 2, 0.2), m.wood, true)
	for n in 12: box(host, Vector3(3.16 + n * 0.33, 1, -2.88), Vector3(0.015, 2, 0.02), m.dark)
	for y in [0.3, 1.1, 1.9]: box(host, Vector3(6.3, y, -2.4), Vector3(1.1, 0.1, 0.6), m.dark, true)
	for x in [5.8, 6.8]: box(host, Vector3(x, 1.1, -2.2), Vector3(0.08, 2.2, 0.08), m.metal)
	for x in [5.9, 6.25, 6.6]: cylinder(host, Vector3(x, 1.29, -2.4), 0.10, 0.26, m.glass)
func cart(pos: Vector3) -> void:
	box(host, pos + Vector3(0, 0.65, 0), Vector3(1.6, 0.18, 1.2), m.dark, true)
	for n in 6: box(host, pos + Vector3(-0.65 + n * 0.26, 0.76, 0), Vector3(0.25, 0.05, 1.18), m.light_wood)
	for x in [-0.75, 0.75]:
		for y in [0.84, 1.04]: box(host, pos + Vector3(x, y, 0), Vector3(0.10, 0.17, 1.2), m.wood, true)
		for z in [-0.50, 0.50]: box(host, pos + Vector3(x, 0.95, z), Vector3(0.12, 0.65, 0.08), m.metal)
		for z in [-0.4, 0.4]:
			var wheel := cylinder(host, pos + Vector3(x, 0.30, z), 0.3, 0.18, m.dark)
			wheel.rotation.z = PI / 2
			var hub := cylinder(host, pos + Vector3(x * 1.14, 0.30, z), 0.15, 0.035, m.metal)
			hub.rotation.z = PI / 2
	for x in [-0.5, 0.5]: box(host, pos + Vector3(x, 0.9, 0.95), Vector3(0.08, 0.08, 0.9), m.metal)
	box(host, pos + Vector3(0, 0.9, 1.40), Vector3(1.1, 0.13, 0.13), m.dark)
