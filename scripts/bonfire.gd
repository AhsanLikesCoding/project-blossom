extends StaticBody3D

signal bonfire_state_changed(bonfire: Node3D)

@export var bonfire_id: String = ""
@export var display_name: String = "Bonfire"
@export var boss_lock_id: String = ""
@export var boss_lock_title: String = ""

var unlocked: bool = true
var lit: bool = false

var _flame_outer: MeshInstance3D = null
var _flame_inner: MeshInstance3D = null
var _fire_light: OmniLight3D = null
var _ember_particles: GPUParticles3D = null
var _seal_ring: MeshInstance3D = null
var _sword_root: Node3D = null
var _flicker_time: float = 0.0
var _unlock_flash: float = 0.0
var _ignite_flare: float = 0.0


func _ready() -> void:
	add_to_group("bonfires")
	if boss_lock_id != "":
		unlocked = false
	_build_visuals()
	_apply_state_visuals()


func _build_visuals() -> void:
	# Ash mound
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_color = Color(0.22, 0.20, 0.19)
	ash_mat.roughness = 0.96
	var ash_mesh := CylinderMesh.new()
	ash_mesh.top_radius = 0.62
	ash_mesh.bottom_radius = 1.05
	ash_mesh.height = 0.36
	ash_mesh.radial_segments = 12
	var ash := MeshInstance3D.new()
	ash.mesh = ash_mesh
	ash.position = Vector3(0.0, 0.18, 0.0)
	ash.material_override = ash_mat
	add_child(ash)

	# Stone ring
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.42, 0.41, 0.39)
	stone_mat.roughness = 0.92
	var stone_mesh := BoxMesh.new()
	stone_mesh.size = Vector3(0.36, 0.24, 0.30)
	for i in range(9):
		var a := (TAU / 9.0) * float(i)
		var st := MeshInstance3D.new()
		st.mesh = stone_mesh
		st.position = Vector3(cos(a) * 0.96, 0.12, sin(a) * 0.96)
		st.rotation = Vector3(0.08 * sin(float(i) * 2.1), -a, 0.06 * cos(float(i) * 1.7))
		st.material_override = stone_mat
		add_child(st)

	# Charred bones / logs inside ash
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.18, 0.12, 0.09)
	wood_mat.roughness = 0.92
	for i in range(4):
		var a := float(i) * (PI * 0.5) + 0.3
		var log_m := CylinderMesh.new()
		log_m.top_radius = 0.06
		log_m.bottom_radius = 0.08
		log_m.height = 0.95
		var lg := MeshInstance3D.new()
		lg.mesh = log_m
		lg.position = Vector3(cos(a) * 0.18, 0.24, sin(a) * 0.18)
		lg.rotation = Vector3(0.95, a, 0.12)
		lg.material_override = wood_mat
		add_child(lg)

	# Coiled iron greatsword plunged into the ash mound
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.32, 0.34, 0.38)
	blade_mat.metallic = 0.85
	blade_mat.roughness = 0.34
	var sword_root := Node3D.new()
	sword_root.position = Vector3(0.0, 0.30, 0.0)
	sword_root.rotation = Vector3(0.12, 0.4, -0.10)
	_sword_root = sword_root
	add_child(sword_root)

	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.10, 1.38, 0.03)
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.58, 0.0)
	blade.material_override = blade_mat
	sword_root.add_child(blade)

	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.46, 0.07, 0.09)
	guard.mesh = gm
	guard.position = Vector3(0.0, 1.18, 0.0)
	guard.material_override = blade_mat
	sword_root.add_child(guard)

	var grip := MeshInstance3D.new()
	var grip_m := CylinderMesh.new()
	grip_m.top_radius = 0.038
	grip_m.bottom_radius = 0.042
	grip_m.height = 0.34
	grip.mesh = grip_m
	grip.position = Vector3(0.0, 1.37, 0.0)
	grip.material_override = blade_mat
	sword_root.add_child(grip)

	var pommel := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.068
	pommel.mesh = pm
	pommel.position = Vector3(0.0, 1.56, 0.0)
	pommel.material_override = blade_mat
	sword_root.add_child(pommel)

	# Flame cones (visible when lit)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(1.0, 0.42, 0.08, 0.88)
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var outer_mesh := CylinderMesh.new()
	outer_mesh.top_radius = 0.04
	outer_mesh.bottom_radius = 0.42
	outer_mesh.height = 1.25
	outer_mesh.radial_segments = 10
	_flame_outer = MeshInstance3D.new()
	_flame_outer.mesh = outer_mesh
	_flame_outer.position = Vector3(0.0, 0.88, 0.0)
	_flame_outer.material_override = outer_mat
	add_child(_flame_outer)

	var inner_mat := StandardMaterial3D.new()
	inner_mat.albedo_color = Color(1.0, 0.88, 0.36, 0.94)
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner_mesh := CylinderMesh.new()
	inner_mesh.top_radius = 0.02
	inner_mesh.bottom_radius = 0.24
	inner_mesh.height = 0.86
	inner_mesh.radial_segments = 8
	_flame_inner = MeshInstance3D.new()
	_flame_inner.mesh = inner_mesh
	_flame_inner.position = Vector3(0.0, 0.68, 0.0)
	_flame_inner.material_override = inner_mat
	add_child(_flame_inner)

	# Warm bonfire OmniLight3D
	_fire_light = OmniLight3D.new()
	_fire_light.position = Vector3(0.0, 1.35, 0.0)
	_fire_light.light_color = Color(1.0, 0.64, 0.24)
	_fire_light.light_energy = 0.0
	_fire_light.omni_range = 14.0
	_fire_light.shadow_enabled = false
	add_child(_fire_light)

	# Rising ember particles
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.28, 0.14, 0.28)
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 20.0
	proc.initial_velocity_min = 1.2
	proc.initial_velocity_max = 2.6
	proc.gravity = Vector3(0.0, 0.55, 0.0)
	proc.scale_min = 0.6
	proc.scale_max = 1.25
	var ember_mesh := BoxMesh.new()
	ember_mesh.size = Vector3(0.06, 0.08, 0.06)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.68, 0.18)
	ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ember_mesh.material = ember_mat
	_ember_particles = GPUParticles3D.new()
	_ember_particles.position = Vector3(0.0, 0.65, 0.0)
	_ember_particles.amount = 28
	_ember_particles.lifetime = 1.15
	_ember_particles.emitting = false
	_ember_particles.process_material = proc
	_ember_particles.draw_pass_1 = ember_mesh
	add_child(_ember_particles)

	# Boss-seal spectral ring (visible while locked)
	var seal_mat := StandardMaterial3D.new()
	seal_mat.albedo_color = Color(0.56, 0.34, 0.98, 0.68)
	seal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	seal_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var seal_mesh := TorusMesh.new()
	seal_mesh.inner_radius = 0.92
	seal_mesh.outer_radius = 1.06
	seal_mesh.rings = 20
	seal_mesh.ring_segments = 8
	_seal_ring = MeshInstance3D.new()
	_seal_ring.mesh = seal_mesh
	_seal_ring.position = Vector3(0.0, 0.72, 0.0)
	_seal_ring.material_override = seal_mat
	add_child(_seal_ring)

	# Jolt-safe uniform collision cylinder for the ash mound
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.85
	cyl.height = 0.75
	col.shape = cyl
	col.position = Vector3(0.0, 0.38, 0.0)
	add_child(col)


