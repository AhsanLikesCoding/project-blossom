@tool
extends Node3D

@export_group("Terrain")
@export var terrain_size: float = 840.0
@export_range(16, 320, 8) var subdivisions: int = 256
@export var max_height: float = 16.0
@export var mid_hill_height: float = 24.0
@export var mountain_height: float = 72.0
@export var valley_radius: float = 250.0
@export var noise_frequency: float = 0.008
@export var seed_value: int = 42

@export_group("Grass")
@export_range(0.5, 5.0, 0.05) var grass_spacing: float = 1.56
@export_range(1, 16, 1) var grass_blades_per_tuft: int = 12
@export var grass_blade_height: float = 1.08
@export var grass_blade_width: float = 0.28
@export_range(0.0, 1.0) var min_slope_normal_y: float = 0.80
@export_range(0.0, 1.0) var wind_strength: float = 0.30
@export_range(0.0, 5.0) var wind_speed: float = 1.65
@export_enum("Close", "Far", "Too Far") var grass_lod_mode: int = 1
@export var grass_fade_start: float = 42.0
@export var grass_fade_end: float = 78.0
@export_range(2, 16, 1) var grass_chunks_per_side: int = 12

@export_group("Trees")
@export_range(0, 3000, 10) var tree_count: int = 1650
@export var tree_clearing_radius: float = 13.0
@export var min_tree_spacing: float = 5.6
@export_range(0.0, 1.0) var blossom_chance: float = 0.0
@export_range(0.0, 1.0) var pine_chance: float = 0.14
@export var tree_lod_distance: float = 115.0
@export var tree_max_distance: float = 480.0

@export_group("World Details")
@export_range(0, 1000, 10) var boulder_count: int = 640
@export_range(0, 1000, 10) var bush_count: int = 680
@export_range(0, 5000, 50) var flower_count: int = 3200
@export_range(0, 220, 2) var log_count: int = 120
@export_range(0, 40, 1) var cloud_count: int = 0

@export_tool_button("Regenerate", "Reload") var regenerate_action: Callable = generate

const TERRAIN_SHADER: Shader = preload("res://shaders/terrain.gdshader")
const GRASS_SHADER: Shader = preload("res://shaders/grass.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/foliage.gdshader")
const STRUCTURE_SHADER: Shader = preload("res://shaders/structure_stylized.gdshader")
const StructureBuilder = preload("res://scripts/structure_builder.gd")
const LootChestScript = preload("res://scripts/loot_chest.gd")
const BonfireScript = preload("res://scripts/bonfire.gd")

var _noise: FastNoiseLite
var _mountain_noise: FastNoiseLite
var _cliff_noise: FastNoiseLite
var _mesh_instance: MeshInstance3D
var _body: StaticBody3D
var _heightmap: PackedFloat32Array
var _hm_verts: int = 0
var _hm_half: float = 0.0
var _grass_material: ShaderMaterial = null
var _grass_trail_pos: Vector3 = Vector3(0.0, -999.0, 0.0)
var _grass_trail_pos2: Vector3 = Vector3(0.0, -999.0, 0.0)
var _hm_step: float = 1.0


func _ready() -> void:
	generate()


func _process(delta: float) -> void:
	if not _grass_material:
		return
	var players_node := get_parent().get_node_or_null("Players") if get_parent() else null
	var pts: Array[Vector3] = [
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
	]
	if players_node and players_node.get_child_count() > 0:
		var local_player: Node3D = null
		var my_id := multiplayer.get_unique_id() if (multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)) else 1
		local_player = players_node.get_node_or_null(str(my_id)) as Node3D
		if not local_player:
			local_player = players_node.get_child(0) as Node3D
		var p0 := local_player.global_position
		pts[0] = p0
		if _grass_trail_pos.y < -500.0 or _grass_trail_pos.distance_to(p0) > 12.0:
			_grass_trail_pos = p0
			_grass_trail_pos2 = p0
		else:
			# Two gentle lag points behind your paws so bent grass visibly springs back upright!
			_grass_trail_pos = _grass_trail_pos.lerp(p0, clampf(4.8 * delta, 0.0, 1.0))
			_grass_trail_pos2 = _grass_trail_pos2.lerp(_grass_trail_pos, clampf(3.2 * delta, 0.0, 1.0))
		pts[1] = _grass_trail_pos
		pts[2] = _grass_trail_pos2
		for ch in players_node.get_children():
			if ch != local_player and ch is Node3D:
				pts[3] = (ch as Node3D).global_position
				break
	_grass_material.set_shader_parameter("trampler_pos", pts)


func generate() -> void:
	_setup_noise()
	_clear_generated()

	var terrain_mesh := _build_terrain_mesh()
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = TERRAIN_SHADER

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "TerrainMesh"
	_mesh_instance.mesh = terrain_mesh
	_mesh_instance.material_override = terrain_material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh_instance)

	_body = StaticBody3D.new()
	_body.name = "TerrainBody"
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = terrain_mesh.create_trimesh_shape()
	_body.add_child(collision)
	add_child(_body)

	_build_grass()
	set_grass_lod(grass_lod_mode)
	_build_trees()
	_build_boulders()
	_build_bushes()
	_build_flowers()
	_build_logs()
	_build_structures()
	_build_kingdoms_and_graves()
	_build_clouds()


func _setup_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = seed_value
	_noise.frequency = noise_frequency
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.fractal_lacunarity = 2.0
	_noise.fractal_gain = 0.45

	_mountain_noise = FastNoiseLite.new()
	_mountain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountain_noise.seed = seed_value + 202
	_mountain_noise.frequency = 0.0085
	_mountain_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_mountain_noise.fractal_octaves = 5
	_mountain_noise.fractal_lacunarity = 2.15
	_mountain_noise.fractal_gain = 0.52

	_cliff_noise = FastNoiseLite.new()
	_cliff_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cliff_noise.seed = seed_value + 509
	_cliff_noise.frequency = 0.018
	_cliff_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_cliff_noise.fractal_octaves = 4


func _clear_generated() -> void:
	for child_name in ["TerrainMesh", "TerrainBody", "GrassChunks", "Trees", "WorldDetails", "Structures", "Landmarks", "Clouds"]:
		var existing := get_node_or_null(child_name)
		if existing:
			remove_child(existing)
			existing.queue_free()


