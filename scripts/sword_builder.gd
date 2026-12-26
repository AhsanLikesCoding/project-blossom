extends RefCounted

# Builds a high-quality beveled double-edged greatsword inspired by Sif's Greatsword of Artorias.
# Oriented sideways along +X so the fox grips the leather handle cleanly in its mouth.

static func build_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Cross-section stations along +X (0.20 = right after crossguard -> 2.38 = razor tip).
	var stations := [
		{"x": 0.20, "w": 0.145, "t": 0.036, "f": 0.016, "u": 0.00},
		{"x": 0.34, "w": 0.130, "t": 0.034, "f": 0.012, "u": 0.07},
		{"x": 0.65, "w": 0.118, "t": 0.031, "f": 0.011, "u": 0.22},
		{"x": 1.15, "w": 0.112, "t": 0.028, "f": 0.010, "u": 0.45},
		{"x": 1.62, "w": 0.104, "t": 0.024, "f": 0.012, "u": 0.66},
		{"x": 1.96, "w": 0.088, "t": 0.019, "f": 0.015, "u": 0.81},
		{"x": 2.22, "w": 0.048, "t": 0.011, "f": 0.010, "u": 0.93},
		{"x": 2.40, "w": 0.004, "t": 0.002, "f": 0.002, "u": 1.00},
	]

	# 8-vertex beveled diamond profile with recessed fuller groove on top (+Y) & bottom (-Y):
	# [0]=back edge(-Z), [1]=top flat(-Z), [2]=top fuller center, [3]=top flat(+Z),
	# [4]=front edge(+Z), [5]=bot flat(+Z), [6]=bot fuller center, [7]=bot flat(-Z)
	var uvs_y := [0.0, 0.28, 0.50, 0.72, 1.0, 0.72, 0.50, 0.28]

	var grid: Array = []
	var uv_grid: Array = []
	for s in stations:
		var x: float = s["x"]
		var w: float = s["w"]
		var t: float = s["t"]
		var f: float = s["f"]
		var ux: float = s["u"]
		var fw := w * 0.28
		grid.append([
			Vector3(x, 0.0, -w),
			Vector3(x, t, -fw),
			Vector3(x, f, 0.0),
			Vector3(x, t, fw),
			Vector3(x, 0.0, w),
			Vector3(x, -t, fw),
			Vector3(x, -f, 0.0),
			Vector3(x, -t, -fw),
		])
		var ur: Array[Vector2] = []
		for uy in uvs_y:
			ur.append(Vector2(ux, uy))
		uv_grid.append(ur)

	# Flat-faceted bevel quads so sharpened edges flash crisply in sunlight!
	for i in range(stations.size() - 1):
		var r0: Array = grid[i]
		var r1: Array = grid[i + 1]
		var u0: Array = uv_grid[i]
		var u1: Array = uv_grid[i + 1]
		for k in range(8):
			var kn := (k + 1) % 8
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[kn]
			var c: Vector3 = r1[kn]
			var d: Vector3 = r1[k]

			var n := (b - a).cross(c - a).normalized()
			st.set_normal(n)
			st.set_uv(u0[k]); st.add_vertex(a)
			st.set_uv(u1[kn]); st.add_vertex(c)
			st.set_uv(u0[kn]); st.add_vertex(b)

			st.set_uv(u0[k]); st.add_vertex(a)
			st.set_uv(u1[k]); st.add_vertex(d)
			st.set_uv(u1[kn]); st.add_vertex(c)

	return st.commit()