func _process(delta: float) -> void:
	_flicker_time += delta
	if _unlock_flash > 0.0:
		_unlock_flash = maxf(0.0, _unlock_flash - delta)
	if _ignite_flare > 0.0:
		_ignite_flare = maxf(0.0, _ignite_flare - delta)
	if _seal_ring and _seal_ring.visible:
		_seal_ring.rotation.y += delta * 1.4
		_seal_ring.rotation.x = sin(_flicker_time * 1.9) * 0.16
		_seal_ring.position.y = 0.72 + sin(_flicker_time * 2.6) * 0.10
		var sp := 1.0 + 0.06 * sin(_flicker_time * 4.2)
		_seal_ring.scale = Vector3(sp, sp, sp)
	if _sword_root:
		var tremor := _ignite_flare * 0.06 * sin(_flicker_time * 48.0)
		_sword_root.rotation = Vector3(0.12 + tremor, 0.4, -0.10 - tremor * 0.8)
	if lit:
		var f := 0.88 + 0.14 * sin(_flicker_time * 12.5) + 0.09 * sin(_flicker_time * 21.3)
		var sway_x := sin(_flicker_time * 6.4) * 0.08 + cos(_flicker_time * 10.7) * 0.04
		var sway_z := cos(_flicker_time * 5.8) * 0.08 + sin(_flicker_time * 9.3) * 0.04
		var flare_boost := 1.0 + sin(clampf(_ignite_flare / 0.85, 0.0, 1.0) * PI) * 1.15
		if _flame_outer:
			_flame_outer.scale = Vector3(
				(0.94 + 0.10 * sin(_flicker_time * 11.0)) * (1.0 + _ignite_flare * 0.45),
				f * flare_boost,
				(0.94 + 0.10 * cos(_flicker_time * 9.8)) * (1.0 + _ignite_flare * 0.45)
			)
			_flame_outer.rotation = Vector3(sway_x, _flame_outer.rotation.y + delta * 1.8, sway_z)
		if _flame_inner:
			_flame_inner.scale = Vector3(
				0.96 + 0.08 * cos(_flicker_time * 14.0),
				(0.86 + 0.24 * sin(_flicker_time * 18.5)) * flare_boost,
				0.96 + 0.08 * sin(_flicker_time * 13.0)
			)
			_flame_inner.rotation = Vector3(-sway_x * 1.2, _flame_inner.rotation.y - delta * 2.6, -sway_z * 1.2)
		if _fire_light:
			_fire_light.light_energy = 3.2 * f * (1.0 + _ignite_flare * 0.9) + _unlock_flash * 3.0
	elif _unlock_flash > 0.0 and _fire_light:
		_fire_light.light_energy = _unlock_flash * 4.5
	elif _fire_light:
		_fire_light.light_energy = 0.0