func _sample_height_noise(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x, z)
	var ridge := _noise.get_noise_2d(x * 0.45 + 100.0, z * 0.45 - 70.0)
	var base := (n * 0.65 + ridge * 0.35 + 0.32) * max_height

	var dist := Vector2(x, z).length()

	# High sweeping mid-range hills across the playable land (smoothly kept clear of spawn).
	var mid_hill_mask := smoothstep(20.0, 72.0, dist) * (1.0 - smoothstep(220.0, 360.0, dist))
	var mh_val := _noise.get_noise_2d(x * 0.62 - 80.0, z * 0.62 + 120.0)
	var mid_hills := pow(clampf(mh_val * 0.5 + 0.5, 0.0, 1.0), 1.35) * mid_hill_height * mid_hill_mask

	var cliff_mask := smoothstep(65.0, 240.0, dist)
	var c_val := _cliff_noise.get_noise_2d(x, z)
	var cliff_shelf := smoothstep(0.18, 0.36, c_val) * 14.0 * cliff_mask

	var edge_start := valley_radius
	var edge_end := terrain_size * 0.52
	var m_mask := smoothstep(edge_start, edge_end, dist)
	var m_val := clampf(_mountain_noise.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
	var mountains := pow(m_mask, 1.45) * (0.45 + m_val * 0.95) * mountain_height

	return base + mid_hills + cliff_shelf + mountains


func _get_height(x: float, z: float) -> float:
	if _hm_verts <= 1:
		return _sample_height_noise(x, z)
	var fx := clampf((x + _hm_half) / _hm_step, 0.0, float(_hm_verts - 1) - 0.0001)
	var fz := clampf((z + _hm_half) / _hm_step, 0.0, float(_hm_verts - 1) - 0.0001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var row0 := z0 * _hm_verts
	var row1 := (z0 + 1) * _hm_verts
	var h0 := lerpf(_heightmap[row0 + x0], _heightmap[row0 + x0 + 1], tx)
	var h1 := lerpf(_heightmap[row1 + x0], _heightmap[row1 + x0 + 1], tx)
	return lerpf(h0, h1, tz)


func _get_normal(x: float, z: float) -> Vector3:
	var eps := 0.35
	var h_l := _get_height(x - eps, z)
	var h_r := _get_height(x + eps, z)
	var h_d := _get_height(x, z - eps)
	var h_u := _get_height(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()


func _get_or_create_details_root() -> Node3D:
	var root := get_node_or_null("WorldDetails") as Node3D
	if not root:
		root = Node3D.new()
		root.name = "WorldDetails"
		add_child(root)
	return root


func _build_terrain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := terrain_size * 0.5
	var step := terrain_size / float(subdivisions)
	var verts_per_side := subdivisions + 1

	_hm_verts = verts_per_side
	_hm_half = half
	_hm_step = step
	_heightmap = PackedFloat32Array()
	_heightmap.resize(verts_per_side * verts_per_side)

	for z_i in range(verts_per_side):
		var z := -half + float(z_i) * step
		var v := float(z_i) / float(subdivisions)
		var row := z_i * verts_per_side
		for x_i in range(verts_per_side):
			var x := -half + float(x_i) * step
			var u := float(x_i) / float(subdivisions)
			var y := _sample_height_noise(x, z)
			_heightmap[row + x_i] = y
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(x, y, z))

	for z_i in range(subdivisions):
		for x_i in range(subdivisions):
			var i00 := z_i * verts_per_side + x_i
			var i10 := i00 + 1
			var i01 := i00 + verts_per_side
			var i11 := i01 + 1

			# Clockwise winding for upward (+Y) facing triangles in Godot.
			st.add_index(i00)
			st.add_index(i10)
			st.add_index(i01)

			st.add_index(i10)
			st.add_index(i11)
			st.add_index(i01)

	st.generate_normals()
	return st.commit()


func _build_grass_tuft_mesh(blade_count: int, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var h := grass_blade_height
	var w := grass_blade_width

	for b in range(blade_count):
		var angle := (TAU / float(blade_count)) * float(b) + 0.35
		# Gather blades tightly into fluffy fanning grass-bush clumps.
		var spread := w * (1.35 if blade_count >= 9 else 0.95)
		var ring_factor := 0.20 + 0.80 * float(b % 3) / 2.0
		var radial_offset := blade_rot_offset(angle, spread * ring_factor)
		var blade_rot := Basis(Vector3.UP, angle + float(b % 2) * 0.25)
		var blade_height := h * (0.72 + 0.34 * float(b % 3))
		var arch := blade_height * (0.38 + 0.18 * float(b % 2))

		for s in range(segments):
			var t0 := float(s) / float(segments)
			var t1 := float(s + 1) / float(segments)

			var y0 := blade_height * t0
			var y1 := blade_height * t1
			var curve0 := arch * (t0 * t0)
			var curve1 := arch * (t1 * t1)
			var hw0 := w * 0.5 * (1.0 - t0 * 0.85)
			var hw1 := w * 0.5 * (1.0 - t1 * 0.98)

			var p00 := blade_rot * Vector3(-hw0, y0, curve0) + radial_offset
			var p10 := blade_rot * Vector3(hw0, y0, curve0) + radial_offset
			var p01 := blade_rot * Vector3(-hw1, y1, curve1) + radial_offset
			var p11 := blade_rot * Vector3(hw1, y1, curve1) + radial_offset

			var uv00 := Vector2(0.0, 1.0 - t0)
			var uv10 := Vector2(1.0, 1.0 - t0)
			var uv01 := Vector2(0.0, 1.0 - t1)
			var uv11 := Vector2(1.0, 1.0 - t1)

			var n := blade_rot * Vector3(0.0, 0.35, 1.0).normalized()

			st.set_normal(n)
			st.set_uv(uv00)
			st.add_vertex(p00)
			st.set_normal(n)
			st.set_uv(uv10)
			st.add_vertex(p10)
			st.set_normal(n)
			st.set_uv(uv01)
			st.add_vertex(p01)

			st.set_normal(n)
			st.set_uv(uv10)
			st.add_vertex(p10)
			st.set_normal(n)
			st.set_uv(uv11)
			st.add_vertex(p11)
			st.set_normal(n)
			st.set_uv(uv01)
			st.add_vertex(p01)

	return st.commit()


func blade_rot_offset(angle: float, dist: float) -> Vector3:
	return Vector3(sin(angle) * dist, 0.0, cos(angle) * dist)


func set_grass_lod(mode: int) -> void:
	grass_lod_mode = clampi(mode, 0, 2)
	var lod0_end := 58.0
	var lod1_end := 104.0
	match grass_lod_mode:
		0: # Close
			grass_fade_start = 24.0
			grass_fade_end = 44.0
			lod0_end = 34.0
			lod1_end = 64.0
		1: # Far
			grass_fade_start = 42.0
			grass_fade_end = 78.0
			lod0_end = 58.0
			lod1_end = 104.0
		2: # Too Far
			grass_fade_start = 75.0
			grass_fade_end = 135.0
			lod0_end = 95.0
			lod1_end = 165.0

	var grass_root := get_node_or_null("GrassChunks")
	if not grass_root:
		return
	var updated_mat := false
	for child in grass_root.get_children():
		if not (child is MultiMeshInstance3D):
			continue
		var mmi := child as MultiMeshInstance3D
		if not updated_mat and mmi.material_override is ShaderMaterial:
			var sm := mmi.material_override as ShaderMaterial
			sm.set_shader_parameter("fade_start", grass_fade_start)
			sm.set_shader_parameter("fade_end", grass_fade_end)
			updated_mat = true
		if mmi.name.begins_with("GrassLOD0_"):
			mmi.visibility_range_end = lod0_end
		elif mmi.name.begins_with("GrassLOD1_"):
			mmi.visibility_range_begin = lod0_end
			mmi.visibility_range_end = lod1_end


func _seg_dist_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := maxf(ab.dot(ab), 0.0001)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _path_distance(x: float, z: float) -> float:
	var wp := Vector2(x + sin(z * 0.045) * 4.2, z + cos(x * 0.045) * 4.2)
	var d := 9999.0
	d = minf(d, _seg_dist_2d(wp, Vector2(0.0, 0.0), Vector2(6.0, -8.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(6.0, -8.0), Vector2(0.0, -82.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(0.0, 0.0), Vector2(95.0, -25.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(0.0, 0.0), Vector2(-105.0, 45.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(0.0, 0.0), Vector2(24.0, 56.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(24.0, 56.0), Vector2(58.0, 92.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(6.0, -8.0), Vector2(-72.0, -75.0)))
	d = minf(d, _seg_dist_2d(wp, Vector2(95.0, -25.0), Vector2(132.0, 85.0)))
	return d


func _build_grass() -> void:
	if grass_spacing <= 0.1 or grass_blades_per_tuft <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1337

	# Cover the whole playable valley evenly on a jittered grid so grass connects with zero bald spots.
	var half := minf(terrain_size * 0.42, valley_radius + 35.0)
	var span := half * 2.0
	var chunks := grass_chunks_per_side
	var total_chunks := chunks * chunks
	var chunk_size := span / float(chunks)

	var chunk_transforms: Array = []
	var chunk_custom: Array = []
	chunk_transforms.resize(total_chunks)
	chunk_custom.resize(total_chunks)
	for i in range(total_chunks):
		chunk_transforms[i] = []
		chunk_custom[i] = []

	var cells := int(ceil(span / grass_spacing))
	var jitter := grass_spacing * 0.46

	for gz in range(cells):
		var base_z := -half + (float(gz) + 0.5) * grass_spacing
		for gx in range(cells):
			var base_x := -half + (float(gx) + 0.5) * grass_spacing
			var x := base_x + rng.randf_range(-jitter, jitter)
			var z := base_z + rng.randf_range(-jitter, jitter)

			var normal := _get_normal(x, z)
			if normal.y < min_slope_normal_y:
				continue
			if _path_distance(x, z) < 4.5:
				continue

			var y := _get_height(x, z)
			if y > 36.0:
				continue

			var cx := clampi(int((x + half) / chunk_size), 0, chunks - 1)
			var cz := clampi(int((z + half) / chunk_size), 0, chunks - 1)
			var c_idx := cz * chunks + cx

			var up := Vector3.UP.lerp(normal, 0.45).normalized()
			var yaw := rng.randf_range(0.0, TAU)
			var basis := Basis(Vector3.UP, yaw)
			var tilt_axis := Vector3.UP.cross(up)
			if tilt_axis.length_squared() > 0.0001:
				basis = Basis(tilt_axis.normalized(), acos(clamp(Vector3.UP.dot(up), -1.0, 1.0))) * basis

			var scale_xz := rng.randf_range(0.88, 1.38)
			var scale_y := rng.randf_range(0.75, 1.42)
			basis = basis.scaled(Vector3(scale_xz, scale_y, scale_xz))

			chunk_transforms[c_idx].append(Transform3D(basis, Vector3(x, y - 0.03, z)))
			chunk_custom[c_idx].append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))

	var grass_root := Node3D.new()
	grass_root.name = "GrassChunks"
	add_child(grass_root)

	var grass_material := ShaderMaterial.new()
	grass_material.shader = GRASS_SHADER
	grass_material.set_shader_parameter("wind_strength", wind_strength)
	grass_material.set_shader_parameter("wind_speed", wind_speed)
	grass_material.set_shader_parameter("fade_start", grass_fade_start)
	grass_material.set_shader_parameter("fade_end", grass_fade_end)
	grass_material.set_shader_parameter("trampler_pos", [
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
		Vector3(0.0, -999.0, 0.0),
	])
	_grass_material = grass_material

	# LOD 0: full 12-blade fanning grass-bush clumps near the player.
	var hi_mesh := _build_grass_tuft_mesh(grass_blades_per_tuft, 3)
	# LOD 1: lightweight 5-blade single-segment clumps for mid distance.
	var lo_mesh := _build_grass_tuft_mesh(5, 1)

	var lod0_end := grass_fade_start + 14.0
	var lod1_end := grass_fade_end + 22.0

	for cz in range(chunks):
		for cx in range(chunks):
			var c_idx := cz * chunks + cx
			var t_list: Array = chunk_transforms[c_idx]
			if t_list.is_empty():
				continue
			var c_list: Array = chunk_custom[c_idx]

			var center_x := -half + (float(cx) + 0.5) * chunk_size
			var center_z := -half + (float(cz) + 0.5) * chunk_size
			var center := Vector3(center_x, _get_height(center_x, center_z), center_z)

			var mm_hi := MultiMesh.new()
			mm_hi.transform_format = MultiMesh.TRANSFORM_3D
			mm_hi.use_custom_data = true
			mm_hi.mesh = hi_mesh
			mm_hi.instance_count = t_list.size()

			var mm_lo := MultiMesh.new()
			mm_lo.transform_format = MultiMesh.TRANSFORM_3D
			mm_lo.use_custom_data = true
			mm_lo.mesh = lo_mesh
			mm_lo.instance_count = t_list.size()

			for i in range(t_list.size()):
				var xf: Transform3D = t_list[i]
				var local_xf := Transform3D(xf.basis, xf.origin - center)
				var col: Color = c_list[i]
				mm_hi.set_instance_transform(i, local_xf)
				mm_hi.set_instance_custom_data(i, col)
				mm_lo.set_instance_transform(i, local_xf)
				mm_lo.set_instance_custom_data(i, col)

			var mmi_hi := MultiMeshInstance3D.new()
			mmi_hi.name = "GrassLOD0_%d_%d" % [cx, cz]
			mmi_hi.position = center
			mmi_hi.multimesh = mm_hi
			mmi_hi.material_override = grass_material
			mmi_hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_hi.visibility_range_end = lod0_end
			grass_root.add_child(mmi_hi)

			var mmi_lo := MultiMeshInstance3D.new()
			mmi_lo.name = "GrassLOD1_%d_%d" % [cx, cz]
			mmi_lo.position = center
			mmi_lo.multimesh = mm_lo
			mmi_lo.material_override = grass_material
			mmi_lo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_lo.visibility_range_begin = lod0_end
			mmi_lo.visibility_range_end = lod1_end
			grass_root.add_child(mmi_lo)

	# Dense pass of small 5-blade grass sprigs peeking naturally between the grass bushes.
	var filler_mesh := _build_grass_tuft_mesh(5, 2)
	var filler_buckets: Array = []
	filler_buckets.resize(total_chunks)
	var filler_custom: Array = []
	filler_custom.resize(total_chunks)
	for i in range(total_chunks):
		filler_buckets[i] = []
		filler_custom[i] = []

	for gz in range(cells):
		var bz := -half + (float(gz) + 1.0) * grass_spacing
		for gx in range(cells):
			for _k in range(3):
				if rng.randf() > 0.95:
					continue
				var bx := -half + (float(gx) + 1.0) * grass_spacing
				var fx := bx + rng.randf_range(-grass_spacing * 0.45, grass_spacing * 0.45)
				var fz := bz + rng.randf_range(-grass_spacing * 0.45, grass_spacing * 0.45)
				if absf(fx) >= half or absf(fz) >= half:
					continue
				if _get_normal(fx, fz).y < min_slope_normal_y:
					continue
				if _path_distance(fx, fz) < 4.4:
					continue
				var fy := _get_height(fx, fz)
				if fy > 36.0:
					continue
				var fcx := clampi(int((fx + half) / chunk_size), 0, chunks - 1)
				var fcz := clampi(int((fz + half) / chunk_size), 0, chunks - 1)
				var fc_idx := fcz * chunks + fcx
				var fb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(rng.randf_range(0.65, 1.0), rng.randf_range(0.55, 0.92), rng.randf_range(0.65, 1.0)))
				filler_buckets[fc_idx].append(Transform3D(fb, Vector3(fx, fy - 0.02, fz)))
				filler_custom[fc_idx].append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))

	for cz in range(chunks):
		for cx in range(chunks):
			var c_idx := cz * chunks + cx
			var fl: Array = filler_buckets[c_idx]
			if fl.is_empty():
				continue
			var fc_list: Array = filler_custom[c_idx]
			var center_x := -half + (float(cx) + 0.5) * chunk_size
			var center_z := -half + (float(cz) + 0.5) * chunk_size
			var center := Vector3(center_x, _get_height(center_x, center_z), center_z)
			var mm_f := MultiMesh.new()
			mm_f.transform_format = MultiMesh.TRANSFORM_3D
			mm_f.use_custom_data = true
			mm_f.mesh = filler_mesh
			mm_f.instance_count = fl.size()
			for i in range(fl.size()):
				var xf: Transform3D = fl[i]
				mm_f.set_instance_transform(i, Transform3D(xf.basis, xf.origin - center))
				mm_f.set_instance_custom_data(i, fc_list[i])
			var mmi_f := MultiMeshInstance3D.new()
			mmi_f.name = "GrassLOD0_Filler_%d_%d" % [cx, cz]
			mmi_f.position = center
			mmi_f.multimesh = mm_f
			mmi_f.material_override = grass_material
			mmi_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_f.visibility_range_end = lod0_end
			grass_root.add_child(mmi_f)


func _build_trees() -> void:
	if tree_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 7331

	var half := terrain_size * 0.45
	var min_spacing_sq := min_tree_spacing * min_tree_spacing
	var clearing_sq := tree_clearing_radius * tree_clearing_radius

	var placed_positions: Array[Vector2] = []
	var oak_trunk_transforms: Array[Transform3D] = []
	var pine_trunk_transforms: Array[Transform3D] = []
	var trunk_transforms: Array[Transform3D] = []
	var green_puff_transforms: Array[Transform3D] = []
	var blossom_puff_transforms: Array[Transform3D] = []
	var pine_tier_transforms: Array[Transform3D] = []

	var trees_root := Node3D.new()
	trees_root.name = "Trees"

	var tree_body := StaticBody3D.new()
	tree_body.name = "TreeCollisions"

	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.42
	trunk_shape.height = 3.2

	var max_attempts := tree_count * 12
	var attempts := 0
	var grid_buckets: Dictionary = {}
	var cell_size := maxf(min_tree_spacing, 1.0)
	var landmark_clearings := [
		Vector3(0.0, -95.0, 23.0),     # Royal Castle
		Vector3(95.0, -25.0, 18.0),    # East Outpost
		Vector3(-105.0, 45.0, 18.0),   # West Outpost
		Vector3(-72.0, -88.0, 15.0),   # North Graveyard
		Vector3(58.0, 92.0, 15.0),     # South Graveyard
		Vector3(132.0, 85.0, 15.0),    # East Graveyard
		Vector3(6.0, -8.0, 6.0),       # Meadow Shrine bonfire
		Vector3(24.0, 56.0, 6.0),      # Crossroads bonfire
	]

	while placed_positions.size() < tree_count and attempts < max_attempts:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)

		if x * x + z * z < clearing_sq:
			continue

		var pos2 := Vector2(x, z)
		var in_landmark := false
		if _path_distance(x, z) < 6.8:
			in_landmark = true
		for lc in landmark_clearings:
			var dx: float = x - lc.x
			var dz: float = z - lc.y
			if dx * dx + dz * dz < lc.z * lc.z:
				in_landmark = true
				break
		if in_landmark:
			continue

		var normal := _get_normal(x, z)
		if normal.y < 0.84:
			continue

		var y := _get_height(x, z)
		if y > 40.0:
			continue

		var cx := int(floor(x / cell_size))
		var cz := int(floor(z / cell_size))
		var too_close := false
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				var key := Vector2i(cx + ox, cz + oz)
				if not grid_buckets.has(key):
					continue
				for other in grid_buckets[key]:
					if pos2.distance_squared_to(other) < min_spacing_sq:
						too_close = true
						break
				if too_close:
					break
			if too_close:
				break
		if too_close:
			continue

		var my_key := Vector2i(cx, cz)
		if not grid_buckets.has(my_key):
			grid_buckets[my_key] = []
		grid_buckets[my_key].append(pos2)
		placed_positions.append(pos2)
		var scale := rng.randf_range(0.85, 1.50)
		var yaw := rng.randf_range(0.0, TAU)
		var tree_basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale))
		var tree_origin := Vector3(x, y - 0.30, z)
		var tree_xf := Transform3D(tree_basis, tree_origin)

		trunk_transforms.append(tree_xf)

		var col := CollisionShape3D.new()
		col.shape = trunk_shape
		col.transform = Transform3D(
			Basis.IDENTITY.scaled(Vector3(scale, scale, scale)),
			tree_origin + Vector3(0.0, 1.6 * scale, 0.0)
		)
		tree_body.add_child(col)

		var roll := rng.randf()
		var use_pine := (y > 24.0) or (roll < pine_chance)
		if use_pine:
			pine_trunk_transforms.append(tree_xf)
			# Single continuous smooth sculpted pine crown (zero colliding tiers).
			pine_tier_transforms.append(tree_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.15, 0.0)))
		else:
			oak_trunk_transforms.append(tree_xf)
			var target_puffs := blossom_puff_transforms if roll < (pine_chance + 0.38) else green_puff_transforms
			# Broad lush clustered canopy resting directly atop the spreading boughs!
			target_puffs.append(tree_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.65, 0.0)))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.46, 0.34, 0.24)
	trunk_mat.roughness = 0.94

	if not oak_trunk_transforms.is_empty():
		var oak_trunk_hi := _build_oak_trunk_mesh(7)
		var oak_trunk_lo := _build_oak_trunk_mesh(4)
		_add_chunked_lod_multimesh(trees_root, "OakTrunks", oak_trunk_hi, oak_trunk_lo, trunk_mat, oak_trunk_transforms, Vector3.ZERO, 4, tree_lod_distance, tree_max_distance)

	if not pine_trunk_transforms.is_empty():
		var pine_trunk_hi := _build_pine_trunk_mesh(6)
		var pine_trunk_lo := _build_pine_trunk_mesh(4)
		_add_chunked_lod_multimesh(trees_root, "PineTrunks", pine_trunk_hi, pine_trunk_lo, trunk_mat, pine_trunk_transforms, Vector3.ZERO, 4, tree_lod_distance, tree_max_distance)

	if not green_puff_transforms.is_empty():
		var leaf_hi := _build_billow_oak_crown(2.75, 2.15, 101, 26, 7)
		var leaf_lo := _build_billow_oak_crown(2.75, 2.15, 101, 10, 5)
		var green_mat := ShaderMaterial.new()
		green_mat.shader = FOLIAGE_SHADER
		green_mat.set_shader_parameter("shadow_color", Color(0.15, 0.31, 0.09))
		green_mat.set_shader_parameter("base_color", Color(0.36, 0.58, 0.14))
		green_mat.set_shader_parameter("sun_color", Color(0.66, 0.83, 0.23))
		green_mat.set_shader_parameter("translucency", 0.42)
		_add_chunked_lod_multimesh(trees_root, "GreenCanopies", leaf_hi, leaf_lo, green_mat, green_puff_transforms, Vector3.ZERO, 6, tree_lod_distance, tree_max_distance)

	if not blossom_puff_transforms.is_empty():
		# Warm sunlit yellow-green oak variation (zero pink blossom trees!)
		var alt_hi := _build_billow_oak_crown(2.85, 2.08, 202, 26, 7)
		var alt_lo := _build_billow_oak_crown(2.85, 2.08, 202, 10, 5)
		var alt_mat := ShaderMaterial.new()
		alt_mat.shader = FOLIAGE_SHADER
		alt_mat.set_shader_parameter("shadow_color", Color(0.18, 0.35, 0.10))
		alt_mat.set_shader_parameter("base_color", Color(0.42, 0.64, 0.16))
		alt_mat.set_shader_parameter("sun_color", Color(0.74, 0.88, 0.26))
		alt_mat.set_shader_parameter("translucency", 0.46)
		_add_chunked_lod_multimesh(trees_root, "SunlitOakCanopies", alt_hi, alt_lo, alt_mat, blossom_puff_transforms, Vector3.ZERO, 6, tree_lod_distance, tree_max_distance)

	if not pine_tier_transforms.is_empty():
		var cone_hi := _build_smooth_pine_crown(2.15, 4.9, 18)
		var cone_lo := _build_smooth_pine_crown(2.15, 4.9, 10)
		var pine_mat := ShaderMaterial.new()
		pine_mat.shader = FOLIAGE_SHADER
		pine_mat.set_shader_parameter("shadow_color", Color(0.08, 0.19, 0.12))
		pine_mat.set_shader_parameter("base_color", Color(0.16, 0.38, 0.21))
		pine_mat.set_shader_parameter("sun_color", Color(0.28, 0.54, 0.28))
		pine_mat.set_shader_parameter("wind_strength", 0.03)
		pine_mat.set_shader_parameter("translucency", 0.24)
		_add_chunked_lod_multimesh(trees_root, "PineCanopies", cone_hi, cone_lo, pine_mat, pine_tier_transforms, Vector3.ZERO, 6, tree_lod_distance, tree_max_distance)

	trees_root.add_child(tree_body)
	add_child(trees_root)


