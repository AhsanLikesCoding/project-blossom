extends StaticBody3D

@export var loot_item_id: String = "soul_shard"
@export var souls_bonus: int = 100

var _opened: bool = false
var _lid: Node3D = null
var _glow: MeshInstance3D = null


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

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.25, 0.95, 0.85)
	col.shape = bs
	col.position = Vector3(0.0, 0.48, 0.0)
	add_child(col)

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.56, 0.8)
	base.mesh = bm
	base.position = Vector3(0.0, 0.28, 0.0)
	base.material_override = wood_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(base)

	var trim := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.26, 0.10, 0.86)
	trim.mesh = tm
	trim.position = Vector3(0.0, 0.54, 0.0)
	trim.material_override = gold_mat
	add_child(trim)

	var lock := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.22, 0.24, 0.12)
	lock.mesh = lm
	lock.position = Vector3(0.0, 0.46, 0.43)
	lock.material_override = gold_mat
	add_child(lock)

	_lid = Node3D.new()
	_lid.position = Vector3(0.0, 0.56, -0.4)
	add_child(_lid)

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
	gm.radius = 0.24
	gm.height = 0.48
	_glow.mesh = gm
	_glow.position = Vector3(0.0, 0.72, 0.0)
	_glow.material_override = glow_mat
	add_child(_glow)


func _process(delta: float) -> void:
	if _opened and _lid:
		_lid.rotation.x = lerpf(_lid.rotation.x, -1.65, 8.0 * delta)
	elif _glow:
		_glow.position.y = 0.92 + sin(Time.get_ticks_msec() * 0.004) * 0.12


func is_opened() -> bool:
	return _opened


func open_chest(player: Node3D) -> void:
	if _opened:
		return
	_opened = true
	if _glow:
		_glow.visible = false
	if player and player.has_method("add_loot"):
		player.add_loot(loot_item_id)
	if player and player.has_method("add_souls") and souls_bonus > 0:
		player.add_souls(souls_bonus)
