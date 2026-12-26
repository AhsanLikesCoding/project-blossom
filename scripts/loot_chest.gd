extends StaticBody3D

@export var loot_item_id: String = "soul_shard"
@export var souls_bonus: int = 100

var _opened: bool = false
var _lid: Node3D = null
var _glow: MeshInstance3D = null
var _body_root: Node3D = null
var _open_anim_time: float = -1.0
var _beam: MeshInstance3D = null
var _idle_t: float = 0.0


func _ready() -> void:
	add_to_group("loot_chests")
	_build_visual()


func _build_visual() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.25, 0.13)
	wood_mat.roughness = 0.85

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.76, 0.28)
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.26

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.88, 0.36, 0.9)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.25, 0.95, 0.85)
	col.shape = bs
	col.position = Vector3(0.0, 0.48, 0.0)
	add_child(col)

	_body_root = Node3D.new()
	add_child(_body_root)

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.56, 0.8)
	base.mesh = bm
	base.position = Vector3(0.0, 0.28, 0.0)
	base.material_override = wood_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_body_root.add_child(base)

	var trim := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.26, 0.10, 0.86)
	trim.mesh = tm
	trim.position = Vector3(0.0, 0.54, 0.0)
	trim.material_override = gold_mat
	_body_root.add_child(trim)

	var lock := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.22, 0.24, 0.12)
	lock.mesh = lm
	lock.position = Vector3(0.0, 0.46, 0.43)
	lock.material_override = gold_mat
	_body_root.add_child(lock)

	_lid = Node3D.new()
	_lid.position = Vector3(0.0, 0.56, -0.4)
	_body_root.add_child(_lid)

	var lid_mesh := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(1.22, 0.30, 0.82)
	lid_mesh.mesh = lbm
	lid_mesh.position = Vector3(0.0, 0.15, 0.4)
	lid_mesh.material_override = wood_mat
	lid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_lid.add_child(lid_mesh)

	_glow = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.22
	gm.height = 0.44
	_glow.mesh = gm
	_glow.position = Vector3(0.0, 0.92, 0.0)
	_glow.material_override = glow_mat
	_body_root.add_child(_glow)

	# Celebratory golden light pillar that bursts upward on opening
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color(1.0, 0.88, 0.38, 0.0)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.58
	beam_mesh.bottom_radius = 0.32
	beam_mesh.height = 2.6
	beam_mesh.radial_segments = 12
	_beam = MeshInstance3D.new()
	_beam.mesh = beam_mesh
	_beam.position = Vector3(0.0, 1.55, 0.0)
	_beam.material_override = beam_mat
	_beam.visible = false
	add_child(_beam)


func _process(delta: float) -> void:
	_idle_t += delta
	if _opened and _lid:
		if _open_anim_time >= 0.0:
			_open_anim_time += delta
			# Phase 1: brief anticipation squash (0..0.11s), then springy lid fling with bounce overshoot!
			if _open_anim_time < 0.11:
				var p := _open_anim_time / 0.11
				var sq := sin(p * PI)
				if _body_root:
					_body_root.scale = Vector3(1.0 + 0.12 * sq, 1.0 - 0.14 * sq, 1.0 + 0.12 * sq)
			else:
				var ot := _open_anim_time - 0.11
				# Underdamped spring opening to -1.72 rad with juicy lid bounce
				var spring := 1.0 - exp(-7.5 * ot) * cos(ot * 13.5)
				_lid.rotation.x = clampf(-1.72 * spring, -2.02, 0.0)
				if _body_root:
					var pop := exp(-10.0 * ot) * sin(ot * 18.0)
					_body_root.scale = Vector3(1.0 - 0.08 * pop, 1.0 + 0.12 * pop, 1.0 - 0.08 * pop)
				if _beam:
					var bt := clampf(ot / 0.95, 0.0, 1.0)
					_beam.visible = bt < 1.0
					_beam.rotation.y += delta * 2.4
					_beam.scale = Vector3(lerpf(0.45, 1.35, bt), lerpf(0.3, 1.25, sin(bt * PI)), lerpf(0.45, 1.35, bt))
					var bmat := _beam.material_override as StandardMaterial3D
					if bmat:
						bmat.albedo_color.a = sin(bt * PI) * 0.65
				if ot > 1.2:
					_open_anim_time = -1.0
					if _body_root:
						_body_root.scale = Vector3.ONE
					if _beam:
						_beam.visible = false
		else:
			_lid.rotation.x = lerpf(_lid.rotation.x, -1.72, 10.0 * delta)
	elif _glow:
		_glow.position.y = 0.95 + sin(_idle_t * 3.2) * 0.13
		var pulse := 0.92 + 0.14 * sin(_idle_t * 5.2)
		_glow.scale = Vector3.ONE * pulse
		# Subtle inviting lid anticipation flutter every few seconds
		if _lid:
			var rattle := pow(maxf(0.0, sin(_idle_t * 1.4)), 24.0) * sin(_idle_t * 34.0) * 0.045
			_lid.rotation.x = rattle


func is_opened() -> bool:
	return _opened


func force_open_visual() -> void:
	if _opened:
		return
	_opened = true
	_open_anim_time = 0.0
	if _glow:
		_glow.visible = false
	_spawn_open_sparkles()


func open_chest(player: Node3D) -> void:
	if _opened:
		return
	_opened = true
	_open_anim_time = 0.0
	if _glow:
		_glow.visible = false
	_spawn_open_sparkles()
	if player and player.has_method("add_loot"):
		player.add_loot(loot_item_id)
	if player and player.has_method("add_souls") and souls_bonus > 0:
		player.add_souls(souls_bonus)
	var scene_root := get_tree().current_scene if get_tree() else null
	var net := scene_root.get_node_or_null("NetworkManager") if scene_root else get_node_or_null("../../NetworkManager")
	if net and net.has_method("notify_chest_opened"):
		net.notify_chest_opened(name)


func _spawn_open_sparkles() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.45, 0.12, 0.28)
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 38.0
	proc.initial_velocity_min = 2.6
	proc.initial_velocity_max = 5.4
	proc.gravity = Vector3(0.0, -4.5, 0.0)
	proc.scale_min = 0.65
	proc.scale_max = 1.35
	var m := BoxMesh.new()
	m.size = Vector3(0.09, 0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.90, 0.36)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.material = mat
	var p := GPUParticles3D.new()
	p.position = Vector3(0.0, 0.68, 0.0)
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = 26
	p.lifetime = 0.85
	p.process_material = proc
	p.draw_pass_1 = m
	add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(p.queue_free)