func _add_branch_tube(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], sides: int) -> void:
	var rings: Array = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var r: float = radii[i]
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		var up_ref := Vector3.FORWARD if absf(tangent.y) > 0.92 else Vector3.UP
		var right := tangent.cross(up_ref).normalized()
		var fwd := right.cross(tangent).normalized()
		var ring: Array = []
		for k in range(sides):
			var a := (TAU / float(sides)) * float(k)
			var n := (right * cos(a) + fwd * sin(a)).normalized()
			ring.append([p + n * r, n])
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(sides):
			var kn := (k + 1) % sides
			var p0: Vector3 = r0[k][0]
			var n0: Vector3 = r0[k][1]
			var p1: Vector3 = r0[kn][0]
			var n1: Vector3 = r0[kn][1]
			var p2: Vector3 = r1[kn][0]
			var n2: Vector3 = r1[kn][1]
			var p3: Vector3 = r1[k][0]
			var n3: Vector3 = r1[k][1]
			# Godot CW front-face rule: outward normal is (C - A).cross(B - A)
			var avg_n := (n0 + n1 + n2 + n3).normalized()
			if (p1 - p0).cross(p3 - p0).dot(avg_n) >= 0.0:
				st.set_normal(n0); st.add_vertex(p0)
				st.set_normal(n3); st.add_vertex(p3)
				st.set_normal(n1); st.add_vertex(p1)
				st.set_normal(n1); st.add_vertex(p1)
				st.set_normal(n3); st.add_vertex(p3)
				st.set_normal(n2); st.add_vertex(p2)
			else:
				st.set_normal(n0); st.add_vertex(p0)
				st.set_normal(n1); st.add_vertex(p1)
				st.set_normal(n3); st.add_vertex(p3)
				st.set_normal(n1); st.add_vertex(p1)
				st.set_normal(n2); st.add_vertex(p2)
				st.set_normal(n3); st.add_vertex(p3)


func _build_pine_trunk_mesh(sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.35, 0.0),
		Vector3(0.0, 1.4, 0.0),
		Vector3(0.0, 3.2, 0.0),
		Vector3(0.0, 4.4, 0.0),
	]
	var radii: Array[float] = [0.46, 0.30, 0.20, 0.10]
	_add_branch_tube(st, pts, radii, sides)
	return st.commit()


