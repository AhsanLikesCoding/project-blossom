extends CharacterBody3D

const FOX_FUR_SHADER: Shader = preload("res://shaders/fox_fur.gdshader")
const SWORD_SHADER: Shader = preload("res://shaders/sword_metal.gdshader")
const FoxMeshBuilder = preload("res://scripts/fox_mesh_builder.gd")
const SwordBuilder = preload("res://scripts/sword_builder.gd")
const ItemCatalog = preload("res://scripts/item_catalog.gd")

@export var max_health: float = 100.0
@export var is_boss: bool = false
@export var boss_title: String = ""
@export var souls_reward: int = 120
@export var guaranteed_drop: String = ""
@export var wander_radius: float = 16.0
@export var wander_speed: float = 3.2
@export var chase_speed: float = 5.4
@export var aggro_radius: float = 11.0
@export var attack_range: float = 2.9
@export var attack_cooldown: float = 1.65
@export var gravity: float = 20.0
@export var health_bar_fade_start: float = 12.0
@export var health_bar_show_distance: float = 18.0

@onready var _visual: Node3D = $Visual
@onready var _body_pivot: Node3D = $Visual/BodyPivot
@onready var _head_pivot: Node3D = $Visual/BodyPivot/HeadPivot
@onready var _sword_pivot: Node3D = $Visual/BodyPivot/HeadPivot/MouthSwordPivot
@onready var _slash_arc: MeshInstance3D = $Visual/BodyPivot/SlashArc
@onready var _tail_pivot: Node3D = $Visual/BodyPivot/TailPivot
@onready var _leg_fl: Node3D = $Visual/BodyPivot/LegFL
@onready var _leg_fr: Node3D = $Visual/BodyPivot/LegFR
@onready var _leg_bl: Node3D = $Visual/BodyPivot/LegBL
@onready var _leg_br: Node3D = $Visual/BodyPivot/LegBR
@onready var _hp_bar: MeshInstance3D = $HealthBar

var health: float = 100.0
var _dead: bool = false
var _death_timer: float = 0.0
var _hit_flash: float = 0.0
var _aggro_linger: float = 0.0
var _home_pos: Vector3 = Vector3.ZERO
var _wander_target: Vector3 = Vector3.ZERO
var _wait_timer: float = 0.0
var _anim_time: float = 0.0
var _idle_time: float = 0.0
var _attack_timer: float = 0.0
var _attack_cd: float = 0.0
var _attacking: bool = false
var _dealt_damage_this_swing: bool = false
var _stagger_timer: float = 0.0
var _base_sword_rot: Vector3 = Vector3.ZERO
var _slash_mat: StandardMaterial3D
var _hp_mat: ShaderMaterial
var _fur_mat: ShaderMaterial = null
var _rng := RandomNumberGenerator.new()
var _is_remote_puppet: bool = false
var _remote_pos: Vector3 = Vector3.ZERO
var _remote_yaw: float = 0.0
var _remote_attacking: bool = false
var _remote_staggered: bool = false
var _remote_last_pos: Vector3 = Vector3.ZERO
var _ear_l: Node3D = null
var _ear_r: Node3D = null
var _ear_l_base_rot: Vector3 = Vector3.ZERO
var _ear_r_base_rot: Vector3 = Vector3.ZERO
var _prev_facing: float = 0.0
var _turn_rate: float = 0.0
var _tail_spring_y: float = 0.0
var _tail_vel_y: float = 0.0
var _attack_pattern: int = 0
var _attack_count: int = 0
var _flinch_timer: float = 0.0
var _flinch_side: float = 1.0