func _apply_state_visuals() -> void:
	if _seal_ring:
		_seal_ring.visible = not unlocked
	if _flame_outer:
		_flame_outer.visible = lit
	if _flame_inner:
		_flame_inner.visible = lit
	if _ember_particles:
		_ember_particles.emitting = lit
	if _fire_light and not lit and _unlock_flash <= 0.0:
		_fire_light.light_energy = 0.0


func is_unlocked() -> bool:
	return unlocked


func is_lit() -> bool:
	return lit


func force_unlock_visual() -> void:
	if unlocked:
		return
	unlocked = true
	_unlock_flash = 1.4
	_apply_state_visuals()


func force_light_visual() -> void:
	if lit:
		return
	unlocked = true
	lit = true
	_unlock_flash = 1.1
	_ignite_flare = 0.85
	_apply_state_visuals()


func unlock_bonfire() -> bool:
	if unlocked:
		return false
	unlocked = true
	_unlock_flash = 1.4
	_apply_state_visuals()
	bonfire_state_changed.emit(self)
	return true


func light_bonfire() -> bool:
	if not unlocked or lit:
		return false
	lit = true
	_unlock_flash = 1.1
	_ignite_flare = 0.85
	_apply_state_visuals()
	bonfire_state_changed.emit(self)
	return true


func get_travel_position() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 2.6)