func _build_oak_trunk_mesh(sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Gracefully curving tapered main trunk
	var trunk_pts: Array[Vector3] = [
		Vector3(0.0, -0.25, 0.0),
		Vector3(0.04, 0.55, 0.02),
		Vector3(0.12, 1.35, -0.04),
		Vector3(0.02, 2.25, -0.08),
		Vector3(-0.04, 3.05, 0.0),
	]
	var trunk_radii: Array[float] = [0.68, 0.44, 0.34, 0.28, 0.18]
	_add_branch_tube(st, trunk_pts, trunk_radii, sides)

	# 2. 5 flared gnarled roots gripping the grass!
	var root_count := 5 if sides >= 6 else 3
	for ri in range(root_count):
		var a := (TAU / float(root_count)) * float(ri) + 0.25
		var dir := Vector3(cos(a), 0.0, sin(a))
		var r_pts: Array[Vector3] = [
			Vector3(0.0, 0.72, 0.0) + dir * 0.18,
			Vector3(0.0, 0.26, 0.0) + dir * 0.62,
			Vector3(0.0, -0.18, 0.0) + dir * 1.15,
		]
		var r_rad: Array[float] = [0.22, 0.15, 0.06]
		_add_branch_tube(st, r_pts, r_rad, maxi(4, sides - 2))

	# 3. 5 thick sweeping curved boughs fanning visibly under the lush canopy!
	var bough_count := 5 if sides >= 6 else 3
	for bi in range(bough_count):
		var a := (TAU / float(bough_count)) * float(bi) + 0.15
		var dir := Vector3(cos(a), 0.0, sin(a))
		var lift := 0.85 + 0.25 * sin(float(bi) * 2.1)
		var spread := 1.65 + 0.35 * cos(float(bi) * 1.7)
		var b_pts: Array[Vector3] = [
			Vector3(0.03, 2.05 + 0.18 * float(bi % 2), -0.05) + dir * 0.08,
			Vector3(0.0, 2.75 + lift * 0.4, 0.0) + dir * (spread * 0.55),
			Vector3(0.0, 3.35 + lift * 0.85, 0.0) + dir * spread,
		]
		var b_rad: Array[float] = [0.20, 0.13, 0.06]
		_add_branch_tube(st, b_pts, b_rad, maxi(4, sides - 2))

	return st.commit()


func _add_leaf_puff(st: SurfaceTool, center: Vector3, radius: Vector3, segs: int, rings: int) -> void:
	var grid: Array = []
	for iy in range(rings + 1):
		var v := float(iy) / float(rings)
		var phi := v * PI
		var row: Array = []
		for ix in range(segs):
			var u := float(ix) / float(segs)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			# Subtle lumpy leafy wobble so each puff reads like bundled foliage clusters!
			var wobble := 1.0 + 0.12 * sin(theta * 3.0 + phi * 2.0) + 0.08 * cos(theta * 5.0 - phi * 3.0)
			var p := center + Vector3(dir.x * radius.x, dir.y * radius.y, dir.z * radius.z) * wobble
			var n := dir.normalized()
			row.append([p, n])
		grid.append(row)

	for iy in range(rings):
		for ix in range(segs):
			var ixn := (ix + 1) % segs
			var a: Array = grid[iy][ix]
			var b: Array = grid[iy][ixn]
			var c: Array = grid[iy + 1][ixn]
			var d: Array = grid[iy + 1][ix]
			# Test EACH triangle independently against its vertex normal sum for Godot CW outward winding!
			var tris_q := [[a, b, d], [b, c, d]]
			for tq in tris_q:
				var v0: Vector3 = tq[0][0]; var n0: Vector3 = tq[0][1]
				var v1: Vector3 = tq[1][0]; var n1: Vector3 = tq[1][1]
				var v2: Vector3 = tq[2][0]; var n2: Vector3 = tq[2][1]
				if (v2 - v0).cross(v1 - v0).dot(n0 + n1 + n2) >= 0.0:
					st.set_normal(n0); st.add_vertex(v0)
					st.set_normal(n1); st.add_vertex(v1)
					st.set_normal(n2); st.add_vertex(v2)
				else:
					st.set_normal(n0); st.add_vertex(v0)
					st.set_normal(n2); st.add_vertex(v2)
					st.set_normal(n1); st.add_vertex(v1)


func _build_billow_oak_crown(radius_xz: float, radius_y: float, crown_seed: int, puff_count: int, segs: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + crown_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := maxi(4, segs - 2)

	# Full rounded central dome anchoring the canopy
	_add_leaf_puff(st, Vector3(0.0, 0.45, 0.0), Vector3(radius_xz * 0.56, radius_y * 0.52, radius_xz * 0.56), segs, rings)

	# Outer billowing layered foliage puffs matching the sculpted oak reference!
	for i in range(puff_count):
		var a := (TAU / float(puff_count)) * float(i) + rng.randf_range(-0.22, 0.22)
		var ring_t := float(i % 3)
		var dist_frac: float
		var py: float
		var pr: float
		if ring_t == 0.0:
			# Lower wide bough overhang clusters
			dist_frac = rng.randf_range(0.58, 0.86)
			py = rng.randf_range(-0.55, 0.08)
			pr = rng.randf_range(0.66, 0.96)
		elif ring_t == 1.0:
			# Mid lush billowing clusters
			dist_frac = rng.randf_range(0.42, 0.72)
			py = rng.randf_range(0.18, 0.78)
			pr = rng.randf_range(0.68, 0.98)
		else:
			# Rounded sunlit upper crown billows
			dist_frac = rng.randf_range(0.12, 0.48)
			py = rng.randf_range(0.76, 1.38)
			pr = rng.randf_range(0.62, 0.92)
		var c := Vector3(cos(a) * radius_xz * dist_frac, py, sin(a) * radius_xz * dist_frac)
		_add_leaf_puff(st, c, Vector3(pr * 1.08, pr * 0.92, pr * 1.04), segs, rings)

	return st.commit()


func _build_leafy_oak_crown(radius_xz: float, radius_y: float, crown_seed: int, leaf_tuft_count: int, core_subdivs: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + crown_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Sculpted, high-detail organic foliage core with sharp leafy triangle facets.
	var tris: Array = [
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)],
		[Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
	]
	for _s in range(core_subdivs):
		var next_tris: Array = []
		for tri in tris:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var c: Vector3 = tri[2]
			var ab := (a + b).normalized()
			var bc := (b + c).normalized()
			var ca := (c + a).normalized()
			next_tris.append([a, ab, ca])
			next_tris.append([ab, b, bc])
			next_tris.append([ca, bc, c])
			next_tris.append([ab, bc, ca])
		tris = next_tris

	var disp_map: Dictionary = {}
	var phase := float(crown_seed % 19) * 0.71
	for tri in tris:
		var pts: Array[Vector3] = []
		for v_raw in tri:
			var v: Vector3 = (v_raw as Vector3).normalized()
			var key := "%d_%d_%d" % [int(round(v.x * 100.0)), int(round(v.y * 100.0)), int(round(v.z * 100.0))]
			if not disp_map.has(key):
				var theta := atan2(v.z, v.x)
				var lobe := 1.0 + 0.16 * sin(theta * 3.0 + phase) + 0.11 * cos(theta * 5.0 - phase)
				disp_map[key] = lobe * rng.randf_range(0.84, 1.12)
			var disp: float = float(disp_map[key])
			var y_squash := 0.58 if v.y < 0.0 else 0.96
			pts.append(Vector3(v.x * radius_xz * disp, v.y * radius_y * y_squash * disp, v.z * radius_xz * disp))

		var n := (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
		st.set_normal(n); st.add_vertex(pts[0])
		st.set_normal(n); st.add_vertex(pts[1])
		st.set_normal(n); st.add_vertex(pts[2])

	# 2. Outward-fanning angled botanical leaf triangles breaking up the silhouette!
	for i in range(leaf_tuft_count):
		var u := rng.randf_range(0.0, TAU)
		var y_dir := rng.randf_range(-0.32, 0.94)
		var horiz := sqrt(maxf(0.0, 1.0 - y_dir * y_dir))
		var dir := Vector3(cos(u) * horiz, y_dir, sin(u) * horiz)
		var lobe := 1.0 + 0.16 * sin(u * 3.0 + phase) + 0.11 * cos(u * 5.0 - phase)
		var y_squash := 0.58 if y_dir < 0.0 else 0.96
		var anchor := Vector3(dir.x * radius_xz * lobe * 0.92, dir.y * radius_y * y_squash * lobe * 0.92, dir.z * radius_xz * lobe * 0.92)

		var leaf_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.85, 0.85)) * Basis(Vector3.FORWARD, rng.randf_range(-0.85, 0.85))
		var lw := rng.randf_range(0.42, 0.78)
		var ll := rng.randf_range(0.58, 1.05)

		# Sculpted folded 2-triangle leaf spray (double-sided so both top & underside catch light).
		var p_base := anchor - leaf_basis.z * (ll * 0.25)
		var p_tip := anchor + leaf_basis.z * ll + leaf_basis.y * (ll * 0.16)
		var p_l := anchor + leaf_basis.x * (-lw) + leaf_basis.z * (ll * 0.30) + leaf_basis.y * 0.09
		var p_r := anchor + leaf_basis.x * lw + leaf_basis.z * (ll * 0.30) + leaf_basis.y * 0.09

		var n1 := (p_r - p_base).cross(p_tip - p_base).normalized()
		st.set_normal(n1); st.add_vertex(p_base); st.add_vertex(p_tip); st.add_vertex(p_r)
		st.set_normal(-n1); st.add_vertex(p_base); st.add_vertex(p_r); st.add_vertex(p_tip)

		var n2 := (p_tip - p_base).cross(p_l - p_base).normalized()
		st.set_normal(n2); st.add_vertex(p_base); st.add_vertex(p_l); st.add_vertex(p_tip)
		st.set_normal(-n2); st.add_vertex(p_base); st.add_vertex(p_tip); st.add_vertex(p_l)

	return st.commit()


func _build_smooth_tree_crown(radius_xz: float, radius_y: float, segs: int, rings: int, crown_seed: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var phase := float(crown_seed % 17) * 0.63
	var vert_grid: Array = []

	for r_i in range(rings + 1):
		var v := float(r_i) / float(rings)
		var phi := (v - 0.5) * PI # -PI/2 (bottom) -> +PI/2 (top)
		var sin_p := sin(phi)
		var cos_p := cos(phi)
		var row: Array[Vector3] = []
		for s in range(segs):
			var u := float(s) / float(segs)
			var theta := u * TAU
			# Smooth multi-lobed organic silhouette with zero colliding shapes.
			var lobe := 1.0 + 0.16 * sin(theta * 3.0 + phase) * cos_p + 0.10 * cos(theta * 5.0 - phase * 1.4) * cos_p + 0.08 * sin(sin_p * 3.5 + theta * 2.0)
			var y_squash := 0.62 if sin_p < 0.0 else 1.02
			var px := cos_p * cos(theta) * radius_xz * lobe
			var py := sin_p * radius_y * y_squash * (0.94 + 0.08 * lobe)
			var pz := cos_p * sin(theta) * radius_xz * lobe
			row.append(Vector3(px, py, pz))
		vert_grid.append(row)

	for r_i in range(rings):
		var row0: Array = vert_grid[r_i]
		var row1: Array = vert_grid[r_i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			var a: Vector3 = row0[s]
			var b: Vector3 = row0[sn]
			var c: Vector3 = row1[sn]
			var d: Vector3 = row1[s]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

	st.generate_normals()
	return st.commit()


func _build_smooth_pine_crown(base_radius: float, height: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Single continuous smooth scalloped pine silhouette tapering seamlessly from base to apex.
	var half_h := height * 0.5
	var profile := [
		{"t": 0.00, "r": 0.12},
		{"t": 0.03, "r": 1.00},
		{"t": 0.20, "r": 0.56},
		{"t": 0.25, "r": 0.86},
		{"t": 0.44, "r": 0.45},
		{"t": 0.50, "r": 0.68},
		{"t": 0.68, "r": 0.30},
		{"t": 0.74, "r": 0.44},
		{"t": 0.90, "r": 0.14},
		{"t": 1.00, "r": 0.02},
	]
	var vert_grid: Array = []
	for p in profile:
		var t: float = p["t"]
		var r_base: float = base_radius * float(p["r"])
		var py := -half_h + t * height
		var row: Array[Vector3] = []
		for s in range(segs):
			var theta := (TAU / float(segs)) * float(s)
			var scallop := 1.0 + 0.07 * sin(theta * 5.0 + t * 8.0)
			row.append(Vector3(cos(theta) * r_base * scallop, py, sin(theta) * r_base * scallop))
		vert_grid.append(row)

	for r_i in range(profile.size() - 1):
		var row0: Array = vert_grid[r_i]
		var row1: Array = vert_grid[r_i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			var a: Vector3 = row0[s]
			var b: Vector3 = row0[sn]
			var c: Vector3 = row1[sn]
			var d: Vector3 = row1[s]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

	st.generate_normals()
	return st.commit()


func _build_faceted_leaf_cluster(radius: float, jitter: float, subdivisions_lvl: int, cluster_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + cluster_seed

	# Start from a crisp octahedron (8 triangular facets).
	var tris: Array = [
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)],
		[Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
	]

	for _s in range(subdivisions_lvl):
		var next_tris: Array = []
		for tri in tris:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var c: Vector3 = tri[2]
			var ab := (a + b).normalized()
			var bc := (b + c).normalized()
			var ca := (c + a).normalized()
			next_tris.append([a, ab, ca])
			next_tris.append([ab, b, bc])
			next_tris.append([ca, bc, c])
			next_tris.append([ab, bc, ca])
		tris = next_tris

	# Apply deterministic organic displacement so shared corners stay welded seamlessly.
	var offset_map: Dictionary = {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for tri in tris:
		var pts: Array[Vector3] = []
		for v_raw in tri:
			var v: Vector3 = (v_raw as Vector3).normalized()
			var key := "%d_%d_%d" % [int(round(v.x * 100.0)), int(round(v.y * 100.0)), int(round(v.z * 100.0))]
			if not offset_map.has(key):
				offset_map[key] = 1.0 + rng.randf_range(-jitter, jitter)
			var r: float = radius * float(offset_map[key])
			# Slightly flatten bottom so leaf clusters sit plush and full.
			var squash_y := 0.72 if v.y < 0.0 else 0.92
			pts.append(Vector3(v.x * r, v.y * r * squash_y, v.z * r))

		var n := (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
		st.set_normal(n)
		st.add_vertex(pts[0])
		st.set_normal(n)
		st.add_vertex(pts[1])
		st.set_normal(n)
		st.add_vertex(pts[2])

	return st.commit()


func _build_faceted_cone(bottom_radius: float, height: float, sides: int, cone_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + cone_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_h := height * 0.5
	var apex := Vector3(0.0, half_h, 0.0)
	var base_center := Vector3(0.0, -half_h + 0.12, 0.0)
	var ring: Array[Vector3] = []

	for i in range(sides):
		var angle := (TAU / float(sides)) * float(i)
		var r := bottom_radius * rng.randf_range(0.88, 1.12)
		var droop := rng.randf_range(-0.18, 0.14)
		ring.append(Vector3(cos(angle) * r, -half_h + droop, sin(angle) * r))

	for i in range(sides):
		var p1 := ring[i]
		var p2 := ring[(i + 1) % sides]
		# Outer faceted triangle (clockwise facing outward in Godot).
		var n_side := (p2 - apex).cross(p1 - apex).normalized()
		st.set_normal(n_side)
		st.add_vertex(apex)
		st.set_normal(n_side)
		st.add_vertex(p1)
		st.set_normal(n_side)
		st.add_vertex(p2)

		# Underside cap triangle so looking up under pines looks crisp and solid.
		var n_bot := Vector3.DOWN
		st.set_normal(n_bot)
		st.add_vertex(base_center)
		st.set_normal(n_bot)
		st.add_vertex(p2)
		st.set_normal(n_bot)
		st.add_vertex(p1)

	return st.commit()


func _build_boulders() -> void:
	if boulder_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 3141
	var half := terrain_size * 0.46
	var clearing_sq := 7.0 * 7.0

	var rock_transforms: Array[Transform3D] = []
	var details := _get_or_create_details_root()
	var rock_body := StaticBody3D.new()
	rock_body.name = "BoulderCollisions"

	var boulder_shape := SphereShape3D.new()
	boulder_shape.radius = 0.85

	var attempts := 0
	while rock_transforms.size() < boulder_count and attempts < boulder_count * 6:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		if x * x + z * z < clearing_sq:
			continue
		if _path_distance(x, z) < 6.2:
			continue

		var y := _get_height(x, z)
		var sx := rng.randf_range(0.65, 2.3)
		var sy := rng.randf_range(0.45, 1.7)
		var sz := rng.randf_range(0.65, 2.2)
		var yaw := rng.randf_range(0.0, TAU)
		var tilt_x := rng.randf_range(-0.22, 0.22)
		var tilt_z := rng.randf_range(-0.22, 0.22)
		var basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(sx, sy, sz))
		var pos := Vector3(x, y - sy * 0.18, z)
		rock_transforms.append(Transform3D(basis, pos))

		if maxf(sx, sz) > 1.05:
			var u_scale := (sx + sy + sz) / 3.0
			var col := CollisionShape3D.new()
			col.shape = boulder_shape
			col.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(u_scale, u_scale, u_scale)), pos + Vector3(0.0, sy * 0.32, 0.0))
			rock_body.add_child(col)

	if rock_transforms.is_empty():
		rock_body.queue_free()
		return

	details.add_child(rock_body)

	var rock_hi := SphereMesh.new()
	rock_hi.radius = 1.0
	rock_hi.height = 1.6
	rock_hi.radial_segments = 8
	rock_hi.rings = 4
	var rock_lo := SphereMesh.new()
	rock_lo.radius = 1.0
	rock_lo.height = 1.6
	rock_lo.radial_segments = 5
	rock_lo.rings = 3
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.45, 0.44, 0.43)
	rock_mat.roughness = 0.9
	_add_chunked_lod_multimesh(details, "Boulders", rock_hi, rock_lo, rock_mat, rock_transforms, Vector3.ZERO, 4, 85.0, 220.0)


func _build_bushes() -> void:
	if bush_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 888
	var half := terrain_size * 0.42
	var clearing_sq := 6.0 * 6.0

	var bush_puffs: Array[Transform3D] = []
	var attempts := 0
	var placed := 0
	while placed < bush_count and attempts < bush_count * 6:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		if x * x + z * z < clearing_sq:
			continue
		if _path_distance(x, z) < 5.6:
			continue
		if _get_normal(x, z).y < 0.85:
			continue
		var y := _get_height(x, z)
		if y > 18.0:
			continue

		placed += 1
		var s := rng.randf_range(0.65, 1.3)
		var yaw := rng.randf_range(0.0, TAU)
		var base_xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(x, y + 0.25 * s, z))
		bush_puffs.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 0.82, 1.05)), Vector3.ZERO))
		bush_puffs.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(0.75, 0.65, 0.75)), Vector3(0.55, -0.06, 0.25)))
		bush_puffs.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(0.70, 0.62, 0.70)), Vector3(-0.5, -0.08, -0.2)))

	if bush_puffs.is_empty():
		return

	var details := _get_or_create_details_root()
	var mesh_hi := SphereMesh.new()
	mesh_hi.radius = 0.65
	mesh_hi.height = 1.15
	mesh_hi.radial_segments = 10
	mesh_hi.rings = 6
	var mesh_lo := SphereMesh.new()
	mesh_lo.radius = 0.65
	mesh_lo.height = 1.15
	mesh_lo.radial_segments = 6
	mesh_lo.rings = 3
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("shadow_color", Color(0.11, 0.25, 0.10))
	mat.set_shader_parameter("base_color", Color(0.22, 0.48, 0.18))
	mat.set_shader_parameter("sun_color", Color(0.38, 0.66, 0.24))
	mat.set_shader_parameter("wind_strength", 0.035)
	_add_chunked_lod_multimesh(details, "Bushes", mesh_hi, mesh_lo, mat, bush_puffs, Vector3.ZERO, 5, 65.0, 125.0)


func _build_flowers() -> void:
	if flower_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 4242
	var half := terrain_size * 0.36

	var palette := [
		Color(0.99, 0.98, 0.92),
		Color(0.99, 0.84, 0.28),
		Color(0.98, 0.66, 0.78),
		Color(0.74, 0.64, 0.96),
	]
	var buckets: Array = [[], [], [], []]

	var placed := 0
	var attempts := 0
	while placed < flower_count and attempts < flower_count * 4:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		if _get_normal(x, z).y < 0.86:
			continue
		if _path_distance(x, z) < 4.9:
			continue
		var y := _get_height(x, z)
		if y > 16.0:
			continue

		placed += 1
		var c_idx := rng.randi() % palette.size()
		var s := rng.randf_range(0.75, 1.45)
		var yaw := rng.randf_range(0.0, TAU)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(x, y + 0.32 * s, z))
		buckets[c_idx].append(xf)

	var details := _get_or_create_details_root()
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.14
	flower_mesh.height = 0.16
	flower_mesh.radial_segments = 6
	flower_mesh.rings = 3

	for i in range(palette.size()):
		var list: Array[Transform3D] = []
		for t in buckets[i]:
			list.append(t)
		if list.is_empty():
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = palette[i]
		mat.roughness = 0.75
		_add_chunked_multimesh(details, "Flowers_" + str(i), flower_mesh, mat, list, Vector3.ZERO, 4, 68.0, false)