func _ready() -> void:
	health = max_health
	_home_pos = global_position
	_remote_pos = global_position
	_remote_last_pos = global_position
	_wander_target = _home_pos
	_base_sword_rot = _sword_pivot.rotation
	_slash_mat = _slash_arc.material_override as StandardMaterial3D
	_slash_arc.visible = false
	# Give each enemy its own ShaderMaterial instance so health bars are independent.
	if _hp_bar.material_override is ShaderMaterial:
		_hp_mat = (_hp_bar.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		_hp_bar.material_override = _hp_mat
	_build_seamless_enemy_body()
	_setup_ear_pivots()
	_prev_facing = _visual.rotation.y
	_rng.randomize()
	_pick_new_waypoint()
	_update_health_bar()


func _setup_ear_pivots() -> void:
	_ear_l = _head_pivot.get_node_or_null("EarLeft") as Node3D
	_ear_r = _head_pivot.get_node_or_null("EarRight") as Node3D
	if _ear_l:
		var tip_l := _head_pivot.get_node_or_null("EarLeftTip") as Node3D
		if tip_l:
			tip_l.reparent(_ear_l, true)
		_ear_l_base_rot = _ear_l.rotation
	if _ear_r:
		var tip_r := _head_pivot.get_node_or_null("EarRightTip") as Node3D
		if tip_r:
			tip_r.reparent(_ear_r, true)
		_ear_r_base_rot = _ear_r.rotation


func _build_seamless_enemy_body() -> void:
	for hide_path in [
		"Visual/BodyPivot/Torso",
		"Visual/BodyPivot/Belly",
		"Visual/BodyPivot/ChestRuff",
		"Visual/BodyPivot/ChestRuffLeft",
		"Visual/BodyPivot/ChestRuffRight",
		"Visual/BodyPivot/HeadPivot/Head",
		"Visual/BodyPivot/HeadPivot/CheekLeft",
		"Visual/BodyPivot/HeadPivot/CheekRight",
		"Visual/BodyPivot/HeadPivot/SnoutTop",
		"Visual/BodyPivot/HeadPivot/SnoutBottom",
		"Visual/BodyPivot/LegFL/Upper",
		"Visual/BodyPivot/LegFL/Paw",
		"Visual/BodyPivot/LegFR/Upper",
		"Visual/BodyPivot/LegFR/Paw",
		"Visual/BodyPivot/LegBL/Upper",
		"Visual/BodyPivot/LegBL/Paw",
		"Visual/BodyPivot/LegBR/Upper",
		"Visual/BodyPivot/LegBR/Paw",
		"Visual/BodyPivot/TailPivot/TailBase",
		"Visual/BodyPivot/TailPivot/TailMid",
		"Visual/BodyPivot/TailPivot/TailTip",
	]:
		var old_n := get_node_or_null(hide_path) as Node3D
		if old_n:
			old_n.visible = false

	var fur_mat := ShaderMaterial.new()
	fur_mat.shader = FOX_FUR_SHADER
	fur_mat.set_shader_parameter("use_vertex_color", true)
	fur_mat.set_shader_parameter("base_color", Color(0.28, 0.12, 0.16))
	fur_mat.set_shader_parameter("fluff_color", Color(0.76, 0.72, 0.74))
	fur_mat.set_shader_parameter("dark_color", Color(0.08, 0.06, 0.08))
	fur_mat.set_shader_parameter("shadow_tint", Color(0.45, 0.34, 0.42))
	fur_mat.set_shader_parameter("rim_color", Color(1.0, 0.48, 0.44))
	fur_mat.set_shader_parameter("rim_strength", 0.30)
	fur_mat.set_shader_parameter("fur_roughness", 0.85)
	_fur_mat = fur_mat

	_attach_smooth_mesh(_body_pivot, "SmoothBody", FoxMeshBuilder.build_body_mesh(), fur_mat)
	_attach_smooth_mesh(_head_pivot, "SmoothHead", FoxMeshBuilder.build_head_mesh(), fur_mat)
	_attach_smooth_mesh(_tail_pivot, "SmoothTail", FoxMeshBuilder.build_tail_mesh(), fur_mat)
	_attach_smooth_mesh(_leg_fl, "SmoothLegFL", FoxMeshBuilder.build_leg_mesh(false), fur_mat)
	_attach_smooth_mesh(_leg_fr, "SmoothLegFR", FoxMeshBuilder.build_leg_mesh(false), fur_mat)
	_attach_smooth_mesh(_leg_bl, "SmoothLegBL", FoxMeshBuilder.build_leg_mesh(true), fur_mat)
	_attach_smooth_mesh(_leg_br, "SmoothLegBR", FoxMeshBuilder.build_leg_mesh(true), fur_mat)

	# Equip dark cursed Damascus greatsword on enemy bandit foxes!
	_sword_pivot.position = Vector3(0.0, 0.03, -0.40)
	var steel_mat := ShaderMaterial.new()
	steel_mat.shader = SWORD_SHADER
	steel_mat.set_shader_parameter("steel_color", Color(0.46, 0.44, 0.50))
	steel_mat.set_shader_parameter("edge_color", Color(0.86, 0.82, 0.88))
	steel_mat.set_shader_parameter("fuller_color", Color(0.18, 0.14, 0.18))
	steel_mat.set_shader_parameter("rune_color", Color(1.0, 0.22, 0.20))
	steel_mat.set_shader_parameter("rune_strength", 0.72)
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.18, 0.16, 0.20)
	guard_mat.metallic = 0.90
	guard_mat.roughness = 0.30
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.68, 0.44, 0.22)
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.28
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.18, 0.09, 0.09)
	grip_mat.roughness = 0.86
	SwordBuilder.equip_on_pivot(_sword_pivot, steel_mat, guard_mat, gold_mat, grip_mat)


