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


func _ready() -> void:
	health = max_health
	_home_pos = global_position
	_wander_target = _home_pos
	_base_sword_rot = _sword_pivot.rotation
	_slash_mat = _slash_arc.material_override as StandardMaterial3D
	_slash_arc.visible = false
	# Give each enemy its own ShaderMaterial instance so health bars are independent.
	if _hp_bar.material_override is ShaderMaterial:
		_hp_mat = (_hp_bar.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		_hp_bar.material_override = _hp_mat
	_build_seamless_enemy_body()
	_rng.randomize()
	_pick_new_waypoint()
	_update_health_bar()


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


func take_damage(amount: float, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.22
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
	var players_node := get_tree().current_scene.get_node_or_null("Players") if get_tree() and get_tree().current_scene else null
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

		if _death_timer < 0.35:
			var fall_t := _death_timer / 0.35
			var ease_f := 1.0 - pow(1.0 - fall_t, 2.0)
			_visual.rotation.z = lerpf(0.0, PI * 0.48, ease_f)
			_body_pivot.position.y = lerpf(0.46, 0.28, ease_f)
		elif _death_timer < 2.35:
			# Rest visibly on the land for 2 full seconds.
			_visual.rotation.z = PI * 0.48
			_body_pivot.position.y = 0.28
		else:
			var shrink_t := clampf((_death_timer - 2.35) / 0.45, 0.0, 1.0)
			_visual.scale = Vector3.ONE * (1.0 - shrink_t)
			if shrink_t >= 1.0:
				queue_free()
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
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		move_and_slide()
		# Wide open staggered recoil pose waiting for a critical riposte!
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.28, 12.0 * delta)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.35, 12.0 * delta)
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(0.45, 0.6, 0.5), 10.0 * delta)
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
			_visual.rotation.y = atan2(-to_player.x, -to_player.z)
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
	var moving := horiz_speed > 0.35
	if moving:
		_anim_time += delta * lerpf(8.0, 13.0, clampf(horiz_speed / chase_speed, 0.0, 1.0))
		var swing := 0.55
		_leg_fl.rotation.x = sin(_anim_time) * swing
		_leg_br.rotation.x = sin(_anim_time + 0.15) * swing
		_leg_fr.rotation.x = sin(_anim_time + PI) * swing
		_leg_bl.rotation.x = sin(_anim_time + PI + 0.15) * swing
		_body_pivot.position.y = 0.46 + absf(sin(_anim_time)) * 0.07
		_tail_pivot.rotation.y = sin(_anim_time * 0.8) * 0.32
	else:
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.46 + sin(_idle_time * 2.2) * 0.015, 8.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, 0.0, 10.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.0, 10.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.0, 10.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.0, 10.0 * delta)
		_tail_pivot.rotation.y = sin(_idle_time * 2.4) * 0.22


func _animate_attack(delta: float) -> void:
	if not _attacking:
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, 10.0 * delta)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, 10.0 * delta)
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
		_slash_arc.visible = false
		return

	_attack_timer += delta
	var duration := 0.72
	var t := clampf(_attack_timer / duration, 0.0, 1.0)
	if t < 0.38:
		var w := t / 0.38
		var ease_w := w * w
		_body_pivot.rotation.y = lerpf(0.0, -0.58, ease_w)
		_head_pivot.rotation.y = lerpf(0.0, -0.60, ease_w)
		_sword_pivot.rotation = _base_sword_rot + Vector3(0.08, -0.45, 0.16) * ease_w
		_slash_arc.visible = false
	elif t < 0.65:
		var s := (t - 0.38) / 0.27
		var ease_s := 1.0 - pow(1.0 - s, 3.0)
		_body_pivot.rotation.y = lerpf(-0.58, 1.02, ease_s)
		_head_pivot.rotation.y = lerpf(-0.60, 0.85, ease_s)
		_sword_pivot.rotation = _base_sword_rot + Vector3(-0.04, lerpf(-0.45, 0.85, ease_s), lerpf(0.16, -0.06, ease_s))
		_slash_arc.visible = true
		_slash_arc.rotation = Vector3(0.0, lerpf(-0.9, 0.9, ease_s), 0.1)
		if _slash_mat:
			_slash_mat.albedo_color.a = (1.0 - s) * 0.72
		if not _dealt_damage_this_swing:
			_check_enemy_hit_player()
	else:
		var r := (t - 0.65) / 0.35
		var ease_r := r * r * (3.0 - 2.0 * r)
		_body_pivot.rotation.y = lerpf(1.02, 0.0, ease_r)
		_head_pivot.rotation.y = lerpf(0.85, 0.0, ease_r)
		_sword_pivot.rotation = _base_sword_rot + Vector3(-0.04, 0.85, -0.06) * (1.0 - ease_r)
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