func _build_logs() -> void:
	if log_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 999
	var half := terrain_size * 0.38
	var clearing_sq := 9.0 * 9.0

	var log_transforms: Array[Transform3D] = []
	var details := _get_or_create_details_root()
	var log_body := StaticBody3D.new()
	log_body.name = "LogCollisions"

	var log_shape := CylinderShape3D.new()
	log_shape.radius = 0.32
	log_shape.height = 2.8

	var attempts := 0
	while log_transforms.size() < log_count and attempts < log_count * 10:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		if x * x + z * z < clearing_sq:
			continue
		if _get_normal(x, z).y < 0.88:
			continue
		if _path_distance(x, z) < 6.2:
			continue
		var y := _get_height(x, z)
		if y > 17.0:
			continue

		var yaw := rng.randf_range(0.0, TAU)
		var s := rng.randf_range(0.85, 1.3)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5)
		basis = basis.scaled(Vector3(s, s, s))
		var pos := Vector3(x, y + 0.16 * s, z)
		var xf := Transform3D(basis, pos)
		log_transforms.append(xf)

		var col := CollisionShape3D.new()
		col.shape = log_shape
		col.transform = xf
		log_body.add_child(col)

	if log_transforms.is_empty():
		log_body.queue_free()
		return

	details.add_child(log_body)

	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.28
	log_mesh.bottom_radius = 0.34
	log_mesh.height = 2.8
	log_mesh.radial_segments = 8
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.38, 0.25, 0.16)
	log_mat.roughness = 0.94
	_add_chunked_multimesh(details, "FallenLogs", log_mesh, log_mat, log_transforms, Vector3.ZERO, 4, 115.0, true)