func _attach_smooth_mesh(parent_node: Node3D, node_name: String, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)


func set_remote_puppet(enabled: bool) -> void:
	_is_remote_puppet = enabled
	_remote_pos = global_position
	_remote_last_pos = global_position
	_remote_yaw = _visual.rotation.y if _visual else 0.0


func apply_net_state(pos: Vector3, yaw: float, hp: float, attacking: bool, staggered: bool, is_dead: bool) -> void:
	var prev_hp := health
	_remote_pos = pos
	_remote_yaw = yaw
	health = clampf(hp, 0.0, max_health)
	_remote_staggered = staggered
	if health < prev_hp - 0.5:
		_hit_flash = 0.22
		if _fur_mat:
			_fur_mat.set_shader_parameter("hit_flash", 1.0)
		_spawn_damage_number(prev_hp - health, (prev_hp - health) >= 100.0)
	_update_health_bar()
	if attacking and not _remote_attacking and not _dead:
		_attacking = true
		_attack_timer = 0.0
	_remote_attacking = attacking
	if is_dead and not _dead:
		_die_visual_only()


func _die_visual_only() -> void:
	_dead = true
	_death_timer = 0.0
	_attacking = false
	_slash_arc.visible = false
	_hp_bar.visible = false
	velocity.y = maxf(velocity.y, 2.2)