static func build_guard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Ornate winged gothic crossguard sweeping outward along ±Z and slightly forward toward +X.
	var stations := [
		{"z": -0.34, "x": 0.25, "hx": 0.025, "hy": 0.026},
		{"z": -0.24, "x": 0.22, "hx": 0.040, "hy": 0.044},
		{"z": -0.10, "x": 0.19, "hx": 0.052, "hy": 0.062},
		{"z":  0.00, "x": 0.185, "hx": 0.064, "hy": 0.072},
		{"z":  0.10, "x": 0.19, "hx": 0.052, "hy": 0.062},
		{"z":  0.24, "x": 0.22, "hx": 0.040, "hy": 0.044},
		{"z":  0.34, "x": 0.25, "hx": 0.025, "hy": 0.026},
	]
	var grid: Array = []
	for s in stations:
		var z: float = s["z"]
		var x: float = s["x"]
		var hx: float = s["hx"]
		var hy: float = s["hy"]
		grid.append([
			Vector3(x + hx, 0.0, z),
			Vector3(x, hy, z),
			Vector3(x - hx, 0.0, z),
			Vector3(x, -hy, z),
		])

	for i in range(stations.size() - 1):
		var r0: Array = grid[i]
		var r1: Array = grid[i + 1]
		for k in range(4):
			var kn := (k + 1) % 4
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[kn]
			var c: Vector3 = r1[kn]
			var d: Vector3 = r1[k]
			var n := (b - a).cross(c - a).normalized()
			st.set_normal(n)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)

	# Cap ends so guard is solid.
	var c0 := Vector3(0.25, 0.0, -0.36)
	var r_start: Array = grid[0]
	for k in range(4):
		var kn := (k + 1) % 4
		var p_k: Vector3 = r_start[k]
		var p_kn: Vector3 = r_start[kn]
		var n := (p_k - c0).cross(p_kn - c0).normalized()
		st.set_normal(n); st.add_vertex(c0); st.add_vertex(p_kn); st.add_vertex(p_k)

	var ce := Vector3(0.25, 0.0, 0.36)
	var r_end: Array = grid[grid.size() - 1]
	for k in range(4):
		var kn := (k + 1) % 4
		var p_k: Vector3 = r_end[k]
		var p_kn: Vector3 = r_end[kn]
		var n := (p_kn - ce).cross(p_k - ce).normalized()
		st.set_normal(n); st.add_vertex(ce); st.add_vertex(p_k); st.add_vertex(p_kn)

	return st.commit()


static func equip_on_pivot(sword_pivot: Node3D, steel_mat: Material, guard_mat: Material, gold_mat: Material, grip_mat: Material) -> void:
	if not sword_pivot:
		return
	# Hide primitive placeholder meshes cleanly.
	for child in sword_pivot.get_children():
		if child is Node3D:
			(child as Node3D).visible = false

	# Seamless beveled blade.
	var blade := MeshInstance3D.new()
	blade.name = "RemasteredBlade"
	blade.mesh = build_blade_mesh()
	blade.material_override = steel_mat
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sword_pivot.add_child(blade)

	# Swept gothic crossguard.
	var guard := MeshInstance3D.new()
	guard.name = "RemasteredGuard"
	guard.mesh = build_guard_mesh()
	guard.material_override = guard_mat
	guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sword_pivot.add_child(guard)

	# Gold ricasso collar locking blade into guard.
	var collar := MeshInstance3D.new()
	collar.name = "RicassoCollar"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 0.088, 0.24)
	collar.mesh = cm
	collar.position = Vector3(0.23, 0.0, 0.0)
	collar.material_override = gold_mat
	sword_pivot.add_child(collar)

	# Leather-wrapped grip.
	var grip := MeshInstance3D.new()
	grip.name = "RemasteredGrip"
	var gm := CylinderMesh.new()
	gm.top_radius = 0.028
	gm.bottom_radius = 0.031
	gm.height = 0.48
	gm.radial_segments = 12
	grip.mesh = gm
	grip.rotation.z = PI * 0.5
	grip.position = Vector3(-0.06, 0.0, 0.0)
	grip.material_override = grip_mat
	sword_pivot.add_child(grip)

	# Sculpted gold wrap rings along the leather grip.
	for rx in [-0.24, -0.14, -0.04, 0.06, 0.14]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.036
		rm.bottom_radius = 0.036
		rm.height = 0.022
		rm.radial_segments = 12
		ring.mesh = rm
		ring.rotation.z = PI * 0.5
		ring.position = Vector3(rx, 0.0, 0.0)
		ring.material_override = gold_mat
		sword_pivot.add_child(ring)

	# Faceted teardrop pommel with gold collar.
	var pommel := MeshInstance3D.new()
	pommel.name = "RemasteredPommel"
	var pm := SphereMesh.new()
	pm.radius = 0.058
	pm.height = 0.116
	pm.radial_segments = 10
	pm.rings = 6
	pommel.mesh = pm
	pommel.scale = Vector3(1.22, 0.96, 0.96)
	pommel.position = Vector3(-0.33, 0.0, 0.0)
	pommel.material_override = gold_mat
	sword_pivot.add_child(pommel)