func _make_struct_mat(
	base: Color,
	accent: Color,
	tex_scale: float = 0.45,
	pattern_strength: float = 0.16,
	roughness_val: float = 0.84,
	metallic_val: float = 0.0,
	roof: bool = false,
	emission_col: Color = Color.BLACK,
	emission_str: float = 0.0,
	facet: float = 0.88
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STRUCTURE_SHADER
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("accent_color", accent)
	mat.set_shader_parameter("tex_scale", tex_scale)
	mat.set_shader_parameter("pattern_strength", pattern_strength)
	mat.set_shader_parameter("roughness_base", roughness_val)
	mat.set_shader_parameter("metallic_base", metallic_val)
	mat.set_shader_parameter("is_roof", roof)
	mat.set_shader_parameter("emission_color", emission_col)
	mat.set_shader_parameter("emission_strength", emission_str)
	mat.set_shader_parameter("facet_strength", facet)
	return mat


func _add_mesh_part(
	parent: Node3D,
	mesh: Mesh,
	local_pos: Vector3,
	mat: Material,
	col_body: StaticBody3D,
	parent_xf: Transform3D,
	col_shape: Shape3D = null,
	local_rot: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = local_pos
	mi.rotation = local_rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if col_body != null and col_shape != null:
		var col := CollisionShape3D.new()
		col.shape = col_shape
		col.transform = parent_xf * Transform3D(Basis.from_euler(local_rot), local_pos)
		col_body.add_child(col)
	return mi


func _add_cyl_col(col_body: StaticBody3D, parent_xf: Transform3D, local_pos: Vector3, radius: float, height: float) -> void:
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	col.shape = cs
	col.transform = parent_xf * Transform3D(Basis.IDENTITY, local_pos + Vector3(0.0, height * 0.5, 0.0))
	col_body.add_child(col)


func _add_chamfered_box_part(
	parent: Node3D,
	local_pos: Vector3,
	size: Vector3,
	bevel: float,
	mat: Material,
	col_body: StaticBody3D,
	parent_xf: Transform3D,
	add_col: bool = true
) -> void:
	var mesh := StructureBuilder.build_chamfered_box(size, bevel)
	var bs: BoxShape3D = null
	if col_body != null and add_col:
		bs = BoxShape3D.new()
		bs.size = size
	_add_mesh_part(parent, mesh, local_pos, mat, col_body if add_col else null, parent_xf, bs)


func _build_structures() -> void:
	var struct_root := Node3D.new()
	struct_root.name = "Structures"

	var col_body := StaticBody3D.new()
	col_body.name = "StructureCollisions"

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 2027

	var red_mat := _make_struct_mat(Color(0.79, 0.21, 0.16), Color(0.58, 0.13, 0.10), 0.55, 0.14, 0.68, 0.0, false)
	var dark_wood_mat := _make_struct_mat(Color(0.28, 0.18, 0.12), Color(0.18, 0.11, 0.08), 0.65, 0.18, 0.84, 0.0, false)
	var wood_mat := _make_struct_mat(Color(0.50, 0.33, 0.19), Color(0.36, 0.22, 0.13), 0.60, 0.18, 0.84, 0.0, false)
	var stone_mat := _make_struct_mat(Color(0.60, 0.59, 0.55), Color(0.45, 0.44, 0.42), 0.42, 0.20, 0.88, 0.0, false)
	var dark_stone_mat := _make_struct_mat(Color(0.36, 0.36, 0.39), Color(0.26, 0.26, 0.30), 0.45, 0.20, 0.88, 0.0, false)
	var gold_mat := _make_struct_mat(Color(0.92, 0.72, 0.28), Color(0.70, 0.50, 0.16), 0.80, 0.12, 0.32, 0.78, false)
	var glow_mat := _make_struct_mat(Color(1.0, 0.88, 0.52), Color(1.0, 0.78, 0.38), 0.60, 0.08, 0.35, 0.0, false, Color(1.0, 0.76, 0.34), 1.65, 0.5)

	# Shared procedural sculpted meshes for crisp stylized low-poly silhouette & fast builds
	var torii_base_mesh := StructureBuilder.build_tapered_cylinder(0.52, 0.40, 0.78, 8)
	var torii_pillar_mesh := StructureBuilder.build_tapered_cylinder(0.34, 0.27, 5.45, 10)
	var torii_collar_mesh := StructureBuilder.build_tapered_cylinder(0.38, 0.38, 0.22, 10)
	var torii_kasagi_mesh := StructureBuilder.build_torii_lintel(7.5, 0.48, 0.74, 0.80, 12)
	var torii_cap_mesh := StructureBuilder.build_torii_lintel(7.95, 0.24, 0.94, 0.86, 12)
	var torii_nuki_mesh := StructureBuilder.build_torii_lintel(6.0, 0.34, 0.38, 0.16, 10)
	var torii_plaque_mesh := StructureBuilder.build_chamfered_box(Vector3(0.92, 1.02, 0.24), 0.08)
	var torii_emblem_mesh := StructureBuilder.build_tapered_cylinder(0.24, 0.24, 0.08, 8)

	var ruin_plinth_mesh := StructureBuilder.build_tapered_cylinder(0.92, 0.72, 0.55, 8)
	var ruin_col_mesh := StructureBuilder.build_tapered_cylinder(0.54, 0.42, 3.85, 8)
	var ruin_cap_mesh := StructureBuilder.build_tapered_cylinder(0.46, 0.72, 0.42, 8)
	var ruin_arch_mesh := StructureBuilder.build_curved_arch(4.2, 0.0, 2.0, 0.78, 0.92, 10)
	var ruin_stub_a_mesh := StructureBuilder.build_tapered_cylinder(0.52, 0.44, 1.9, 8)
	var ruin_stub_b_mesh := StructureBuilder.build_tapered_cylinder(0.52, 0.41, 2.75, 8)
	var ruin_drum_mesh := StructureBuilder.build_tapered_cylinder(0.42, 0.40, 0.95, 8)

	var gz_base_mesh := StructureBuilder.build_tapered_cylinder(3.45, 3.15, 0.72, 8)
	var gz_trim_mesh := StructureBuilder.build_tapered_cylinder(3.32, 3.05, 0.24, 8)
	var gz_post_mesh := StructureBuilder.build_tapered_cylinder(0.22, 0.18, 3.55, 8)
	var gz_post_base_mesh := StructureBuilder.build_tapered_cylinder(0.32, 0.25, 0.36, 8)
	var gz_rail_mesh := StructureBuilder.build_tapered_cylinder(0.09, 0.09, 2.35, 6)
	var gz_eave_mesh := StructureBuilder.build_flared_roof(4.15, 2.35, 1.25, 6, 1.7, 0.38)
	var gz_roof_mesh := StructureBuilder.build_flared_roof(2.95, 0.55, 2.05, 6, 1.65, 0.26)
	var gz_finial_mesh := StructureBuilder.build_obelisk(0.32, 0.08, 0.55, 0.78, 6)
	var gz_lantern_mesh := StructureBuilder.build_tapered_cylinder(0.24, 0.24, 0.55, 6)

	var fence_post_mesh := StructureBuilder.build_tapered_cylinder(0.115, 0.088, 1.22, 6)
	var fence_cap_mesh := StructureBuilder.build_tapered_cylinder(0.11, 0.04, 0.16, 6)
	var fence_rail_mesh := StructureBuilder.build_tapered_cylinder(0.068, 0.062, 4.7, 6)

	# 1. Sculpted Vermilion Torii Gates along scenic valley directions.
	var torii_spots := [
		Vector2(0.0, -24.0),
		Vector2(38.0, -48.0),
		Vector2(-46.0, -34.0),
		Vector2(54.0, 42.0),
		Vector2(-60.0, 52.0),
		Vector2(18.0, -86.0),
		Vector2(-24.0, 78.0),
	]
	for spot in torii_spots:
		var gx: float = spot.x
		var gz: float = spot.y
		if _path_distance(gx, gz) < 6.5:
			continue
		var gy := _get_height(gx, gz)
		var yaw := atan2(-gx, -gz)
		var gate := Node3D.new()
		gate.position = Vector3(gx, gy - 0.18, gz)
		gate.rotation.y = yaw
		for side in [-1.0, 1.0]:
			var px: float = side * 2.35
			_add_mesh_part(gate, torii_base_mesh, Vector3(px, 0.0, 0.0), dark_stone_mat, null, gate.transform)
			_add_mesh_part(gate, torii_pillar_mesh, Vector3(px, 0.15, 0.0), red_mat, null, gate.transform)
			_add_mesh_part(gate, torii_collar_mesh, Vector3(px, 5.15, 0.0), dark_wood_mat, null, gate.transform)
			_add_cyl_col(col_body, gate.transform, Vector3(px, 0.0, 0.0), 0.36, 5.6)
		_add_mesh_part(gate, torii_nuki_mesh, Vector3(0.0, 4.35, 0.0), red_mat, null, gate.transform)
		_add_mesh_part(gate, torii_kasagi_mesh, Vector3(0.0, 5.48, 0.0), red_mat, null, gate.transform)
		_add_mesh_part(gate, torii_cap_mesh, Vector3(0.0, 5.82, 0.0), dark_wood_mat, null, gate.transform)
		_add_mesh_part(gate, torii_plaque_mesh, Vector3(0.0, 4.95, 0.0), dark_wood_mat, null, gate.transform)
		_add_mesh_part(gate, torii_emblem_mesh, Vector3(0.0, 4.95, 0.11), gold_mat, null, gate.transform, null, Vector3(PI * 0.5, 0.0, 0.0))
		struct_root.add_child(gate)

		# Pair of sculpted hexagonal toro lanterns flanking each Torii gate.
		for side in [-1.0, 1.0]:
			var l_local := Vector3(side * 3.9, 0.0, 2.2)
			var l_world := gate.transform * l_local
			var ly := _get_height(l_world.x, l_world.z)
			_add_stone_lantern(struct_root, col_body, Vector3(l_world.x, ly, l_world.z), stone_mat, glow_mat)

	# 2. Ancient Curved-Arch Stone Ruins across elevated hills.
	var ruin_count := 10
	for i in range(ruin_count):
		var ang := (TAU / float(ruin_count)) * float(i) + 0.3
		var dist := rng.randf_range(34.0, 118.0)
		var rx := cos(ang) * dist
		var rz := sin(ang) * dist
		if _get_normal(rx, rz).y < 0.84:
			continue
		if _path_distance(rx, rz) < 9.0:
			continue
		var ry := _get_height(rx, rz)
		var ruin := Node3D.new()
		ruin.position = Vector3(rx, ry - 0.15, rz)
		ruin.rotation.y = rng.randf_range(0.0, TAU)
		for side in [-1.0, 1.0]:
			var cx: float = side * 2.1
			_add_mesh_part(ruin, ruin_plinth_mesh, Vector3(cx, 0.0, 0.0), dark_stone_mat, null, ruin.transform)
			_add_mesh_part(ruin, ruin_col_mesh, Vector3(cx, 0.45, 0.0), stone_mat, null, ruin.transform)
			_add_mesh_part(ruin, ruin_cap_mesh, Vector3(cx, 4.18, 0.0), dark_stone_mat, null, ruin.transform)
			_add_cyl_col(col_body, ruin.transform, Vector3(cx, 0.0, 0.0), 0.56, 4.6)
		_add_mesh_part(ruin, ruin_arch_mesh, Vector3(0.0, 4.30, 0.0), stone_mat, null, ruin.transform)
		_add_mesh_part(ruin, ruin_plinth_mesh, Vector3(-3.8, 0.0, 1.7), dark_stone_mat, null, ruin.transform)
		_add_mesh_part(ruin, ruin_stub_a_mesh, Vector3(-3.8, 0.42, 1.7), stone_mat, null, ruin.transform)
		_add_cyl_col(col_body, ruin.transform, Vector3(-3.8, 0.0, 1.7), 0.54, 2.35)
		_add_mesh_part(ruin, ruin_plinth_mesh, Vector3(3.6, 0.0, -1.6), dark_stone_mat, null, ruin.transform)
		_add_mesh_part(ruin, ruin_stub_b_mesh, Vector3(3.6, 0.42, -1.6), stone_mat, null, ruin.transform)
		_add_cyl_col(col_body, ruin.transform, Vector3(3.6, 0.0, -1.6), 0.54, 3.2)
		# Fallen tilted stone column drum nestled in the grass beside the arch
		_add_mesh_part(ruin, ruin_drum_mesh, Vector3(-2.8, 0.42, 2.8), stone_mat, null, ruin.transform, null, Vector3(1.42, 0.45, 0.25))
		struct_root.add_child(ruin)

	# 3. Hexagonal Flared-Roof Pagoda Gazebos / Lookout Pavilions.
	var gazebo_spots := [
		Vector2(28.0, 18.0),
		Vector2(-32.0, 26.0),
		Vector2(66.0, -28.0),
		Vector2(-74.0, -64.0),
		Vector2(14.0, 88.0),
	]
	for spot in gazebo_spots:
		var tx: float = spot.x
		var tz: float = spot.y
		if _path_distance(tx, tz) < 8.0:
			continue
		var ty := _get_height(tx, tz)
		var tower := Node3D.new()
		tower.position = Vector3(tx, ty - 0.22, tz)
		tower.rotation.y = rng.randf_range(0.0, TAU)
		_add_mesh_part(tower, gz_base_mesh, Vector3.ZERO, stone_mat, null, tower.transform)
		_add_cyl_col(col_body, tower.transform, Vector3.ZERO, 3.25, 0.72)
		_add_mesh_part(tower, gz_trim_mesh, Vector3(0.0, 0.66, 0.0), dark_stone_mat, null, tower.transform)
		var post_r := 2.45
		for k in range(6):
			var a := (TAU / 6.0) * float(k)
			var p_pos := Vector3(cos(a) * post_r, 0.78, sin(a) * post_r)
			_add_mesh_part(tower, gz_post_base_mesh, p_pos, dark_stone_mat, null, tower.transform)
			_add_mesh_part(tower, gz_post_mesh, p_pos + Vector3(0.0, 0.22, 0.0), wood_mat, null, tower.transform)
			_add_cyl_col(col_body, tower.transform, p_pos, 0.24, 3.8)
			# Decorative timber railing connecting 4 sides (leaving 2 opposite entries open!)
			if k != 0 and k != 3:
				var an := (TAU / 6.0) * float(k + 1)
				var mid := Vector3((cos(a) + cos(an)) * post_r * 0.5, 1.55, (sin(a) + sin(an)) * post_r * 0.5)
				var edge_dir := Vector3(cos(an) - cos(a), 0.0, sin(an) - sin(a))
				var r_yaw := atan2(-edge_dir.z, edge_dir.x)
				_add_mesh_part(tower, gz_rail_mesh, mid - edge_dir.normalized() * 1.175, dark_wood_mat, null, tower.transform, null, Vector3(0.0, r_yaw, -PI * 0.5))
		_add_mesh_part(tower, gz_eave_mesh, Vector3(0.0, 4.40, 0.0), dark_wood_mat, null, tower.transform)
		_add_mesh_part(tower, gz_roof_mesh, Vector3(0.0, 5.20, 0.0), red_mat, null, tower.transform)
		_add_mesh_part(tower, gz_finial_mesh, Vector3(0.0, 7.05, 0.0), gold_mat, null, tower.transform)
		# Warm glowing hanging lantern beneath the pavilion peak
		_add_mesh_part(tower, gz_lantern_mesh, Vector3(0.0, 3.65, 0.0), glow_mat, null, tower.transform, null, Vector3.ZERO, false)
		struct_root.add_child(tower)

	# 4. Rounded Timber Meadow Fences with pointed caps.
	for i in range(12):
		var ang := (TAU / 12.0) * float(i) + 0.12
		var dist := rng.randf_range(16.0, 64.0)
		var fx := cos(ang) * dist
		var fz := sin(ang) * dist
		if _get_normal(fx, fz).y < 0.88:
			continue
		if _path_distance(fx, fz) < 7.2:
			continue
		var fy := _get_height(fx, fz)
		var fence := Node3D.new()
		fence.position = Vector3(fx, fy - 0.08, fz)
		fence.rotation.y = ang + PI * 0.5
		for p in [-2.2, 0.0, 2.2]:
			_add_mesh_part(fence, fence_post_mesh, Vector3(p, 0.0, 0.0), wood_mat, null, fence.transform)
			_add_mesh_part(fence, fence_cap_mesh, Vector3(p, 1.20, 0.0), dark_wood_mat, null, fence.transform)
			_add_cyl_col(col_body, fence.transform, Vector3(p, 0.0, 0.0), 0.12, 1.25)
		_add_mesh_part(fence, fence_rail_mesh, Vector3(-2.35, 0.86, 0.0), dark_wood_mat, null, fence.transform, null, Vector3(0.0, 0.0, -PI * 0.5))
		_add_mesh_part(fence, fence_rail_mesh, Vector3(-2.35, 0.44, 0.0), wood_mat, null, fence.transform, null, Vector3(0.0, 0.0, -PI * 0.5))
		struct_root.add_child(fence)

	struct_root.add_child(col_body)
	add_child(struct_root)


func _add_stone_lantern(parent: Node3D, col_body: StaticBody3D, pos: Vector3, stone_mat: Material, glow_mat: Material) -> void:
	var lantern := Node3D.new()
	lantern.position = pos - Vector3(0.0, 0.08, 0.0)
	var base_mesh := StructureBuilder.build_tapered_cylinder(0.46, 0.34, 0.38, 6)
	var shaft_mesh := StructureBuilder.build_tapered_cylinder(0.20, 0.16, 0.92, 6)
	var tray_mesh := StructureBuilder.build_tapered_cylinder(0.22, 0.38, 0.22, 6)
	var core_mesh := StructureBuilder.build_tapered_cylinder(0.24, 0.24, 0.40, 6)
	var roof_mesh := StructureBuilder.build_flared_roof(0.62, 0.16, 0.36, 6, 1.65, 0.12)
	var finial_mesh := StructureBuilder.build_obelisk(0.11, 0.02, 0.16, 0.20, 6)

	_add_mesh_part(lantern, base_mesh, Vector3.ZERO, stone_mat, null, lantern.transform)
	_add_mesh_part(lantern, shaft_mesh, Vector3(0.0, 0.36, 0.0), stone_mat, null, lantern.transform)
	_add_mesh_part(lantern, tray_mesh, Vector3(0.0, 1.24, 0.0), stone_mat, null, lantern.transform)
	_add_mesh_part(lantern, core_mesh, Vector3(0.0, 1.44, 0.0), glow_mat, null, lantern.transform, null, Vector3.ZERO, false)
	_add_mesh_part(lantern, roof_mesh, Vector3(0.0, 1.82, 0.0), stone_mat, null, lantern.transform)
	_add_mesh_part(lantern, finial_mesh, Vector3(0.0, 2.15, 0.0), stone_mat, null, lantern.transform)
	_add_cyl_col(col_body, lantern.transform, Vector3.ZERO, 0.38, 2.0)
	parent.add_child(lantern)


func _add_box_part(parent: Node3D, local_pos: Vector3, size: Vector3, mat: Material, col_body: StaticBody3D, parent_xf: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = local_pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)

	if col_body:
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		col.transform = parent_xf * Transform3D(Basis.IDENTITY, local_pos)
		col_body.add_child(col)


func _build_kingdoms_and_graves() -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	var col_body := StaticBody3D.new()
	col_body.name = "LandmarkCollisions"

	var stone_mat := _make_struct_mat(Color(0.62, 0.60, 0.56), Color(0.46, 0.44, 0.42), 0.34, 0.22, 0.88, 0.0, false)
	var dark_stone_mat := _make_struct_mat(Color(0.35, 0.35, 0.39), Color(0.24, 0.24, 0.29), 0.38, 0.22, 0.88, 0.0, false)
	var roof_blue_mat := _make_struct_mat(Color(0.22, 0.34, 0.56), Color(0.14, 0.22, 0.38), 0.52, 0.20, 0.68, 0.08, true)
	var banner_red_mat := _make_struct_mat(Color(0.82, 0.16, 0.20), Color(0.58, 0.09, 0.13), 0.70, 0.14, 0.78, 0.0, false)
	var wood_mat := _make_struct_mat(Color(0.48, 0.31, 0.18), Color(0.33, 0.20, 0.11), 0.60, 0.18, 0.84, 0.0, false)
	var dark_wood_mat := _make_struct_mat(Color(0.28, 0.18, 0.11), Color(0.18, 0.11, 0.07), 0.65, 0.18, 0.84, 0.0, false)
	var plaster_mat := _make_struct_mat(Color(0.92, 0.88, 0.79), Color(0.78, 0.73, 0.64), 0.48, 0.14, 0.90, 0.0, false)
	var gold_mat := _make_struct_mat(Color(0.94, 0.75, 0.30), Color(0.72, 0.52, 0.16), 0.80, 0.10, 0.30, 0.82, false)
	var glow_green_mat := _make_struct_mat(Color(0.52, 1.0, 0.72), Color(0.32, 0.90, 0.56), 0.55, 0.10, 0.35, 0.0, false, Color(0.34, 0.92, 0.58), 1.55, 0.5)
	var glow_gold_mat := _make_struct_mat(Color(1.0, 0.88, 0.50), Color(1.0, 0.76, 0.34), 0.55, 0.10, 0.35, 0.0, false, Color(1.0, 0.78, 0.34), 1.65, 0.5)

	# --- Shared sculpted architectural meshes ---
	var castle_tower_skirt := StructureBuilder.build_tapered_cylinder(3.85, 3.25, 2.2, 10)
	var castle_tower_shaft := StructureBuilder.build_tapered_cylinder(3.25, 2.75, 13.0, 10)
	var castle_tower_corbel := StructureBuilder.build_tapered_cylinder(2.75, 3.55, 1.35, 10)
	var castle_tower_rim := StructureBuilder.build_tapered_cylinder(3.58, 3.55, 0.85, 10)
	var castle_tower_spire := StructureBuilder.build_flared_roof(3.95, 0.18, 6.2, 10, 1.78, 0.55)
	var castle_finial := StructureBuilder.build_obelisk(0.24, 0.06, 0.95, 1.15, 8)
	var castle_flag := StructureBuilder.build_banner(1.25, 2.65)
	var castle_wall_banner := StructureBuilder.build_banner(1.85, 5.2)

	var gate_turret_shaft := StructureBuilder.build_tapered_cylinder(2.05, 1.75, 11.4, 10)
	var gate_turret_corbel := StructureBuilder.build_tapered_cylinder(1.75, 2.35, 0.95, 10)
	var gate_turret_spire := StructureBuilder.build_flared_roof(2.65, 0.12, 4.4, 10, 1.75, 0.42)
	var gate_arch_mesh := StructureBuilder.build_curved_arch(7.4, 0.0, 3.85, 1.65, 2.65, 12)
	var castle_dais_mesh := StructureBuilder.build_tapered_cylinder(15.2, 14.8, 0.55, 8, PI / 8.0)

	var keep_pin_shaft := StructureBuilder.build_tapered_cylinder(1.55, 1.28, 18.8, 8)
	var keep_pin_spire := StructureBuilder.build_flared_roof(1.95, 0.08, 4.8, 8, 1.72, 0.36)
	var keep_gable_mesh := StructureBuilder.build_pitched_gable_roof(12.2, 9.2, 5.4, 1.05)
	var keep_center_turret := StructureBuilder.build_tapered_cylinder(1.85, 1.45, 3.6, 8)
	var keep_center_spire := StructureBuilder.build_flared_roof(2.25, 0.10, 5.2, 8, 1.8, 0.4)
	var keep_door_arch := StructureBuilder.build_curved_arch(3.2, 2.0, 1.8, 0.65, 0.95, 10)
	var lancet_win_mesh := StructureBuilder.build_rounded_headstone(1.15, 2.65, 0.24, 6)
	var slit_win_mesh := StructureBuilder.build_rounded_headstone(0.82, 2.25, 0.24, 6)

	var plaza_mesh := StructureBuilder.build_tapered_cylinder(7.6, 7.35, 0.34, 8, PI / 8.0)
	var cottage_post_mesh := StructureBuilder.build_tapered_cylinder(0.20, 0.18, 3.85, 6)
	var cottage_roof_mesh := StructureBuilder.build_pitched_gable_roof(5.8, 5.2, 3.25, 0.78)
	var chimney_mesh := StructureBuilder.build_tapered_cylinder(0.56, 0.40, 2.85, 8)
	var chimney_cap_mesh := StructureBuilder.build_flared_roof(0.68, 0.28, 0.42, 8, 1.5, 0.08)
	var cottage_door_arch := StructureBuilder.build_curved_arch(1.25, 1.25, 0.72, 0.24, 0.38, 8)
	var cottage_win_mesh := StructureBuilder.build_rounded_headstone(0.95, 1.15, 0.18, 6)

	var crypt_arch_mesh := StructureBuilder.build_curved_arch(5.6, 0.0, 2.95, 1.05, 1.25, 12)
	var crypt_pillar_mesh := StructureBuilder.build_tapered_cylinder(0.76, 0.60, 5.25, 8)
	var crypt_spire_mesh := StructureBuilder.build_flared_roof(0.95, 0.08, 2.15, 6, 1.68, 0.18)
	var grave_pier_mesh := StructureBuilder.build_tapered_cylinder(0.72, 0.58, 2.15, 8)
	var grave_pier_cap := StructureBuilder.build_obelisk(0.68, 0.06, 0.25, 0.72, 8)
	var obelisk_dais_a := StructureBuilder.build_tapered_cylinder(2.75, 2.35, 0.65, 8, PI / 8.0)
	var obelisk_dais_b := StructureBuilder.build_tapered_cylinder(1.85, 1.55, 0.65, 8, PI / 8.0)
	var obelisk_shaft := StructureBuilder.build_obelisk(1.02, 0.52, 5.65, 1.75, 8)
	var rune_bar_mesh := StructureBuilder.build_chamfered_box(Vector3(0.24, 2.55, 0.18), 0.04)

	# --- 1. GRAND ROYAL CASTLE at (0, -95) ---
	var castle_x := 0.0
	var castle_z := -95.0
	var cy := _get_height(castle_x, castle_z)
	var castle := Node3D.new()
	castle.name = "RoyalCastle"
	castle.position = Vector3(castle_x, cy - 0.55, castle_z)

	# Outer curtain walls with battered stone plinths & chamfered merlons (south opening faces spawn +Z)
	_add_chamfered_box_part(castle, Vector3(-11.4, 4.0, 14.0), Vector3(13.2, 8.0, 2.2), 0.18, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(11.4, 4.0, 14.0), Vector3(13.2, 8.0, 2.2), 0.18, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(-11.4, 0.85, 14.0), Vector3(13.8, 1.9, 2.9), 0.22, dark_stone_mat, null, castle.transform, false)
	_add_chamfered_box_part(castle, Vector3(11.4, 0.85, 14.0), Vector3(13.8, 1.9, 2.9), 0.22, dark_stone_mat, null, castle.transform, false)
	_add_chamfered_box_part(castle, Vector3(0.0, 4.0, -14.0), Vector3(36.0, 8.0, 2.2), 0.18, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(0.0, 0.85, -14.0), Vector3(36.4, 1.9, 2.9), 0.22, dark_stone_mat, null, castle.transform, false)
	_add_chamfered_box_part(castle, Vector3(-18.0, 4.0, 0.0), Vector3(2.2, 8.0, 28.0), 0.18, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(18.0, 4.0, 0.0), Vector3(2.2, 8.0, 28.0), 0.18, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(-18.0, 0.85, 0.0), Vector3(2.9, 1.9, 28.4), 0.22, dark_stone_mat, null, castle.transform, false)
	_add_chamfered_box_part(castle, Vector3(18.0, 0.85, 0.0), Vector3(2.9, 1.9, 28.4), 0.22, dark_stone_mat, null, castle.transform, false)

	# Octagonal paved courtyard dais (flush & walkable)
	_add_mesh_part(castle, castle_dais_mesh, Vector3(0.0, 0.02, -0.5), dark_stone_mat, null, castle.transform)
	# Chamfered crenellated battlements (merlons) along curtain walls
	for mx in range(-14, 15, 4):
		_add_chamfered_box_part(castle, Vector3(float(mx), 8.65, -14.0), Vector3(1.75, 1.35, 2.35), 0.16, dark_stone_mat, null, castle.transform, false)
		if absf(float(mx)) > 5.5:
			_add_chamfered_box_part(castle, Vector3(float(mx), 8.65, 14.0), Vector3(1.75, 1.35, 2.35), 0.16, dark_stone_mat, null, castle.transform, false)
	for mz in range(-10, 11, 4):
		_add_chamfered_box_part(castle, Vector3(-18.0, 8.65, float(mz)), Vector3(2.35, 1.35, 1.75), 0.16, dark_stone_mat, null, castle.transform, false)
		_add_chamfered_box_part(castle, Vector3(18.0, 8.65, float(mz)), Vector3(2.35, 1.35, 1.75), 0.16, dark_stone_mat, null, castle.transform, false)

	# Grand curved south gatehouse arch flanked by twin round turrets & waving banners
	_add_mesh_part(castle, gate_arch_mesh, Vector3(0.0, 4.95, 14.0), stone_mat, null, castle.transform)
	_add_chamfered_box_part(castle, Vector3(0.0, 9.65, 14.0), Vector3(9.4, 1.25, 2.7), 0.18, dark_stone_mat, null, castle.transform, false)
	for side in [-1.0, 1.0]:
		var gx: float = side * 4.85
		_add_mesh_part(castle, gate_turret_shaft, Vector3(gx, 0.0, 14.5), stone_mat, null, castle.transform)
		_add_mesh_part(castle, gate_turret_corbel, Vector3(gx, 11.2, 14.5), dark_stone_mat, null, castle.transform)
		_add_mesh_part(castle, gate_turret_spire, Vector3(gx, 12.1, 14.5), roof_blue_mat, null, castle.transform)
		_add_mesh_part(castle, castle_finial, Vector3(gx, 16.3, 14.5), gold_mat, null, castle.transform)
		_add_cyl_col(col_body, castle.transform, Vector3(gx, 0.0, 14.5), 1.95, 12.0)
		_add_mesh_part(castle, castle_wall_banner, Vector3(gx, 7.6, 16.65), banner_red_mat, null, castle.transform, null, Vector3(0.0, 0.0, -PI * 0.5))
		_add_stone_lantern(root, col_body, Vector3(castle_x + side * 5.2, _get_height(castle_x + side * 5.2, castle_z + 18.2), castle_z + 18.2), dark_stone_mat, glow_gold_mat)

	# 4 Tall Round Tapered Corner Towers with flared blue spires, gold finials & rippling banners
	for tx in [-18.0, 18.0]:
		for tz in [-14.0, 14.0]:
			_add_mesh_part(castle, castle_tower_skirt, Vector3(tx, 0.0, tz), dark_stone_mat, null, castle.transform)
			_add_mesh_part(castle, castle_tower_shaft, Vector3(tx, 1.85, tz), stone_mat, null, castle.transform)
			_add_mesh_part(castle, castle_tower_corbel, Vector3(tx, 14.65, tz), dark_stone_mat, null, castle.transform)
			_add_mesh_part(castle, castle_tower_rim, Vector3(tx, 15.95, tz), dark_stone_mat, null, castle.transform)
			_add_cyl_col(col_body, castle.transform, Vector3(tx, 0.0, tz), 3.35, 16.5)
			# Ring of 8 chamfered battlements around each round tower gallery
			for k in range(8):
				var a := (TAU / 8.0) * float(k)
				var mp := Vector3(tx + cos(a) * 3.15, 17.05, tz + sin(a) * 3.15)
				_add_chamfered_box_part(castle, mp, Vector3(0.95, 1.05, 0.95), 0.14, dark_stone_mat, null, castle.transform, false)
			# Glowing arched arrow-slit windows facing outward
			var win_z: float = float(tz) + (2.92 if float(tz) > 0.0 else -2.92)
			_add_mesh_part(castle, slit_win_mesh, Vector3(tx, 9.8, win_z), glow_gold_mat, null, castle.transform, null, Vector3.ZERO, false)
			_add_mesh_part(castle, castle_tower_spire, Vector3(tx, 16.6, tz), roof_blue_mat, null, castle.transform)
			_add_mesh_part(castle, castle_finial, Vector3(tx, 22.45, tz), gold_mat, null, castle.transform)
			_add_mesh_part(castle, castle_flag, Vector3(tx + 0.08, 24.0, tz), banner_red_mat, null, castle.transform)

	# Grand Inner Keep at north end with corner pinnacles, pitched gable roof, curved arch door & glowing lancet windows
	_add_chamfered_box_part(castle, Vector3(0.0, 9.0, -8.0), Vector3(12.2, 18.0, 9.2), 0.35, stone_mat, col_body, castle.transform)
	_add_chamfered_box_part(castle, Vector3(0.0, 1.15, -8.0), Vector3(13.2, 2.5, 10.2), 0.32, dark_stone_mat, null, castle.transform, false)
	for px in [-5.8, 5.8]:
		for pz in [-12.3, -3.7]:
			_add_mesh_part(castle, keep_pin_shaft, Vector3(px, 0.0, pz), stone_mat, null, castle.transform)
			_add_mesh_part(castle, keep_pin_spire, Vector3(px, 18.4, pz), roof_blue_mat, null, castle.transform)
			_add_mesh_part(castle, castle_finial, Vector3(px, 22.9, pz), gold_mat, null, castle.transform)
	_add_mesh_part(castle, keep_door_arch, Vector3(0.0, 1.85, -3.28), dark_stone_mat, null, castle.transform)
	_add_chamfered_box_part(castle, Vector3(0.0, 2.25, -3.45), Vector3(3.15, 4.5, 0.38), 0.06, wood_mat, null, castle.transform, false)
	for wx in [-3.4, 0.0, 3.4]:
		_add_mesh_part(castle, lancet_win_mesh, Vector3(wx, 11.4, -3.32), glow_gold_mat, null, castle.transform, null, Vector3.ZERO, false)
	_add_chamfered_box_part(castle, Vector3(0.0, 17.85, -8.0), Vector3(13.0, 1.25, 10.0), 0.22, dark_stone_mat, null, castle.transform, false)
	_add_mesh_part(castle, keep_gable_mesh, Vector3(0.0, 18.4, -8.0), roof_blue_mat, null, castle.transform)
	_add_mesh_part(castle, keep_center_turret, Vector3(0.0, 21.8, -8.0), stone_mat, null, castle.transform)
	_add_mesh_part(castle, keep_center_spire, Vector3(0.0, 25.0, -8.0), roof_blue_mat, null, castle.transform)
	_add_mesh_part(castle, castle_finial, Vector3(0.0, 29.85, -8.0), gold_mat, null, castle.transform)
	_add_mesh_part(castle, castle_flag, Vector3(0.08, 31.35, -8.0), banner_red_mat, null, castle.transform)

	root.add_child(castle)
	_spawn_chest(root, Vector3(castle_x - 10.0, _get_height(castle_x - 10.0, castle_z - 10.0), castle_z - 10.0), "royal_claymore", 200)
	_spawn_chest(root, Vector3(castle_x + 10.0, _get_height(castle_x + 10.0, castle_z - 10.0), castle_z - 10.0), "royal_plate", 200)

	# --- 2. OUTPOST KINGDOMS / VILLAGES (pitched gable cottages on octagonal plazas) ---
	var kingdoms := [
		{"pos": Vector2(95.0, -25.0), "loot": "knights_pauldron"},
		{"pos": Vector2(-105.0, 45.0), "loot": "ember_greatsword"},
	]
	for k in kingdoms:
		var kp: Vector2 = k["pos"]
		var k_center_y := _get_height(kp.x, kp.y)
		_add_mesh_part(root, plaza_mesh, Vector3(kp.x, k_center_y - 0.14, kp.y), stone_mat, null, Transform3D.IDENTITY)
		var house_offsets := [Vector2(-10, -8), Vector2(10, -6), Vector2(-11, 9), Vector2(9, 10)]
		for ho in house_offsets:
			var hx: float = kp.x + ho.x
			var hz: float = kp.y + ho.y
			var hy := _get_height(hx, hz)
			var h := Node3D.new()
			h.position = Vector3(hx, hy - 0.35, hz)
			h.rotation.y = atan2(kp.x - hx, kp.y - hz)
			_add_chamfered_box_part(h, Vector3(0.0, 0.50, 0.0), Vector3(6.05, 1.15, 5.45), 0.18, stone_mat, null, h.transform, false)
			_add_chamfered_box_part(h, Vector3(0.0, 2.05, 0.0), Vector3(5.6, 3.3, 5.0), 0.14, plaster_mat, col_body, h.transform)
			for bx in [-2.82, 2.82]:
				for bz in [-2.52, 2.52]:
					_add_mesh_part(h, cottage_post_mesh, Vector3(bx, 0.0, bz), dark_wood_mat, null, h.transform)
			_add_chamfered_box_part(h, Vector3(0.0, 3.62, 0.0), Vector3(6.05, 0.28, 5.45), 0.08, wood_mat, null, h.transform, false)
			_add_mesh_part(h, cottage_roof_mesh, Vector3(0.0, 3.75, 0.0), roof_blue_mat, null, h.transform)
			_add_mesh_part(h, chimney_mesh, Vector3(1.55, 4.35, -1.15), stone_mat, null, h.transform)
			_add_mesh_part(h, chimney_cap_mesh, Vector3(1.55, 7.12, -1.15), dark_stone_mat, null, h.transform)
			# Arched framed timber door & warm arched glowing windows
			_add_mesh_part(h, cottage_door_arch, Vector3(0.0, 0.72, 2.52), stone_mat, null, h.transform)
			_add_chamfered_box_part(h, Vector3(0.0, 1.32, 2.55), Vector3(1.22, 2.15, 0.24), 0.05, wood_mat, null, h.transform, false)
			_add_mesh_part(h, cottage_win_mesh, Vector3(-1.65, 1.85, 2.56), glow_gold_mat, null, h.transform, null, Vector3.ZERO, false)
			_add_mesh_part(h, cottage_win_mesh, Vector3(1.65, 1.85, 2.56), glow_gold_mat, null, h.transform, null, Vector3.ZERO, false)
			root.add_child(h)
		var ly := _get_height(kp.x, kp.y)
		_add_stone_lantern(root, col_body, Vector3(kp.x, ly, kp.y), stone_mat, glow_gold_mat)
		_spawn_chest(root, Vector3(kp.x + 3.2, _get_height(kp.x + 3.2, kp.y + 1.5), kp.y + 1.5), String(k["loot"]), 160)

	# --- 3. ATMOSPHERIC GRAVEYARDS (gothic arches, rounded headstones, rune obelisks) ---
	var graveyards := [
		{"pos": Vector2(-72.0, -88.0), "loot": "cryptbone_mail"},
		{"pos": Vector2(58.0, 92.0), "loot": "moonlight_cleaver"},
		{"pos": Vector2(132.0, 85.0), "loot": "ember_draught"},
	]
	var headstone_meshes: Array[ArrayMesh] = [
		StructureBuilder.build_rounded_headstone(0.88, 1.55, 0.34, 7),
		StructureBuilder.build_rounded_headstone(0.76, 1.85, 0.30, 8),
		StructureBuilder.build_rounded_headstone(0.96, 1.32, 0.38, 6),
	]
	for g in graveyards:
		var gp: Vector2 = g["pos"]
		var gy := _get_height(gp.x, gp.y)
		# Sculpted Gothic Entrance Arch with twin mini-spires
		var arch := Node3D.new()
		arch.position = Vector3(gp.x, gy - 0.18, gp.y + 12.0)
		for side in [-1.0, 1.0]:
			var ax: float = side * 3.1
			_add_mesh_part(arch, crypt_pillar_mesh, Vector3(ax, 0.0, 0.0), dark_stone_mat, null, arch.transform)
			_add_mesh_part(arch, crypt_spire_mesh, Vector3(ax, 5.15, 0.0), dark_stone_mat, null, arch.transform)
			_add_cyl_col(col_body, arch.transform, Vector3(ax, 0.0, 0.0), 0.72, 5.4)
		_add_mesh_part(arch, crypt_arch_mesh, Vector3(0.0, 4.35, 0.0), dark_stone_mat, null, arch.transform)
		root.add_child(arch)

		# Carved rounded/pointed headstones on beveled plinths with tapered crosses
		var idx := 0
		for gx_i in [-6.0, -2.5, 2.5, 6.0]:
			for gz_i in [-6.0, -1.5, 3.0]:
				var tx: float = gp.x + gx_i + sin(gx_i * 2.1 + gz_i) * 0.45
				var tz: float = gp.y + gz_i + cos(gz_i * 1.9 + gx_i) * 0.45
				var ty := _get_height(tx, tz)
				var tomb := Node3D.new()
				tomb.position = Vector3(tx, ty - 0.12, tz)
				tomb.rotation.y = sin(tx + tz) * 0.25
				tomb.rotation.z = cos(tx * 0.7) * 0.08
				_add_chamfered_box_part(tomb, Vector3(0.0, 0.14, 0.0), Vector3(1.12, 0.30, 0.56), 0.06, dark_stone_mat, null, tomb.transform, false)
				_add_mesh_part(tomb, headstone_meshes[idx % headstone_meshes.size()], Vector3(0.0, 0.22, 0.0), stone_mat, null, tomb.transform)
				_add_cyl_col(col_body, tomb.transform, Vector3.ZERO, 0.46, 1.55)
				if idx % 2 == 0:
					_add_chamfered_box_part(tomb, Vector3(0.0, 2.02, 0.0), Vector3(0.16, 0.68, 0.16), 0.04, dark_stone_mat, null, tomb.transform, false)
					_add_chamfered_box_part(tomb, Vector3(0.0, 2.08, 0.0), Vector3(0.52, 0.14, 0.14), 0.03, dark_stone_mat, null, tomb.transform, false)
				root.add_child(tomb)
				idx += 1

		# Chamfered perimeter walls with sculpted corner piers & pyramid caps
		_add_chamfered_box_part(root, Vector3(gp.x, gy + 0.68, gp.y - 12.0), Vector3(18.0, 1.55, 0.96), 0.14, dark_stone_mat, col_body, Transform3D.IDENTITY)
		_add_chamfered_box_part(root, Vector3(gp.x - 9.0, gy + 0.68, gp.y), Vector3(0.96, 1.55, 24.0), 0.14, dark_stone_mat, col_body, Transform3D.IDENTITY)
		_add_chamfered_box_part(root, Vector3(gp.x + 9.0, gy + 0.68, gp.y), Vector3(0.96, 1.55, 24.0), 0.14, dark_stone_mat, col_body, Transform3D.IDENTITY)
		for cx in [-9.0, 9.0]:
			for cz in [-12.0, 12.0]:
				var px: float = gp.x + cx
				var pz: float = gp.y + cz
				_add_mesh_part(root, grave_pier_mesh, Vector3(px, gy - 0.12, pz), stone_mat, null, Transform3D.IDENTITY)
				_add_mesh_part(root, grave_pier_cap, Vector3(px, gy + 1.98, pz), dark_stone_mat, null, Transform3D.IDENTITY)

		# Layered octagonal dais + tapered 8-sided rune obelisk
		_add_mesh_part(root, obelisk_dais_a, Vector3(gp.x, gy - 0.12, gp.y - 9.0), stone_mat, null, Transform3D.IDENTITY)
		_add_mesh_part(root, obelisk_dais_b, Vector3(gp.x, gy + 0.48, gp.y - 9.0), dark_stone_mat, null, Transform3D.IDENTITY)
		_add_mesh_part(root, obelisk_shaft, Vector3(gp.x, gy + 1.05, gp.y - 9.0), dark_stone_mat, null, Transform3D.IDENTITY)
		_add_cyl_col(col_body, Transform3D.IDENTITY, Vector3(gp.x, gy, gp.y - 9.0), 1.45, 7.2)
		_add_mesh_part(root, rune_bar_mesh, Vector3(gp.x, gy + 3.65, gp.y - 8.15), glow_green_mat, null, Transform3D.IDENTITY, null, Vector3.ZERO, false)
		_add_mesh_part(root, rune_bar_mesh, Vector3(gp.x, gy + 3.65, gp.y - 9.85), glow_green_mat, null, Transform3D.IDENTITY, null, Vector3.ZERO, false)

		_add_stone_lantern(root, col_body, Vector3(gp.x - 4.8, _get_height(gp.x - 4.8, gp.y + 9.0), gp.y + 9.0), dark_stone_mat, glow_green_mat)
		_add_stone_lantern(root, col_body, Vector3(gp.x + 4.8, _get_height(gp.x + 4.8, gp.y + 9.0), gp.y + 9.0), dark_stone_mat, glow_green_mat)
		_spawn_chest(root, Vector3(gp.x, _get_height(gp.x, gp.y - 6.0), gp.y - 6.0), String(g["loot"]), 180)

	# --- 4. SCATTERED MEADOW TREASURE CHESTS ---
	var extra_chests := [
		{"pos": Vector2(22.0, -28.0), "loot": "soul_shard"},
		{"pos": Vector2(-34.0, -18.0), "loot": "golden_seed"},
		{"pos": Vector2(12.0, 42.0), "loot": "ember_draught"},
	]
	for ec in extra_chests:
		var ep: Vector2 = ec["pos"]
		_spawn_chest(root, Vector3(ep.x, _get_height(ep.x, ep.y), ep.y), String(ec["loot"]), 100)

	# --- 5. SCATTERED BONFIRES (2 boss-locked until their guardian falls) ---
	_spawn_bonfire(root, "meadow_shrine", "Meadow Shrine", 6.0, -8.0, "", "")
	_spawn_bonfire(root, "outpost_east", "Outpost Courtyard", 88.0, -18.0, "", "")
	_spawn_bonfire(root, "ember_ruins", "Ember Ruins", -98.0, 38.0, "", "")
	_spawn_bonfire(root, "sunlit_crossroads", "Sunlit Crossroads", 24.0, 56.0, "", "")
	_spawn_bonfire(root, "royal_castle", "Royal Castle Altar", 0.0, -82.0, "Boss_Sif", "Sif, Warden of the Castle")
	_spawn_bonfire(root, "graveyard_crypt", "Graveyard Crypt", -72.0, -75.0, "Boss_Marrow", "Marrow, Reaper of the Graves")

	root.add_child(col_body)
	add_child(root)


func _spawn_bonfire(parent: Node3D, id: String, title: String, x: float, z: float, boss_id: String, boss_title: String) -> void:
	var bf := BonfireScript.new() as StaticBody3D
	bf.name = "Bonfire_%s" % id
	bf.bonfire_id = id
	bf.display_name = title
	bf.boss_lock_id = boss_id
	bf.boss_lock_title = boss_title
	bf.position = Vector3(x, _get_height(x, z), z)
	parent.add_child(bf)


func _spawn_chest(parent: Node3D, pos: Vector3, item_id: String, bonus_souls: int) -> void:
	var chest := StaticBody3D.new()
	chest.name = "Chest_%s_%d_%d" % [item_id, int(round(pos.x)), int(round(pos.z))]
	chest.set_script(LootChestScript)
	chest.set("loot_item_id", item_id)
	chest.set("souls_bonus", bonus_souls)
	chest.position = pos
	parent.add_child(chest)


func _build_clouds() -> void:
	if cloud_count <= 0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5555
	var puff_transforms: Array[Transform3D] = []

	for i in range(cloud_count):
		var x := rng.randf_range(-140.0, 140.0)
		var z := rng.randf_range(-140.0, 140.0)
		var y := rng.randf_range(46.0, 68.0)
		var s := rng.randf_range(3.5, 6.8)
		var yaw := rng.randf_range(0.0, TAU)
		var base_xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * 0.55, s)), Vector3(x, y, z))

		puff_transforms.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.5, 1.0, 1.0)), Vector3.ZERO))
		puff_transforms.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.85, 0.9)), Vector3(1.4, -0.1, 0.2)))
		puff_transforms.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.05, 0.8, 0.95)), Vector3(-1.3, -0.15, -0.15)))
		puff_transforms.append(base_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 0.95, 0.9)), Vector3(0.2, 0.55, 0.0)))

	var cloud_root := Node3D.new()
	cloud_root.name = "Clouds"
	add_child(cloud_root)

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 2.0
	puff_mesh.height = 3.2
	puff_mesh.radial_segments = 10
	puff_mesh.rings = 5
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.98, 0.98, 1.0)
	cloud_mat.roughness = 0.95
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_multimesh(cloud_root, "CloudPuffs", puff_mesh, cloud_mat, puff_transforms, Vector3.ZERO, false)