func take_damage(amount: float, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	if _is_remote_puppet:
		var net := _get_network_manager()
		if net and net.has_method("request_enemy_hit"):
			net.request_enemy_hit(name, amount, knockback_dir)
		_hit_flash = 0.22
		if _fur_mat:
			_fur_mat.set_shader_parameter("hit_flash", 1.0)
		_spawn_damage_number(amount, amount >= 100.0)
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.22
	_flinch_timer = 0.26
	_flinch_side = -1.0 if _rng.randf() < 0.5 else 1.0
	if _fur_mat:
		_fur_mat.set_shader_parameter("hit_flash", 1.0)
	_aggro_linger = 5.0
	_update_health_bar()
	_spawn_damage_number(amount, amount >= 100.0)

	if knockback_dir.length_squared() > 0.001:
		var kb := knockback_dir.normalized()
		velocity.x = kb.x * 7.5
		velocity.z = kb.z * 7.5
		velocity.y = 3.2

	if health <= 0.0:
		_die()


func on_parried() -> void:
	if _dead:
		return
	_attacking = false
	_attack_timer = 0.0
	_attack_cd = 2.4
	_stagger_timer = 2.2
	_slash_arc.visible = false
	velocity.y = 3.2
	var target := _find_nearest_player()
	if target:
		var away := global_position - target.global_position
		away.y = 0.0
		if away.length_squared() > 0.001:
			away = away.normalized()
			velocity.x = away.x * 7.5
			velocity.z = away.z * 7.5


func is_parry_staggered() -> bool:
	return not _dead and _stagger_timer > 0.0


func is_engaged_with(player_node: Node3D) -> bool:
	if _dead or not player_node:
		return false
	if _aggro_linger > 0.0:
		return true
	var d := global_position.distance_to(player_node.global_position)
	return d <= aggro_radius + 1.5


func _die() -> void:
	_dead = true
	_death_timer = 0.0
	_attacking = false
	_slash_arc.visible = false
	_hp_bar.visible = false
	# Keep terrain collision active so the defeated fox rests visibly on the land.
	velocity.y = maxf(velocity.y, 2.2)
	var killer := _find_nearest_player()
	if killer:
		if killer.has_method("add_souls"):
			killer.add_souls(souls_reward)
		if guaranteed_drop != "" and killer.has_method("add_loot"):
			killer.add_loot(guaranteed_drop)
		elif _rng.randf() < 0.42 and killer.has_method("add_loot"):
			var drop_id: String = ItemCatalog.ENEMY_DROPS[_rng.randi() % ItemCatalog.ENEMY_DROPS.size()]
			killer.add_loot(drop_id)
		# 20% chance to restore 1 Golden Flask to the nearest player on defeat.
		if _rng.randf() < 0.20 and killer.has_method("grant_flask"):
			killer.grant_flask(1)
	if is_boss:
		for bf in get_tree().get_nodes_in_group("bonfires"):
			if "boss_lock_id" in bf and String(bf.boss_lock_id) == name:
				if bf.has_method("unlock_bonfire") and bf.unlock_bonfire():
					if killer and killer.has_signal("loot_received"):
						killer.loot_received.emit("BONFIRE UNLOCKED: %s" % String(bf.display_name))
	var net := _get_network_manager()
	if net and net.has_method("broadcast_enemy_killed"):
		net.broadcast_enemy_killed(name, is_boss, souls_reward, guaranteed_drop)


func _get_network_manager() -> Node:
	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		return scene_root.get_node_or_null("NetworkManager")
	var p := get_parent()
	if p and p.get_parent():
		return p.get_parent().get_node_or_null("NetworkManager")
	return null


func _update_health_bar() -> void:
	var ratio := clampf(health / max_health, 0.0, 1.0)
	if _hp_mat:
		_hp_mat.set_shader_parameter("health_ratio", ratio)
	_update_health_bar_visibility()


func _update_health_bar_visibility() -> void:
	if _dead or is_boss or not _hp_bar:
		if _hp_bar:
			_hp_bar.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if not cam:
		_hp_bar.visible = false
		return
	var dist := cam.global_position.distance_to(global_position)
	if dist >= health_bar_show_distance:
		_hp_bar.visible = false
		return
	var fade := 1.0
	if dist > health_bar_fade_start:
		var t := clampf((dist - health_bar_fade_start) / maxf(health_bar_show_distance - health_bar_fade_start, 0.01), 0.0, 1.0)
		fade = 1.0 - t * t * (3.0 - 2.0 * t)
	_hp_bar.visible = fade > 0.02
	if _hp_mat:
		_hp_mat.set_shader_parameter("fade_alpha", fade)


func _spawn_damage_number(amount: float, is_crit: bool = false) -> void:
	var lbl := Label3D.new()
	lbl.text = ("CRIT %d!" if is_crit else "%d") % int(round(amount))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 56 if is_crit else 42
	lbl.outline_size = 12
	lbl.modulate = Color(1.0, 0.86, 0.24) if is_crit else Color(1.0, 0.96, 0.90)
	lbl.outline_modulate = Color(0.18, 0.06, 0.02) if is_crit else Color(0.08, 0.05, 0.05)
	var spawn_pos := global_position + Vector3(_rng.randf_range(-0.35, 0.35), 1.75, _rng.randf_range(-0.35, 0.35))
	var parent_node := get_parent()
	if not parent_node:
		lbl.queue_free()
		return
	parent_node.add_child(lbl)
	lbl.global_position = spawn_pos
	lbl.scale = Vector3.ONE * (1.35 if is_crit else 1.15)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.35, 0.72).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(lbl, "scale", Vector3.ONE * 0.85, 0.24).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.34).set_delay(0.38)
	tw.chain().tween_callback(lbl.queue_free)


func _pick_new_waypoint() -> void:
	var angle := _rng.randf_range(0.0, TAU)
	var dist := _rng.randf_range(3.0, wander_radius)
	var tx := _home_pos.x + cos(angle) * dist
	var tz := _home_pos.z + sin(angle) * dist
	_wander_target = Vector3(tx, global_position.y, tz)
	_wait_timer = _rng.randf_range(1.2, 3.4)


func _find_nearest_player() -> Node3D:
	var scene_root := get_tree().current_scene if get_tree() else null
	var players_node: Node = scene_root.get_node_or_null("Players") if scene_root else null
	if not players_node and get_parent() and get_parent().get_parent():
		players_node = get_parent().get_parent().get_node_or_null("Players")
	if not players_node:
		return null
	var nearest: Node3D = null
	var best_dist_sq := aggro_radius * aggro_radius
	for child in players_node.get_children():
		if child is Node3D:
			var d_sq := global_position.distance_squared_to((child as Node3D).global_position)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				nearest = child as Node3D
	return nearest


func _physics_process(delta: float) -> void:
	if _dead:
		_death_timer += delta
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _fur_mat:
				_fur_mat.set_shader_parameter("hit_flash", clampf(_hit_flash / 0.22, 0.0, 1.0))
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		move_and_slide()

		if _death_timer < 0.42:
			var fall_t := _death_timer / 0.42
			var ease_f := 1.0 - pow(1.0 - fall_t, 2.4)
			var bounce := sin(fall_t * PI) * 0.14
			_visual.rotation.z = lerpf(0.0, PI * 0.49, ease_f)
			_body_pivot.position.y = lerpf(0.46, 0.26, ease_f) + bounce
			_body_pivot.rotation.x = lerpf(0.0, 0.24, ease_f)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.32, 8.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, 0.38, 8.0 * delta)
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.55, 8.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.35, 8.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.65, 8.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, -0.22, 8.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, -0.42, 7.0 * delta)
			_tail_pivot.rotation.y = lerpf(_tail_pivot.rotation.y, 0.35, 7.0 * delta)
		elif _death_timer < 2.42:
			# Rest visibly on the land for 2 full seconds.
			_visual.rotation.z = PI * 0.49
			_body_pivot.position.y = 0.26
		else:
			var shrink_t := clampf((_death_timer - 2.42) / 0.45, 0.0, 1.0)
			_visual.scale = Vector3.ONE * (1.0 - shrink_t)
			if shrink_t >= 1.0:
				queue_free()
		return

	if _is_remote_puppet:
		_update_health_bar_visibility()
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			if _fur_mat:
				_fur_mat.set_shader_parameter("hit_flash", clampf(_hit_flash / 0.22, 0.0, 1.0))
			var f_s := 1.0 + sin(_hit_flash * 45.0) * 0.14
			_visual.scale = Vector3(f_s, 1.0 / f_s, f_s)
		else:
			if _fur_mat:
				_fur_mat.set_shader_parameter("hit_flash", 0.0)
			_visual.scale = _visual.scale.lerp(Vector3.ONE, 12.0 * delta)
		global_position = global_position.lerp(_remote_pos, clampf(12.0 * delta, 0.0, 1.0))
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _remote_yaw, clampf(12.0 * delta, 0.0, 1.0))
		var r_speed := (global_position - _remote_last_pos).length() / maxf(delta, 0.001)
		_remote_last_pos = global_position
		_animate(delta, r_speed)
		_animate_attack(delta)
		return

	_update_health_bar_visibility()
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		if _fur_mat:
			_fur_mat.set_shader_parameter("hit_flash", clampf(_hit_flash / 0.22, 0.0, 1.0))
		var flash := 1.0 + sin(_hit_flash * 45.0) * 0.14
		_visual.scale = Vector3(flash, 1.0 / flash, flash)
	else:
		if _fur_mat:
			_fur_mat.set_shader_parameter("hit_flash", 0.0)
		_visual.scale = _visual.scale.lerp(Vector3.ONE, 12.0 * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta

	if _attack_cd > 0.0:
		_attack_cd -= delta
	if _aggro_linger > 0.0:
		_aggro_linger = maxf(0.0, _aggro_linger - delta)

	if _stagger_timer > 0.0:
		_stagger_timer -= delta
		_idle_time += delta
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		move_and_slide()
		# Dramatic knocked-back dizzy stagger waiting for a critical riposte!
		var dizzy := sin(_idle_time * 9.5)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.40 + absf(dizzy) * 0.04, 10.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.34, 12.0 * delta)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, dizzy * 0.16, 12.0 * delta)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.46, 12.0 * delta)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, dizzy * 0.28, 12.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.58 + dizzy * 0.15, 10.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.48 - dizzy * 0.15, 10.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.45, 10.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.45, 10.0 * delta)
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(0.55, 0.72, 0.62), 10.0 * delta)
		if _ear_l and _ear_r:
			_ear_l.rotation.x = lerpf(_ear_l.rotation.x, _ear_l_base_rot.x - 0.45, 12.0 * delta)
			_ear_r.rotation.x = lerpf(_ear_r.rotation.x, _ear_r_base_rot.x - 0.45, 12.0 * delta)
		return
	else:
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, 10.0 * delta)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.0, 10.0 * delta)

	var target_player := _find_nearest_player()
	var move_dir := Vector3.ZERO
	var speed := wander_speed

	if target_player:
		var to_player := target_player.global_position - global_position
		to_player.y = 0.0
		var dist := to_player.length()
		if dist > attack_range:
			move_dir = to_player / maxf(dist, 0.001)
			speed = chase_speed
		elif not _attacking and _attack_cd <= 0.0:
			_attacking = true
			_attack_timer = 0.0
			_attack_cd = attack_cooldown
			_dealt_damage_this_swing = false
			_attack_count += 1
			if is_boss and (_attack_count % 3 == 0):
				_attack_pattern = 2 # Boss 360 cyclone cleave!
			else:
				_attack_pattern = _attack_count % 2 # 0 = horizontal cleave, 1 = pounce slam
			_visual.rotation.y = atan2(-to_player.x, -to_player.z)
			var fwd := to_player / maxf(dist, 0.001)
			if _attack_pattern == 1 and is_on_floor():
				velocity.y = 5.2
				velocity.x = fwd.x * 6.8
				velocity.z = fwd.z * 6.8
			elif _attack_pattern == 2 and is_on_floor():
				velocity.y = 3.8
	else:
		var to_wp := _wander_target - global_position
		to_wp.y = 0.0
		var wp_dist := to_wp.length()
		if wp_dist < 1.2:
			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_pick_new_waypoint()
		else:
			move_dir = to_wp / wp_dist

	velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(7.5 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(7.5 * delta, 0.0, 1.0))

	move_and_slide()

	if global_position.y < -20.0:
		global_position = _home_pos + Vector3(0.0, 4.0, 0.0)
		velocity = Vector3.ZERO

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if move_dir.length_squared() > 0.01:
		var target_angle := atan2(-move_dir.x, -move_dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, clampf(7.0 * delta, 0.0, 1.0))

	_animate(delta, horiz_speed)
	_animate_attack(delta)