func _add_chunked_multimesh(
	parent: Node3D,
	group_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	local_offset: Vector3,
	chunks_per_side: int,
	max_dist: float,
	cast_shadow: bool
) -> void:
	var group_root := Node3D.new()
	group_root.name = group_name
	parent.add_child(group_root)

	var half := terrain_size * 0.5
	var chunk_size := terrain_size / float(chunks_per_side)
	var buckets: Array = []
	buckets.resize(chunks_per_side * chunks_per_side)
	for i in range(buckets.size()):
		buckets[i] = []

	for xf in transforms:
		var cx := clampi(int((xf.origin.x + half) / chunk_size), 0, chunks_per_side - 1)
		var cz := clampi(int((xf.origin.z + half) / chunk_size), 0, chunks_per_side - 1)
		buckets[cz * chunks_per_side + cx].append(xf)

	var offset_xf := Transform3D(Basis.IDENTITY, local_offset)
	for cz in range(chunks_per_side):
		for cx in range(chunks_per_side):
			var list: Array = buckets[cz * chunks_per_side + cx]
			if list.is_empty():
				continue
			var center_x := -half + (float(cx) + 0.5) * chunk_size
			var center_z := -half + (float(cz) + 0.5) * chunk_size
			var center := Vector3(center_x, _get_height(center_x, center_z), center_z)

			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in range(list.size()):
				var world_xf: Transform3D = list[i] * offset_xf
				mm.set_instance_transform(i, Transform3D(world_xf.basis, world_xf.origin - center))

			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%d_%d" % [group_name, cx, cz]
			mmi.position = center
			mmi.multimesh = mm
			mmi.material_override = material
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = max_dist
			group_root.add_child(mmi)