func _animate(delta: float, horiz_speed: float) -> void:
	_idle_time += delta
	var d_yaw := angle_difference(_prev_facing, _visual.rotation.y) / maxf(delta, 0.001)
	_turn_rate = lerpf(_turn_rate, clampf(d_yaw, -6.0, 6.0), clampf(10.0 * delta, 0.0, 1.0))
	_prev_facing = _visual.rotation.y

	var speed_ratio := clampf(horiz_speed / maxf(chase_speed, 0.1), 0.0, 1.0)
	var moving := horiz_speed > 0.25
	var tail_target_y := 0.0

	if not is_on_floor() and not _is_remote_puppet:
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.48, 10.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, clampf(-velocity.y * 0.055, -0.35, 0.35), 10.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.75, 10.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.65, 10.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.72, 10.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.62, 10.0 * delta)
		tail_target_y = sin(_idle_time * 7.5) * 0.16
	elif moving:
		var is_gallop := speed_ratio > 0.68
		var cycle_speed := lerpf(5.8, 15.2, speed_ratio)
		_anim_time += delta * cycle_speed
		if is_gallop:
			# Bounding predator chase gallop!
			var swing := lerpf(0.58, 0.88, speed_ratio)
			_leg_fl.rotation.x = sin(_anim_time) * swing
			_leg_fr.rotation.x = sin(_anim_time + 0.38) * swing
			_leg_bl.rotation.x = sin(_anim_time + PI) * swing * 1.05
			_leg_br.rotation.x = sin(_anim_time + PI + 0.38) * swing * 1.05
			var bound := maxf(0.0, sin(_anim_time + 0.2))
			_body_pivot.position.y = 0.44 + bound * 0.14
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, cos(_anim_time) * 0.14 - 0.06, 12.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -cos(_anim_time) * 0.08 + 0.05, 12.0 * delta)
		else:
			# Prowling 4-beat patrol walk / trot
			var swing := lerpf(0.28, 0.56, speed_ratio)
			_leg_fl.rotation.x = sin(_anim_time) * swing
			_leg_br.rotation.x = sin(_anim_time + PI * 0.55) * swing
			_leg_fr.rotation.x = sin(_anim_time + PI) * swing
			_leg_bl.rotation.x = sin(_anim_time + PI * 1.55) * swing
			_body_pivot.position.y = 0.45 + absf(sin(_anim_time)) * 0.065
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, sin(_anim_time * 2.0) * 0.04, 10.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -sin(_anim_time * 2.0) * 0.03, 10.0 * delta)
		# Lean into turns!
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, clampf(-_turn_rate * 0.065, -0.26, 0.26), 10.0 * delta)
		tail_target_y = sin(_anim_time * 0.9) * lerpf(0.24, 0.38, speed_ratio) - _turn_rate * 0.12
		_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, lerpf(0.24, 0.06, speed_ratio) + sin(_anim_time) * 0.08, 8.0 * delta)
	else:
		# Living alert idle with subtle breathing & head scanning
		var breath := sin(_idle_time * 2.3)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.46 + breath * 0.016, 8.0 * delta)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 8.0 * delta)
		if not _attacking:
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, sin(_idle_time * 1.4) * 0.04, 6.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, sin(_idle_time * 0.85) * 0.05, 6.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, 0.0, 10.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.0, 10.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.0, 10.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.0, 10.0 * delta)
		tail_target_y = sin(_idle_time * 2.6) * 0.28
		_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.32 + breath * 0.04, 6.0 * delta)

	# Spring-damped secondary tail physics
	var tail_force := (tail_target_y - _tail_spring_y) * 52.0 - _tail_vel_y * 8.5
	_tail_vel_y += tail_force * delta
	_tail_spring_y = clampf(_tail_spring_y + _tail_vel_y * delta, -0.85, 0.85)
	_tail_pivot.rotation.y = _tail_spring_y

	# Expressive ears: pin back aggressively during chase/attack, twitch alertly when idle
	if _ear_l and _ear_r:
		var pin_back := -0.34 if (_attacking or speed_ratio > 0.65) else 0.0
		var twitch := pow(maxf(0.0, sin(_idle_time * 1.9 + sin(_idle_time * 0.6) * 2.5)), 16.0) * 0.16
		_ear_l.rotation.x = lerpf(_ear_l.rotation.x, _ear_l_base_rot.x + pin_back, 10.0 * delta)
		_ear_r.rotation.x = lerpf(_ear_r.rotation.x, _ear_r_base_rot.x + pin_back, 10.0 * delta)
		_ear_l.rotation.z = lerpf(_ear_l.rotation.z, _ear_l_base_rot.z + twitch, 12.0 * delta)
		_ear_r.rotation.z = lerpf(_ear_r.rotation.z, _ear_r_base_rot.z - twitch * 0.5, 12.0 * delta)

	# Directional hit flinch overlay
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
		var f_env := sin((_flinch_timer / 0.26) * PI)
		_body_pivot.rotation.z += _flinch_side * 0.22 * f_env
		_head_pivot.rotation.x += 0.18 * f_env


func _animate_attack(delta: float) -> void:
	if not _attacking:
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, 10.0 * delta)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, 10.0 * delta)
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
		_slash_arc.visible = false
		return

	_attack_timer += delta
	if _attack_pattern == 2:
		# Boss 360° Sif Cyclone Cleave!
		var duration := 0.92
		var t := clampf(_attack_timer / duration, 0.0, 1.0)
		if t < 0.34:
			var w := t / 0.34
			var ew := w * w
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.30, 14.0 * delta)
			_body_pivot.rotation.y = lerpf(0.0, -0.92, ew)
			_body_pivot.rotation.x = lerpf(0.0, -0.24, ew)
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.16, -0.62, 0.28) * ew
			_slash_arc.visible = false
		elif t < 0.76:
			var s := (t - 0.34) / 0.42
			var es := 1.0 - pow(1.0 - s, 2.5)
			_body_pivot.rotation.y = lerpf(-0.92, TAU - 0.92, es)
			_body_pivot.rotation.z = sin(s * PI) * 0.26
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.0, 0.52, -0.08)
			_slash_arc.visible = true
			_slash_arc.rotation = Vector3(0.0, es * TAU, 0.08)
			_slash_arc.scale = Vector3.ONE * lerpf(1.15, 1.52, sin(s * PI))
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.32, 0.18, (1.0 - s) * 0.88)
			if not _dealt_damage_this_swing:
				_check_enemy_hit_player()
		else:
			var r := (t - 0.76) / 0.24
			var er := r * r * (3.0 - 2.0 * r)
			_body_pivot.rotation.y = lerpf(-0.92, 0.0, er)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
			_slash_arc.visible = false
		if t >= 1.0:
			_attacking = false
			_attack_timer = 0.0
		return

	if _attack_pattern == 1:
		# Leaping Overhead Fang-Slam!
		var duration := 0.78
		var t := clampf(_attack_timer / duration, 0.0, 1.0)
		if t < 0.36:
			var w := t / 0.36
			var ew := w * w
			_body_pivot.rotation.x = lerpf(0.0, -0.36, ew)
			_body_pivot.rotation.y = lerpf(0.0, 0.38, ew)
			_head_pivot.rotation.x = lerpf(0.0, 0.32, ew)
			_sword_pivot.rotation = _base_sword_rot + Vector3(-0.35, 0.42, 0.48) * ew
			_slash_arc.visible = false
		elif t < 0.66:
			var s := (t - 0.36) / 0.30
			var es := 1.0 - pow(1.0 - s, 3.0)
			_body_pivot.rotation.x = lerpf(-0.36, 0.42, es)
			_body_pivot.rotation.y = lerpf(0.38, -0.68, es)
			_head_pivot.rotation.x = lerpf(0.32, -0.35, es)
			_sword_pivot.rotation = _base_sword_rot + Vector3(lerpf(-0.35, 0.45, es), lerpf(0.42, -0.78, es), lerpf(0.48, -0.35, es))
			_slash_arc.visible = true
			_slash_arc.rotation = Vector3(0.45, lerpf(0.7, -0.8, es), 0.35)
			_slash_arc.scale = Vector3.ONE * lerpf(0.95, 1.25, es)
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.36, 0.24, (1.0 - s) * 0.82)
			if not _dealt_damage_this_swing:
				_check_enemy_hit_player()
		else:
			var r := (t - 0.66) / 0.34
			var er := r * r * (3.0 - 2.0 * r)
			_body_pivot.rotation.x = lerpf(0.42, 0.0, er)
			_body_pivot.rotation.y = lerpf(-0.68, 0.0, er)
			_head_pivot.rotation.x = lerpf(-0.35, 0.0, er)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
			_slash_arc.visible = false
		if t >= 1.0:
			_attacking = false
			_attack_timer = 0.0
		return

	# Pattern 0: Coiled Telegraphed Horizontal Cleave with shoulder whip & follow-through
	var duration := 0.72
	var t := clampf(_attack_timer / duration, 0.0, 1.0)
	if t < 0.38:
		var w := t / 0.38
		var ease_w := w * w
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.36, 14.0 * delta)
		_body_pivot.rotation.y = lerpf(0.0, -0.72, ease_w)
		_body_pivot.rotation.x = lerpf(0.0, -0.16, ease_w)
		_body_pivot.rotation.z = lerpf(0.0, -0.14, ease_w)
		_head_pivot.rotation.y = lerpf(0.0, -0.68, ease_w)
		_sword_pivot.rotation = _base_sword_rot + Vector3(0.10, -0.55, 0.20) * ease_w
		_slash_arc.visible = false
	elif t < 0.65:
		var s := (t - 0.38) / 0.27
		var ease_s := 1.0 - pow(1.0 - s, 3.0)
		_body_pivot.rotation.y = lerpf(-0.72, 1.12, ease_s)
		_body_pivot.rotation.x = lerpf(-0.16, 0.14, ease_s)
		_body_pivot.rotation.z = lerpf(-0.14, 0.18, ease_s)
		_head_pivot.rotation.y = lerpf(-0.68, 0.92, ease_s)
		_sword_pivot.rotation = _base_sword_rot + Vector3(-0.06, lerpf(-0.55, 0.95, ease_s), lerpf(0.20, -0.10, ease_s))
		_slash_arc.visible = true
		_slash_arc.rotation = Vector3(0.0, lerpf(-1.0, 1.0, ease_s), 0.14)
		_slash_arc.scale = Vector3.ONE * lerpf(0.92, 1.16, sin(s * PI))
		if _slash_mat:
			_slash_mat.albedo_color = Color(1.0, 0.28, 0.24, (1.0 - s) * 0.78)
		if not _dealt_damage_this_swing:
			_check_enemy_hit_player()
	else:
		var r := (t - 0.65) / 0.35
		var ease_r := r * r * (3.0 - 2.0 * r)
		_body_pivot.rotation.y = lerpf(1.12, 0.0, ease_r)
		_body_pivot.rotation.x = lerpf(0.14, 0.0, ease_r)
		_body_pivot.rotation.z = lerpf(0.18, 0.0, ease_r)
		_head_pivot.rotation.y = lerpf(0.92, 0.0, ease_r)
		_sword_pivot.rotation = _base_sword_rot + Vector3(-0.06, 0.95, -0.10) * (1.0 - ease_r)
		_slash_arc.visible = false

	if t >= 1.0:
		_attacking = false
		_attack_timer = 0.0


func _check_enemy_hit_player() -> void:
	var target := _find_nearest_player()
	if not target:
		return
	var to_p := target.global_position - global_position
	var horiz := Vector3(to_p.x, 0.0, to_p.z)
	if horiz.length() <= attack_range + 0.9 and absf(to_p.y) < 2.4:
		_dealt_damage_this_swing = true
		if target.has_method("take_damage"):
			var result = target.take_damage(15.0, horiz.normalized(), self)
			if result == 2:
				on_parried()