func _add_chunked_lod_multimesh(
	parent: Node3D,
	group_name: String,
	mesh_hi: Mesh,
	mesh_lo: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	local_offset: Vector3,
	chunks_per_side: int,
	lod_switch_dist: float,
	max_dist: float
) -> void:
	var group_root := Node3D.new()
	group_root.name = group_name
	parent.add_child(group_root)

	var half := terrain_size * 0.5
	var chunk_size := terrain_size / float(chunks_per_side)
	var buckets: Array = []
	buckets.resize(chunks_per_side * chunks_per_side)
	for i in range(buckets.size()):
		buckets[i] = []

	for xf in transforms:
		var cx := clampi(int((xf.origin.x + half) / chunk_size), 0, chunks_per_side - 1)
		var cz := clampi(int((xf.origin.z + half) / chunk_size), 0, chunks_per_side - 1)
		buckets[cz * chunks_per_side + cx].append(xf)

	var offset_xf := Transform3D(Basis.IDENTITY, local_offset)
	for cz in range(chunks_per_side):
		for cx in range(chunks_per_side):
			var list: Array = buckets[cz * chunks_per_side + cx]
			if list.is_empty():
				continue
			var center_x := -half + (float(cx) + 0.5) * chunk_size
			var center_z := -half + (float(cz) + 0.5) * chunk_size
			var center := Vector3(center_x, _get_height(center_x, center_z), center_z)

			var mm_hi := MultiMesh.new()
			mm_hi.transform_format = MultiMesh.TRANSFORM_3D
			mm_hi.mesh = mesh_hi
			mm_hi.instance_count = list.size()

			var mm_lo := MultiMesh.new()
			mm_lo.transform_format = MultiMesh.TRANSFORM_3D
			mm_lo.mesh = mesh_lo
			mm_lo.instance_count = list.size()

			for i in range(list.size()):
				var world_xf: Transform3D = list[i] * offset_xf
				var local_xf := Transform3D(world_xf.basis, world_xf.origin - center)
				mm_hi.set_instance_transform(i, local_xf)
				mm_lo.set_instance_transform(i, local_xf)

			var mmi_hi := MultiMeshInstance3D.new()
			mmi_hi.name = "%s_LOD0_%d_%d" % [group_name, cx, cz]
			mmi_hi.position = center
			mmi_hi.multimesh = mm_hi
			mmi_hi.material_override = material
			mmi_hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mmi_hi.visibility_range_end = lod_switch_dist
			group_root.add_child(mmi_hi)

			var mmi_lo := MultiMeshInstance3D.new()
			mmi_lo.name = "%s_LOD1_%d_%d" % [group_name, cx, cz]
			mmi_lo.position = center
			mmi_lo.multimesh = mm_lo
			mmi_lo.material_override = material
			mmi_lo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_lo.visibility_range_begin = lod_switch_dist
			mmi_lo.visibility_range_end = max_dist
			group_root.add_child(mmi_lo)


func _add_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	local_offset: Vector3,
	cast_shadow: bool
) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()

	var offset_xf := Transform3D(Basis.IDENTITY, local_offset)
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i] * offset_xf)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
