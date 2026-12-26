extends CharacterBody3D

signal player_died
signal loot_received(message: String)

@export_group("Movement")
@export var walk_speed: float = 6.5
@export var sprint_speed: float = 9.4
@export var acceleration: float = 14.0
@export var turn_speed: float = 10.0
@export var jump_velocity: float = 11.5
@export var gravity: float = 20.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.003
@export var keyboard_orbit_speed: float = 2.0
@export var min_pitch: float = -0.95
@export var max_pitch: float = 0.35
@export var min_zoom: float = 3.2
@export var max_zoom: float = 12.0
@export var zoom_step: float = 0.8

@export_group("Combat")
@export var max_health: float = 100.0
@export var max_fp: float = 100.0
@export var max_stamina: float = 100.0
@export var max_flasks: int = 3
@export var flask_heal_amount: float = 45.0
@export var flask_drink_duration: float = 0.85
@export var stamina_regen_rate: float = 26.0
@export var fp_regen_rate: float = 18.0
@export var stamina_regen_delay: float = 0.55
@export var attack_duration: float = 0.56
@export var heavy_duration: float = 0.82
@export var power_duration: float = 0.78
@export var attack_lunge_speed: float = 8.5
@export var power_cooldown: float = 1.0
@export var dash_cooldown: float = 0.0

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
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _outline_overlay: MeshInstance3D = $CameraPivot/SpringArm3D/Camera3D/OutlineOverlay

var _yaw: float = 0.0
var _pitch: float = -0.32
var _orbiting: bool = false
var _anim_time: float = 0.0
var _idle_time: float = 0.0
var _attacking: bool = false
var _locked_enemy: Node3D = null
var _lock_reticle: MeshInstance3D = null
var _attack_timer: float = 0.0
var _attack_type: int = 0 # 0 = Light, 1 = Heavy Spin, 2 = Weapon Art, 3 = Jump Smash
var _jump_smashing: bool = false
var _smash_wave_timer: float = 0.0
var _rt_held: bool = false
var _lt_held: bool = false
var _b_held: bool = false
var _b_hold_time: float = 0.0
var _b_tap_threshold: float = 0.22
var _active_attack_duration: float = 0.56
var _combo_step: int = 0
var _attack_queued: bool = false
var _power_cd: float = 0.0
var _dash_cd: float = 0.0
var _base_sword_rot: Vector3 = Vector3.ZERO
var _slash_mat: StandardMaterial3D
var _sfx: Node = null
var _shake_timer: float = 0.0
var _shake_duration: float = 0.01
var _shake_strength: float = 0.0
var _hitstop_end_ms: int = 0
var _base_fov: float = 75.0
var _fov_punch: float = 0.0
var _was_airborne: bool = false
var _last_vel_y: float = 0.0
var _burst_rng := RandomNumberGenerator.new()
var health: float = 100.0
var fp: float = 100.0
var stamina: float = 100.0
var flasks: int = 3
var souls: int = 0
var level: int = 1
var stat_vigor: int = 1
var stat_mind: int = 1
var stat_endurance: int = 1
var stat_strength: int = 1
var _bonus_weapon_dmg: float = 0.0
var _resting_bonfire: Node3D = null
var _active_bonfire_id: String = ""
var _sword_pickup_timer: float = 0.0
const MOUTH_SWORD_POS := Vector3(0.0, 0.03, -0.40)
var base_max_health: float = 100.0
var equipped_weapon: String = "blossom_blade"
var equipped_armor: String = "traveler_fur"
var inventory: Array[String] = ["blossom_blade", "traveler_fur", "soul_shard", "golden_seed"]
var _weapon_damage: float = 34.0
var _armor_defense: float = 0.0
var _sword_steel_mat: ShaderMaterial = null
var _drinking: bool = false
var _drink_timer: float = 0.0
var _drink_healed: bool = false
var _pending_heal: float = 0.0
var _heal_rate: float = 0.0
var _heal_glow_timer: float = 0.0
var _heal_particles: GPUParticles3D = null
var _heal_light: OmniLight3D = null
var _slash_base_y: float = 0.0
var _blocking: bool = false
var _block_held_time: float = 0.0
var _parry_window: float = 0.32
var _riposte_timer: float = 0.0
var _riposte_target: Node3D = null
var _parry_flash_timer: float = 0.0
var _stamina_regen_wait: float = 0.0
var _dead: bool = false
var _death_timer: float = 0.0
var _invuln_timer: float = 0.0
var _dodge_invuln_timer: float = 0.0
var _hit_enemies_this_swing: Dictionary = {}

const FOX_FUR_SHADER: Shader = preload("res://shaders/fox_fur.gdshader")
const SWORD_SHADER: Shader = preload("res://shaders/sword_metal.gdshader")
const FoxMeshBuilder = preload("res://scripts/fox_mesh_builder.gd")
const SwordBuilder = preload("res://scripts/sword_builder.gd")
const ItemCatalog = preload("res://scripts/item_catalog.gd")

const FOX_SKINS := [
	{
		"name": "Red Fox",
		"primary": Color(0.92, 0.41, 0.14),
		"fluff": Color(0.98, 0.94, 0.85),
		"dark": Color(0.13, 0.10, 0.11),
		"eye": Color(0.05, 0.05, 0.07),
	},
	{
		"name": "Arctic Fox",
		"primary": Color(0.94, 0.97, 1.0),
		"fluff": Color(0.84, 0.90, 0.98),
		"dark": Color(0.36, 0.42, 0.52),
		"eye": Color(0.16, 0.40, 0.68),
	},
	{
		"name": "Golden Sun",
		"primary": Color(0.96, 0.72, 0.21),
		"fluff": Color(1.0, 0.95, 0.82),
		"dark": Color(0.34, 0.20, 0.11),
		"eye": Color(0.12, 0.08, 0.05),
	},
	{
		"name": "Blossom Fox",
		"primary": Color(0.98, 0.60, 0.76),
		"fluff": Color(1.0, 0.95, 0.97),
		"dark": Color(0.38, 0.17, 0.28),
		"eye": Color(0.16, 0.08, 0.14),
	},
	{
		"name": "Shadow Fox",
		"primary": Color(0.17, 0.18, 0.25),
		"fluff": Color(0.68, 0.72, 0.82),
		"dark": Color(0.08, 0.08, 0.11),
		"eye": Color(0.95, 0.72, 0.22),
	},
	{
		"name": "Moss Fox",
		"primary": Color(0.28, 0.58, 0.30),
		"fluff": Color(0.95, 0.93, 0.82),
		"dark": Color(0.24, 0.18, 0.12),
		"eye": Color(0.08, 0.10, 0.07),
	},
	{
		"name": "Timber Wolf",
		"primary": Color(0.42, 0.37, 0.31),
		"fluff": Color(0.84, 0.80, 0.72),
		"dark": Color(0.16, 0.14, 0.13),
		"eye": Color(0.94, 0.72, 0.22),
		"is_wolf": true,
	},
	{
		"name": "Silver Direwolf",
		"primary": Color(0.68, 0.71, 0.76),
		"fluff": Color(0.94, 0.95, 0.98),
		"dark": Color(0.24, 0.26, 0.30),
		"eye": Color(0.46, 0.82, 1.0),
		"is_wolf": true,
	},
	{
		"name": "Frostfang Wolf",
		"primary": Color(0.56, 0.74, 0.88),
		"fluff": Color(0.94, 0.98, 1.0),
		"dark": Color(0.18, 0.26, 0.38),
		"eye": Color(0.28, 0.96, 1.0),
		"is_wolf": true,
	},
	{
		"name": "Crimson Alpha",
		"primary": Color(0.52, 0.13, 0.16),
		"fluff": Color(0.82, 0.76, 0.76),
		"dark": Color(0.10, 0.06, 0.08),
		"eye": Color(1.0, 0.62, 0.16),
		"is_wolf": true,
	},
	{
		"name": "Obsidian Nightwolf",
		"primary": Color(0.11, 0.11, 0.15),
		"fluff": Color(0.36, 0.32, 0.46),
		"dark": Color(0.04, 0.04, 0.06),
		"eye": Color(0.92, 0.78, 1.0),
		"is_wolf": true,
	},
	{
		"name": "Stormhowl Wolf",
		"primary": Color(0.28, 0.38, 0.50),
		"fluff": Color(0.82, 0.88, 0.96),
		"dark": Color(0.11, 0.14, 0.22),
		"eye": Color(0.34, 0.96, 0.82),
		"is_wolf": true,
	},
]

# Networking state for remote interpolation.
var _net_send_accum: float = 0.0
var _remote_pos: Vector3 = Vector3.ZERO
var _remote_facing: float = 0.0
var _remote_speed: float = 0.0
var _remote_on_floor: bool = true
var _remote_vel_y: float = 0.0
var _remote_resting: bool = false
var _current_skin_id: int = 0
var _smooth_fur_mat: ShaderMaterial = null
var _fur_mats: Array[ShaderMaterial] = []
var _hit_flash_timer: float = 0.0
var _smooth_built: bool = false
var _ear_l: Node3D = null
var _ear_r: Node3D = null
var _eye_l: Node3D = null
var _eye_r: Node3D = null
var _pouch: Node3D = null
var _ear_l_base_rot: Vector3 = Vector3.ZERO
var _ear_r_base_rot: Vector3 = Vector3.ZERO
var _pouch_base_rot: Vector3 = Vector3.ZERO
var _prev_facing: float = 0.0
var _turn_rate: float = 0.0
var _prev_horiz_speed: float = 0.0
var _accel_pitch: float = 0.0
var _tail_spring_y: float = 0.0
var _tail_vel_y: float = 0.0
var _dash_anim_timer: float = 0.0
var _dash_anim_duration: float = 0.30
var _dash_is_back: bool = false
var _flinch_timer: float = 0.0
var _flinch_side: float = 1.0
var _block_recoil_timer: float = 0.0
var _parry_whip_timer: float = 0.0
var _blink_timer: float = 2.8
var _blink_phase: float = 0.0
var _step_dust_cd: float = 0.0


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())


func _ready() -> void:
	_yaw = _camera_pivot.rotation.y
	_pitch = _camera_pivot.rotation.x
	_base_sword_rot = _sword_pivot.rotation
	_slash_mat = _slash_arc.material_override as StandardMaterial3D
	_slash_arc.visible = false
	_slash_base_y = _slash_arc.position.y
	_base_fov = _camera.fov
	_burst_rng.randomize()
	_setup_heal_fx()
	var sfx_script := load("res://scripts/sfx_player.gd") as Script
	if sfx_script:
		_sfx = Node.new()
		_sfx.set_script(sfx_script)
		_sfx.name = "SfxPlayer"
		add_child(_sfx)
	base_max_health = max_health
	health = max_health
	fp = max_fp
	stamina = max_stamina
	flasks = max_flasks
	_remote_pos = global_position
	_build_seamless_fox_body()
	_setup_anim_parts()
	_prev_facing = _visual.rotation.y
	apply_skin(_current_skin_id)
	_apply_equipment_stats()

	var is_local := is_multiplayer_authority()
	_camera.current = is_local
	_outline_overlay.visible = is_local
	if is_local:
		_spring_arm.add_excluded_object(get_rid())
		_ensure_above_terrain()
		_setup_lock_reticle()
	else:
		set_collision_layer_value(1, false)
		set_collision_mask_value(1, false)


func _setup_lock_reticle() -> void:
	_lock_reticle = MeshInstance3D.new()
	_lock_reticle.name = "LockOnReticle"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	_lock_reticle.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.98, 0.90, 0.95)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	_lock_reticle.material_override = mat
	_lock_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lock_reticle.visible = false
	_lock_reticle.top_level = true
	add_child(_lock_reticle)


func _toggle_lock_on() -> void:
	if is_instance_valid(_locked_enemy):
		_locked_enemy = null
		if _lock_reticle:
			_lock_reticle.visible = false
		return

	var best: Node3D = null
	var best_dist := 28.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node3D):
			continue
		var en := enemy as Node3D
		if "_dead" in en and bool(en._dead):
			continue
		var d := global_position.distance_to(en.global_position)
		if d < best_dist:
			best_dist = d
			best = en
	_locked_enemy = best


func take_damage(amount: float, knockback_dir: Vector3 = Vector3.ZERO, attacker: Node3D = null) -> int:
	# Returns: 0 = took damage, 1 = blocked, 2 = deflected (parry!)
	if not is_multiplayer_authority() or _dead or _invuln_timer > 0.0 or _dodge_invuln_timer > 0.0:
		return 0

	if _blocking and not _attacking and not _drinking:
		var attacker_elapsed := 999.0
		if attacker and "_attack_timer" in attacker:
			attacker_elapsed = float(attacker._attack_timer)
		# Only a PARRY if Block was pressed AFTER the enemy started attacking AND right before the blade hit!
		var pressed_during_swing := _block_held_time <= attacker_elapsed
		if pressed_during_swing and _block_held_time <= _parry_window:
			# PERFECT DEFLECT / PARRY!
			_parry_flash_timer = 0.35
			_parry_whip_timer = 0.34
			_riposte_timer = 2.2
			_riposte_target = attacker
			stamina = minf(max_stamina, stamina + 18.0)
			_body_pivot.scale = Vector3(1.14, 0.88, 1.14)
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.96, 0.55, 0.95)
			_slash_arc.visible = true
			_slash_arc.scale = Vector3.ONE * 1.15
			_trigger_hitstop(95)
			_add_screen_shake(0.30, 0.28)
			_fov_punch = -4.5
			_spawn_burst(global_position + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.92, 0.35), 22, 7.5, 0.12, 0.45)
			if _sfx:
				_sfx.play("parry", 0.04, -2.5)
			return 2
		elif stamina >= 8.0:
			# Standard Block: holding before the enemy attacked or outside the parry window.
			_spend_stamina(12.0)
			health = maxf(0.0, health - amount * 0.25)
			_block_recoil_timer = 0.22
			_body_pivot.scale = Vector3(1.10, 0.90, 0.92)
			_add_screen_shake(0.14, 0.14)
			_spawn_burst(global_position + Vector3(0.0, 0.8, 0.0), Color(0.76, 0.88, 1.0), 10, 4.8, 0.08, 0.28)
			if _sfx:
				_sfx.play("block", 0.08, -4.0)
			if knockback_dir.length_squared() > 0.001:
				var kb_b := knockback_dir.normalized()
				velocity.x = kb_b.x * 4.0
				velocity.z = kb_b.z * 4.0
			if health <= 0.0:
				_die()
			return 1

	health = maxf(0.0, health - amount * (1.0 - _armor_defense))
	_invuln_timer = 0.55
	_hit_flash_timer = 0.24
	_flinch_timer = 0.28
	_flinch_side = -1.0 if _burst_rng.randf() < 0.5 else 1.0
	_set_fox_hit_flash(1.0)
	if _is_networked():
		_rpc_sync_hit_flash.rpc()
	_add_screen_shake(0.28, 0.22)
	_trigger_hitstop(42)
	_spawn_burst(global_position + Vector3(0.0, 0.75, 0.0), Color(1.0, 0.26, 0.22), 14, 5.2, 0.10, 0.32)
	if _sfx:
		_sfx.play("hurt", 0.09, -3.5)
	if knockback_dir.length_squared() > 0.001:
		var kb := knockback_dir.normalized()
		velocity.x = kb.x * 8.0
		velocity.z = kb.z * 8.0
		velocity.y = 3.5
	if health <= 0.0:
		_die()
	return 0


func _die() -> void:
	_dead = true
	_death_timer = 0.0
	_attacking = false
	_attack_queued = false
	_attach_sword_to_mouth(true)
	Engine.time_scale = 1.0
	_hitstop_end_ms = 0
	_resting_bonfire = null
	_drinking = false
	_drink_timer = 0.0
	_drink_healed = false
	_pending_heal = 0.0
	_heal_glow_timer = 0.0
	_slash_arc.visible = false
	_slash_arc.position.y = _slash_base_y
	if _heal_particles:
		_heal_particles.emitting = false
	if _heal_light:
		_heal_light.light_energy = 0.0
	_visual.visible = true
	_locked_enemy = null
	if _lock_reticle:
		_lock_reticle.visible = false
	velocity.y = maxf(velocity.y, 4.2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player_died.emit()


func respawn_at(target_pos: Vector3) -> void:
	_dead = false
	_death_timer = 0.0
	_invuln_timer = 1.2
	_attacking = false
	_attack_queued = false
	_attack_type = 0
	_jump_smashing = false
	_smash_wave_timer = 0.0
	health = max_health
	fp = max_fp
	stamina = max_stamina
	flasks = max_flasks
	_drinking = false
	_resting_bonfire = null
	_attach_sword_to_mouth(true)
	_drink_timer = 0.0
	_drink_healed = false
	_pending_heal = 0.0
	_heal_glow_timer = 0.0
	_slash_arc.position.y = _slash_base_y
	if _heal_particles:
		_heal_particles.emitting = false
	if _heal_light:
		_heal_light.light_energy = 0.0
	_blocking = false
	_block_held_time = 0.0
	_riposte_timer = 0.0
	_riposte_target = null
	_parry_flash_timer = 0.0
	_stamina_regen_wait = 0.0
	_hit_flash_timer = 0.0
	_set_fox_hit_flash(0.0)
	_visual.visible = true
	_visual.rotation.z = 0.0
	_visual.rotation.x = 0.0
	_body_pivot.position.y = 0.46
	_body_pivot.rotation = Vector3.ZERO
	global_position = target_pos
	_remote_pos = target_pos
	velocity = Vector3.ZERO
	_ensure_above_terrain()


func _ensure_above_terrain() -> void:
	var terrain := get_tree().current_scene.get_node_or_null("Terrain") if get_tree() and get_tree().current_scene else null
	if terrain and terrain.has_method("_get_height"):
		var ground_y: float = terrain._get_height(global_position.x, global_position.z)
		if global_position.y < ground_y + 0.5:
			global_position.y = ground_y + 2.0
			velocity.y = 0.0


@rpc("authority", "call_local", "reliable")
func _rpc_teleport(target_pos: Vector3) -> void:
	global_position = target_pos
	_remote_pos = target_pos
	velocity = Vector3.ZERO


func set_spawn_position(target_pos: Vector3) -> void:
	global_position = target_pos
	_remote_pos = target_pos
	velocity = Vector3.ZERO


func _build_seamless_fox_body() -> void:
	if _smooth_built:
		return
	_smooth_built = true

	# Hide overlapping sphere parts so zero sphere-sphere intercollision seams appear.
	for hide_path in [
		"Visual/BodyPivot/Torso",
		"Visual/BodyPivot/Rump",
		"Visual/BodyPivot/Belly",
		"Visual/BodyPivot/ChestRuff",
		"Visual/BodyPivot/ChestRuffLeft",
		"Visual/BodyPivot/ChestRuffRight",
		"Visual/BodyPivot/ChestRuffLower",
		"Visual/BodyPivot/ShoulderFluff",
		"Visual/BodyPivot/ChestSpikeCenter",
		"Visual/BodyPivot/ChestSpikeLeft",
		"Visual/BodyPivot/ChestSpikeRight",
		"Visual/BodyPivot/BackTuft1",
		"Visual/BodyPivot/BackTuft2",
		"Visual/BodyPivot/HeadPivot/Head",
		"Visual/BodyPivot/HeadPivot/ForeheadTuft",
		"Visual/BodyPivot/HeadPivot/ForeheadTuftCream",
		"Visual/BodyPivot/HeadPivot/BrowLeft",
		"Visual/BodyPivot/HeadPivot/BrowRight",
		"Visual/BodyPivot/HeadPivot/CheekLeft",
		"Visual/BodyPivot/HeadPivot/CheekRight",
		"Visual/BodyPivot/HeadPivot/CheekTuftLeft",
		"Visual/BodyPivot/HeadPivot/CheekTuftRight",
		"Visual/BodyPivot/HeadPivot/SnoutTop",
		"Visual/BodyPivot/HeadPivot/SnoutBottom",
		"Visual/BodyPivot/HeadPivot/SnoutBridge",
		"Visual/BodyPivot/HeadPivot/ChinFluff",
		"Visual/BodyPivot/LegFL/Upper",
		"Visual/BodyPivot/LegFL/Sock",
		"Visual/BodyPivot/LegFL/Paw",
		"Visual/BodyPivot/LegFL/ToeL",
		"Visual/BodyPivot/LegFL/ToeC",
		"Visual/BodyPivot/LegFL/ToeR",
		"Visual/BodyPivot/LegFR/Upper",
		"Visual/BodyPivot/LegFR/Sock",
		"Visual/BodyPivot/LegFR/Paw",
		"Visual/BodyPivot/LegFR/ToeL",
		"Visual/BodyPivot/LegFR/ToeC",
		"Visual/BodyPivot/LegFR/ToeR",
		"Visual/BodyPivot/LegBL/Haunch",
		"Visual/BodyPivot/LegBL/Upper",
		"Visual/BodyPivot/LegBL/Sock",
		"Visual/BodyPivot/LegBL/Paw",
		"Visual/BodyPivot/LegBL/ToeL",
		"Visual/BodyPivot/LegBL/ToeC",
		"Visual/BodyPivot/LegBL/ToeR",
		"Visual/BodyPivot/LegBR/Haunch",
		"Visual/BodyPivot/LegBR/Upper",
		"Visual/BodyPivot/LegBR/Sock",
		"Visual/BodyPivot/LegBR/Paw",
		"Visual/BodyPivot/LegBR/ToeL",
		"Visual/BodyPivot/LegBR/ToeC",
		"Visual/BodyPivot/LegBR/ToeR",
		"Visual/BodyPivot/TailPivot/TailBase",
		"Visual/BodyPivot/TailPivot/TailMid",
		"Visual/BodyPivot/TailPivot/TailPlush",
		"Visual/BodyPivot/TailPivot/TailFluffL",
		"Visual/BodyPivot/TailPivot/TailFluffR",
		"Visual/BodyPivot/TailPivot/TailTip",
		"Visual/BodyPivot/TailPivot/TailTipPoint",
	]:
		var old_n := get_node_or_null(hide_path) as Node3D
		if old_n:
			old_n.visible = false

	_smooth_fur_mat = ShaderMaterial.new()
	_smooth_fur_mat.shader = FOX_FUR_SHADER
	_smooth_fur_mat.set_shader_parameter("use_vertex_color", true)
	_smooth_fur_mat.set_shader_parameter("fur_roughness", 0.86)
	_smooth_fur_mat.set_shader_parameter("rim_strength", 0.34)

	_attach_smooth_mesh(_body_pivot, "SmoothBody", FoxMeshBuilder.build_body_mesh())
	_attach_smooth_mesh(_head_pivot, "SmoothHead", FoxMeshBuilder.build_head_mesh())
	_attach_smooth_mesh(_tail_pivot, "SmoothTail", FoxMeshBuilder.build_tail_mesh())
	_attach_smooth_mesh(_leg_fl, "SmoothLegFL", FoxMeshBuilder.build_leg_mesh(false))
	_attach_smooth_mesh(_leg_fr, "SmoothLegFR", FoxMeshBuilder.build_leg_mesh(false))
	_attach_smooth_mesh(_leg_bl, "SmoothLegBL", FoxMeshBuilder.build_leg_mesh(true))
	_attach_smooth_mesh(_leg_br, "SmoothLegBR", FoxMeshBuilder.build_leg_mesh(true))

	# Equip the remastered beveled Damascus greatsword in the fox's mouth!
	_sword_pivot.position = Vector3(0.0, 0.03, -0.40)
	var steel_mat := ShaderMaterial.new()
	steel_mat.shader = SWORD_SHADER
	_sword_steel_mat = steel_mat
	steel_mat.set_shader_parameter("steel_color", Color(0.86, 0.90, 0.96))
	steel_mat.set_shader_parameter("edge_color", Color(1.0, 1.0, 1.0))
	steel_mat.set_shader_parameter("fuller_color", Color(0.28, 0.34, 0.44))
	steel_mat.set_shader_parameter("rune_color", Color(0.56, 0.84, 1.0))
	steel_mat.set_shader_parameter("rune_strength", 0.65)
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.32, 0.35, 0.42)
	guard_mat.metallic = 0.92
	guard_mat.roughness = 0.24
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.76, 0.30)
	gold_mat.metallic = 0.94
	gold_mat.roughness = 0.20
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.26, 0.14, 0.09)
	grip_mat.roughness = 0.84
	SwordBuilder.equip_on_pivot(_sword_pivot, steel_mat, guard_mat, gold_mat, grip_mat)


func add_souls(amount: int) -> void:
	souls = maxi(0, souls + amount)
	loot_received.emit("+%d SOULS" % amount)


func add_loot(item_id: String) -> void:
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		return
	inventory.append(item_id)
	loot_received.emit("LOOT: %s" % String(item.get("name", item_id)))


func equip_or_use_item(index: int) -> String:
	if index < 0 or index >= inventory.size():
		return ""
	var item_id := inventory[index]
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		return ""
	var t := String(item.get("type", ""))
	if t == "weapon":
		equipped_weapon = item_id
		_apply_equipment_stats()
		return "Equipped %s" % String(item["name"])
	elif t == "armor":
		equipped_armor = item_id
		_apply_equipment_stats()
		return "Worn %s" % String(item["name"])
	elif t == "consumable":
		var kind := String(item.get("use_kind", ""))
		if kind == "souls":
			add_souls(int(item.get("value", 250)))
		elif kind == "full_restore":
			start_heal(max_health - health, 0.85)
			fp = max_fp
			stamina = max_stamina
			loot_received.emit("HP / FP / ST RESTORED!")
		elif kind == "refill_flask":
			if flasks < max_flasks:
				grant_flask(1)
				loot_received.emit("+1 GOLDEN FLASK!")
			else:
				start_heal(60.0, 0.75)
				loot_received.emit("+60 HP!")
		inventory.remove_at(index)
		return "Used %s" % String(item["name"])
	return ""


func get_level_up_cost() -> int:
	return 150 + (level - 1) * 100


func level_up_stat(stat_key: String) -> String:
	var cost := get_level_up_cost()
	if souls < cost:
		return "Need %d Souls to level up!" % cost
	match stat_key:
		"vigor":
			stat_vigor += 1
		"mind":
			stat_mind += 1
		"endurance":
			stat_endurance += 1
		"strength":
			stat_strength += 1
		_:
			return ""
	souls -= cost
	level += 1
	_apply_equipment_stats()
	if stat_key == "vigor":
		start_heal(15.0, 0.55)
	elif stat_key == "mind":
		fp = minf(max_fp, fp + 15.0)
	elif stat_key == "endurance":
		stamina = minf(max_stamina, stamina + 15.0)
	_heal_glow_timer = maxf(_heal_glow_timer, 0.65)
	loot_received.emit("LEVEL %d  •  %s UP!" % [level, stat_key.to_upper()])
	return "Leveled up %s to Lv %d" % [stat_key.capitalize(), level]


func _apply_equipment_stats() -> void:
	_bonus_weapon_dmg = float(stat_strength - 1) * 5.0
	var old_fp_max := max_fp
	var old_st_max := max_stamina
	max_fp = 100.0 + float(stat_mind - 1) * 15.0
	max_stamina = 100.0 + float(stat_endurance - 1) * 15.0
	if max_fp > old_fp_max:
		fp += (max_fp - old_fp_max)
	if max_stamina > old_st_max:
		stamina += (max_stamina - old_st_max)
	var w := ItemCatalog.get_item(equipped_weapon)
	if not w.is_empty():
		_weapon_damage = float(w.get("damage", 34.0)) + _bonus_weapon_dmg
		if _sword_steel_mat:
			_sword_steel_mat.set_shader_parameter("steel_color", w["steel"])
			_sword_steel_mat.set_shader_parameter("edge_color", w["edge"])
			_sword_steel_mat.set_shader_parameter("fuller_color", w["fuller"])
			_sword_steel_mat.set_shader_parameter("rune_color", w["rune"])

	var a := ItemCatalog.get_item(equipped_armor)
	if not a.is_empty():
		var old_max := max_health
		max_health = base_max_health + float(a.get("bonus_hp", 0.0)) + float(stat_vigor - 1) * 15.0
		_armor_defense = float(a.get("defense", 0.0))
		if max_health > old_max:
			health += (max_health - old_max)
		health = minf(health, max_health)
		var collar := get_node_or_null("Visual/BodyPivot/Collar") as MeshInstance3D
		if collar:
			var cm := StandardMaterial3D.new()
			cm.albedo_color = a.get("collar_color", Color(0.32, 0.16, 0.11))
			cm.roughness = 0.72
			collar.material_override = cm
	_rebuild_armor_visuals(equipped_armor)
	if is_multiplayer_authority() and _is_networked():
		_broadcast_appearance()


func _clear_armor_group(parent_node: Node3D) -> void:
	if not parent_node:
		return
	var old := parent_node.get_node_or_null("ArmorVisual")
	if old:
		parent_node.remove_child(old)
		old.queue_free()


func _add_armor_box(parent_node: Node3D, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)


func _add_armor_sphere(parent_node: Node3D, pos: Vector3, radius: float, scl: Vector3, mat: Material) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)


func _make_armor_mat(col: Color, metallic: float, roughness: float, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	return m


func _rebuild_armor_visuals(armor_id: String) -> void:
	_clear_armor_group(_body_pivot)
	_clear_armor_group(_head_pivot)
	for leg in [_leg_fl, _leg_fr, _leg_bl, _leg_br]:
		_clear_armor_group(leg)
	if armor_id == "traveler_fur" or armor_id == "":
		return

	var body_a := Node3D.new()
	body_a.name = "ArmorVisual"
	_body_pivot.add_child(body_a)

	var head_a := Node3D.new()
	head_a.name = "ArmorVisual"
	_head_pivot.add_child(head_a)

	if armor_id == "knights_pauldron":
		var steel := _make_armor_mat(Color(0.62, 0.65, 0.72), 0.85, 0.30)
		var trim := _make_armor_mat(Color(0.32, 0.34, 0.40), 0.78, 0.38)
		# Shoulder pauldrons
		_add_armor_sphere(body_a, Vector3(-0.33, 0.14, -0.22), 0.17, Vector3(0.85, 0.75, 1.25), steel)
		_add_armor_sphere(body_a, Vector3(0.33, 0.14, -0.22), 0.17, Vector3(0.85, 0.75, 1.25), steel)
		# Front breastplate & back strap
		_add_armor_box(body_a, Vector3(0.0, 0.04, -0.50), Vector3(0.42, 0.28, 0.10), Vector3(-0.22, 0.0, 0.0), steel)
		_add_armor_box(body_a, Vector3(0.0, 0.31, -0.02), Vector3(0.46, 0.06, 0.48), Vector3.ZERO, trim)
		_add_armor_box(body_a, Vector3(0.0, 0.33, -0.20), Vector3(0.14, 0.08, 0.36), Vector3.ZERO, steel)

	elif armor_id == "cryptbone_mail":
		var bone := _make_armor_mat(Color(0.86, 0.82, 0.72), 0.12, 0.68)
		var iron := _make_armor_mat(Color(0.24, 0.24, 0.28), 0.82, 0.40)
		# Bone ribcage flank plates & shoulder spikes
		for rz in [-0.18, 0.02, 0.20]:
			_add_armor_box(body_a, Vector3(-0.33, 0.08, rz), Vector3(0.07, 0.22, 0.07), Vector3(0.2, 0.0, -0.32), bone)
			_add_armor_box(body_a, Vector3(0.33, 0.08, rz), Vector3(0.07, 0.22, 0.07), Vector3(0.2, 0.0, 0.32), bone)
		_add_armor_sphere(body_a, Vector3(-0.34, 0.16, -0.22), 0.16, Vector3(0.8, 0.7, 1.1), bone)
		_add_armor_sphere(body_a, Vector3(0.34, 0.16, -0.22), 0.16, Vector3(0.8, 0.7, 1.1), bone)
		_add_armor_box(body_a, Vector3(0.0, 0.04, -0.50), Vector3(0.40, 0.30, 0.09), Vector3(-0.20, 0.0, 0.0), iron)
		_add_armor_box(body_a, Vector3(0.0, 0.05, -0.55), Vector3(0.16, 0.22, 0.05), Vector3(-0.20, 0.0, 0.0), bone)
		# Bone brow crest on forehead
		_add_armor_box(head_a, Vector3(0.0, 0.23, -0.18), Vector3(0.32, 0.07, 0.12), Vector3(0.25, 0.0, 0.0), bone)
		_add_armor_box(head_a, Vector3(0.0, 0.28, -0.12), Vector3(0.09, 0.14, 0.08), Vector3(-0.35, 0.0, 0.0), bone)

	elif armor_id == "royal_plate":
		var silver := _make_armor_mat(Color(0.84, 0.86, 0.90), 0.92, 0.20)
		var gold := _make_armor_mat(Color(0.96, 0.76, 0.24), 0.94, 0.22)
		# Broad gilded shoulder pauldrons
		_add_armor_sphere(body_a, Vector3(-0.35, 0.15, -0.22), 0.19, Vector3(0.92, 0.82, 1.32), silver)
		_add_armor_sphere(body_a, Vector3(0.35, 0.15, -0.22), 0.19, Vector3(0.92, 0.82, 1.32), silver)
		_add_armor_box(body_a, Vector3(-0.37, 0.22, -0.22), Vector3(0.14, 0.06, 0.34), Vector3(0.0, 0.0, -0.35), gold)
		_add_armor_box(body_a, Vector3(0.37, 0.22, -0.22), Vector3(0.14, 0.06, 0.34), Vector3(0.0, 0.0, 0.35), gold)
		# Chestplate + heraldic gold cross
		_add_armor_box(body_a, Vector3(0.0, 0.04, -0.51), Vector3(0.46, 0.32, 0.11), Vector3(-0.22, 0.0, 0.0), silver)
		_add_armor_box(body_a, Vector3(0.0, 0.04, -0.57), Vector3(0.07, 0.24, 0.04), Vector3(-0.22, 0.0, 0.0), gold)
		_add_armor_box(body_a, Vector3(0.0, 0.08, -0.57), Vector3(0.24, 0.06, 0.04), Vector3(-0.22, 0.0, 0.0), gold)
		# Back dorsal cuirass
		_add_armor_box(body_a, Vector3(0.0, 0.33, 0.0), Vector3(0.50, 0.08, 0.62), Vector3.ZERO, silver)
		_add_armor_box(body_a, Vector3(0.0, 0.37, 0.0), Vector3(0.12, 0.06, 0.64), Vector3.ZERO, gold)
		# Royal forehead circlet/crest
		_add_armor_box(head_a, Vector3(0.0, 0.24, -0.17), Vector3(0.36, 0.07, 0.12), Vector3(0.22, 0.0, 0.0), gold)
		_add_armor_box(head_a, Vector3(0.0, 0.32, -0.16), Vector3(0.10, 0.16, 0.06), Vector3(0.12, 0.0, 0.0), gold)
		# Leg greaves
		for leg in [_leg_fl, _leg_fr, _leg_bl, _leg_br]:
			var la := Node3D.new()
			la.name = "ArmorVisual"
			_add_armor_box(la, Vector3(0.0, -0.22, 0.0), Vector3(0.17, 0.22, 0.17), Vector3.ZERO, silver)
			_add_armor_box(la, Vector3(0.0, -0.14, 0.0), Vector3(0.19, 0.045, 0.19), Vector3.ZERO, gold)
			leg.add_child(la)

	elif armor_id == "sovereign_aegis":
		var obsidian := _make_armor_mat(Color(0.14, 0.12, 0.18), 0.90, 0.22)
		var rosegold := _make_armor_mat(Color(0.96, 0.56, 0.68), 0.94, 0.18)
		var gem := _make_armor_mat(Color(1.0, 0.42, 0.72), 0.35, 0.08, Color(1.0, 0.36, 0.68), 2.2)
		# Winged obsidian & rose-gold shoulder pauldrons
		_add_armor_sphere(body_a, Vector3(-0.36, 0.16, -0.22), 0.20, Vector3(0.95, 0.85, 1.38), obsidian)
		_add_armor_sphere(body_a, Vector3(0.36, 0.16, -0.22), 0.20, Vector3(0.95, 0.85, 1.38), obsidian)
		_add_armor_box(body_a, Vector3(-0.44, 0.28, -0.16), Vector3(0.06, 0.28, 0.42), Vector3(-0.28, 0.0, -0.45), rosegold)
		_add_armor_box(body_a, Vector3(0.44, 0.28, -0.16), Vector3(0.06, 0.28, 0.42), Vector3(-0.28, 0.0, 0.45), rosegold)
		# Radiant breastplate + glowing blossom gem
		_add_armor_box(body_a, Vector3(0.0, 0.04, -0.51), Vector3(0.48, 0.34, 0.12), Vector3(-0.22, 0.0, 0.0), obsidian)
		_add_armor_box(body_a, Vector3(0.0, 0.05, -0.57), Vector3(0.32, 0.22, 0.04), Vector3(-0.22, 0.0, 0.0), rosegold)
		_add_armor_sphere(body_a, Vector3(0.0, 0.05, -0.60), 0.068, Vector3(1.0, 1.2, 0.7), gem)
		# Dorsal sovereign plate & crest wings
		_add_armor_box(body_a, Vector3(0.0, 0.34, 0.0), Vector3(0.52, 0.09, 0.66), Vector3.ZERO, obsidian)
		_add_armor_box(body_a, Vector3(0.0, 0.39, 0.0), Vector3(0.14, 0.06, 0.68), Vector3.ZERO, rosegold)
		_add_armor_sphere(body_a, Vector3(0.0, 0.42, -0.10), 0.055, Vector3.ONE, gem)
		# Sovereign horned petal crown
		_add_armor_box(head_a, Vector3(0.0, 0.24, -0.17), Vector3(0.38, 0.07, 0.12), Vector3(0.22, 0.0, 0.0), rosegold)
		_add_armor_box(head_a, Vector3(-0.15, 0.34, -0.14), Vector3(0.06, 0.20, 0.06), Vector3(-0.15, 0.0, 0.38), rosegold)
		_add_armor_box(head_a, Vector3(0.15, 0.34, -0.14), Vector3(0.06, 0.20, 0.06), Vector3(-0.15, 0.0, -0.38), rosegold)
		_add_armor_sphere(head_a, Vector3(0.0, 0.30, -0.20), 0.055, Vector3.ONE, gem)
		# Glowing leg greaves
		for leg in [_leg_fl, _leg_fr, _leg_bl, _leg_br]:
			var la := Node3D.new()
			la.name = "ArmorVisual"
			_add_armor_box(la, Vector3(0.0, -0.22, 0.0), Vector3(0.18, 0.24, 0.18), Vector3.ZERO, obsidian)
			_add_armor_box(la, Vector3(0.0, -0.14, 0.0), Vector3(0.20, 0.05, 0.20), Vector3.ZERO, rosegold)
			leg.add_child(la)


func get_nearby_bonfire() -> Node3D:
	var best: Node3D = null
	var best_d := 4.2
	for bf in get_tree().get_nodes_in_group("bonfires"):
		if bf is Node3D:
			var d := global_position.distance_to((bf as Node3D).global_position)
			if d <= best_d:
				best_d = d
				best = bf as Node3D
	return best


func is_resting() -> bool:
	return _resting_bonfire != null


func restore_at_bonfire() -> void:
	flasks = max_flasks
	fp = max_fp
	stamina = max_stamina
	if health < max_health:
		start_heal(max_health - health, 0.72)
	else:
		_heal_glow_timer = maxf(_heal_glow_timer, 0.75)


func _attach_sword_to_mouth(instant: bool = false) -> void:
	if not _sword_pivot or not _head_pivot:
		return
	if _sword_pivot.get_parent() != _head_pivot:
		_sword_pivot.reparent(_head_pivot, true)
	if instant:
		_sword_pickup_timer = 0.0
		_sword_pivot.position = MOUTH_SWORD_POS
		_sword_pivot.rotation = _base_sword_rot
	else:
		_sword_pickup_timer = 0.36


func sit_at_bonfire(bf: Node3D) -> void:
	_resting_bonfire = bf
	_active_bonfire_id = String(bf.bonfire_id)
	_attacking = false
	_attack_queued = false
	_blocking = false
	_drinking = false
	_sword_pickup_timer = 0.0
	velocity = Vector3.ZERO
	var to_bf := bf.global_position - global_position
	to_bf.y = 0.0
	if to_bf.length_squared() > 0.01:
		_visual.rotation.y = atan2(-to_bf.x, -to_bf.z)
	if _sword_pivot and _visual and _sword_pivot.get_parent() != _visual:
		_sword_pivot.reparent(_visual, true)
	restore_at_bonfire()
	var scene_root := get_tree().current_scene if get_tree() else null
	var net := scene_root.get_node_or_null("NetworkManager") if scene_root else get_node_or_null("../../NetworkManager")
	if net and net.has_method("open_bonfire_menu"):
		net.open_bonfire_menu(bf)
	if is_multiplayer_authority() and _is_networked():
		_broadcast_appearance()


func stand_up_from_bonfire() -> void:
	_resting_bonfire = null
	_attach_sword_to_mouth(false)
	if is_multiplayer_authority() and _is_networked():
		_broadcast_appearance()


func try_interact_nearby() -> bool:
	if _resting_bonfire != null or _dead:
		return false
	var bf := get_nearby_bonfire()
	var chest := get_nearby_chest()
	var use_bf := false
	if bf and chest:
		use_bf = global_position.distance_to(bf.global_position) <= global_position.distance_to(chest.global_position) + 0.5
	elif bf:
		use_bf = true

	if use_bf and bf:
		if bf.has_method("is_unlocked") and not bf.is_unlocked():
			var bt := String(bf.boss_lock_title) if "boss_lock_title" in bf else "a guardian"
			loot_received.emit("Sealed by %s" % bt)
			return true
		if bf.has_method("is_lit") and not bf.is_lit():
			if bf.light_bonfire():
				_active_bonfire_id = String(bf.bonfire_id)
				_heal_glow_timer = maxf(_heal_glow_timer, 1.1)
				loot_received.emit("BONFIRE LIT: %s" % String(bf.display_name))
				var scene_root := get_tree().current_scene if get_tree() else null
				var net := scene_root.get_node_or_null("NetworkManager") if scene_root else get_node_or_null("../../NetworkManager")
				if net and net.has_method("notify_bonfire_lit"):
					net.notify_bonfire_lit(String(bf.bonfire_id))
			return true
		sit_at_bonfire(bf)
		return true

	return try_open_nearby_chest()


func try_open_nearby_chest() -> bool:
	for chest in get_tree().get_nodes_in_group("loot_chests"):
		if chest is Node3D and chest.has_method("is_opened") and not chest.is_opened():
			if global_position.distance_to((chest as Node3D).global_position) <= 3.6:
				chest.open_chest(self)
				return true
	return false


func get_nearby_chest() -> Node3D:
	for chest in get_tree().get_nodes_in_group("loot_chests"):
		if chest is Node3D and chest.has_method("is_opened") and not chest.is_opened():
			if global_position.distance_to((chest as Node3D).global_position) <= 3.6:
				return chest as Node3D
	return null


func _setup_anim_parts() -> void:
	_ear_l = _head_pivot.get_node_or_null("EarLeft") as Node3D
	_ear_r = _head_pivot.get_node_or_null("EarRight") as Node3D
	if _ear_l:
		for n_name in ["EarLeftInner", "EarLeftFluff", "EarLeftTip"]:
			var ch := _head_pivot.get_node_or_null(n_name) as Node3D
			if ch:
				ch.reparent(_ear_l, true)
		_ear_l_base_rot = _ear_l.rotation
	if _ear_r:
		for n_name in ["EarRightInner", "EarRightFluff", "EarRightTip"]:
			var ch := _head_pivot.get_node_or_null(n_name) as Node3D
			if ch:
				ch.reparent(_ear_r, true)
		_ear_r_base_rot = _ear_r.rotation
	_eye_l = _head_pivot.get_node_or_null("EyeLeft") as Node3D
	_eye_r = _head_pivot.get_node_or_null("EyeRight") as Node3D
	_pouch = _body_pivot.get_node_or_null("LootPouch") as Node3D
	if _pouch:
		_pouch_base_rot = _pouch.rotation


func _attach_smooth_mesh(parent_node: Node3D, node_name: String, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _smooth_fur_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)


func apply_skin(skin_id: int) -> void:
	_current_skin_id = clampi(skin_id, 0, FOX_SKINS.size() - 1)
	if not is_inside_tree():
		return
	var skin: Dictionary = FOX_SKINS[_current_skin_id]
	var is_wolf: bool = bool(skin.get("is_wolf", false))
	_visual.scale = Vector3(1.14, 1.12, 1.14) if is_wolf else Vector3.ONE

	if _smooth_fur_mat:
		_smooth_fur_mat.set_shader_parameter("base_color", skin["primary"])
		_smooth_fur_mat.set_shader_parameter("fluff_color", skin["fluff"])
		_smooth_fur_mat.set_shader_parameter("dark_color", skin["dark"])

	var primary_mat := ShaderMaterial.new()
	primary_mat.shader = FOX_FUR_SHADER
	primary_mat.set_shader_parameter("use_vertex_color", false)
	primary_mat.set_shader_parameter("base_color", skin["primary"])
	primary_mat.set_shader_parameter("fur_roughness", 0.84)
	primary_mat.set_shader_parameter("rim_strength", 0.30)

	var fluff_mat := ShaderMaterial.new()
	fluff_mat.shader = FOX_FUR_SHADER
	fluff_mat.set_shader_parameter("use_vertex_color", false)
	fluff_mat.set_shader_parameter("base_color", skin["fluff"])
	fluff_mat.set_shader_parameter("shadow_tint", Color(0.72, 0.72, 0.80))
	fluff_mat.set_shader_parameter("fur_roughness", 0.92)
	fluff_mat.set_shader_parameter("rim_strength", 0.34)

	var dark_mat := ShaderMaterial.new()
	dark_mat.shader = FOX_FUR_SHADER
	dark_mat.set_shader_parameter("use_vertex_color", false)
	dark_mat.set_shader_parameter("base_color", skin["dark"])
	dark_mat.set_shader_parameter("shadow_tint", Color(0.50, 0.48, 0.54))
	_fur_mats.clear()
	if _smooth_fur_mat:
		_fur_mats.append(_smooth_fur_mat)
	_fur_mats.append(primary_mat)
	_fur_mats.append(fluff_mat)
	_fur_mats.append(dark_mat)
	dark_mat.set_shader_parameter("fur_roughness", 0.68)
	dark_mat.set_shader_parameter("rim_strength", 0.22)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = skin["eye"]
	eye_mat.roughness = 0.10
	if _current_skin_id == 4:
		eye_mat.emission_enabled = true
		eye_mat.emission = skin["eye"]
		eye_mat.emission_energy_multiplier = 0.9

	for path in [
		"Visual/BodyPivot/Torso",
		"Visual/BodyPivot/Rump",
		"Visual/BodyPivot/ShoulderFluff",
		"Visual/BodyPivot/BackTuft1",
		"Visual/BodyPivot/BackTuft2",
		"Visual/BodyPivot/HeadPivot/Head",
		"Visual/BodyPivot/HeadPivot/ForeheadTuft",
		"Visual/BodyPivot/HeadPivot/SnoutTop",
		"Visual/BodyPivot/HeadPivot/SnoutBridge",
		"Visual/BodyPivot/HeadPivot/EarLeft",
		"Visual/BodyPivot/HeadPivot/EarRight",
		"Visual/BodyPivot/LegFL/Upper",
		"Visual/BodyPivot/LegFR/Upper",
		"Visual/BodyPivot/LegBL/Haunch",
		"Visual/BodyPivot/LegBL/Upper",
		"Visual/BodyPivot/LegBR/Haunch",
		"Visual/BodyPivot/LegBR/Upper",
		"Visual/BodyPivot/TailPivot/TailBase",
		"Visual/BodyPivot/TailPivot/TailMid",
		"Visual/BodyPivot/TailPivot/TailPlush",
		"Visual/BodyPivot/TailPivot/TailFluffL",
		"Visual/BodyPivot/TailPivot/TailFluffR",
	]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh:
			mesh.material_override = primary_mat

	for path in [
		"Visual/BodyPivot/Belly",
		"Visual/BodyPivot/ChestRuff",
		"Visual/BodyPivot/ChestRuffLeft",
		"Visual/BodyPivot/ChestRuffRight",
		"Visual/BodyPivot/ChestRuffLower",
		"Visual/BodyPivot/ChestSpikeCenter",
		"Visual/BodyPivot/ChestSpikeLeft",
		"Visual/BodyPivot/ChestSpikeRight",
		"Visual/BodyPivot/HeadPivot/ForeheadTuftCream",
		"Visual/BodyPivot/HeadPivot/BrowLeft",
		"Visual/BodyPivot/HeadPivot/BrowRight",
		"Visual/BodyPivot/HeadPivot/CheekLeft",
		"Visual/BodyPivot/HeadPivot/CheekRight",
		"Visual/BodyPivot/HeadPivot/CheekTuftLeft",
		"Visual/BodyPivot/HeadPivot/CheekTuftRight",
		"Visual/BodyPivot/HeadPivot/SnoutBottom",
		"Visual/BodyPivot/HeadPivot/ChinFluff",
		"Visual/BodyPivot/HeadPivot/EarLeftInner",
		"Visual/BodyPivot/HeadPivot/EarLeftFluff",
		"Visual/BodyPivot/HeadPivot/EarRightInner",
		"Visual/BodyPivot/HeadPivot/EarRightFluff",
		"Visual/BodyPivot/TailPivot/TailTip",
		"Visual/BodyPivot/TailPivot/TailTipPoint",
	]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh:
			mesh.material_override = fluff_mat

	for path in [
		"Visual/BodyPivot/HeadPivot/Nose",
		"Visual/BodyPivot/HeadPivot/EyelidLeft",
		"Visual/BodyPivot/HeadPivot/EyelidRight",
		"Visual/BodyPivot/HeadPivot/EarLeftTip",
		"Visual/BodyPivot/HeadPivot/EarRightTip",
		"Visual/BodyPivot/LegFL/Sock",
		"Visual/BodyPivot/LegFL/Paw",
		"Visual/BodyPivot/LegFL/ToeL",
		"Visual/BodyPivot/LegFL/ToeC",
		"Visual/BodyPivot/LegFL/ToeR",
		"Visual/BodyPivot/LegFR/Sock",
		"Visual/BodyPivot/LegFR/Paw",
		"Visual/BodyPivot/LegFR/ToeL",
		"Visual/BodyPivot/LegFR/ToeC",
		"Visual/BodyPivot/LegFR/ToeR",
		"Visual/BodyPivot/LegBL/Sock",
		"Visual/BodyPivot/LegBL/Paw",
		"Visual/BodyPivot/LegBL/ToeL",
		"Visual/BodyPivot/LegBL/ToeC",
		"Visual/BodyPivot/LegBL/ToeR",
		"Visual/BodyPivot/LegBR/Sock",
		"Visual/BodyPivot/LegBR/Paw",
		"Visual/BodyPivot/LegBR/ToeL",
		"Visual/BodyPivot/LegBR/ToeC",
		"Visual/BodyPivot/LegBR/ToeR",
	]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh:
			mesh.material_override = dark_mat

	for path in [
		"Visual/BodyPivot/HeadPivot/EyeLeft",
		"Visual/BodyPivot/HeadPivot/EyeRight",
	]:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh:
			mesh.material_override = eye_mat


func cancel_mouse_orbit() -> void:
	_orbiting = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _is_any_ui_open() -> bool:
	var scene_root := get_tree().current_scene if get_tree() else null
	var ui := scene_root.get_node_or_null("LobbyUI") if scene_root else get_node_or_null("../../LobbyUI")
	if not ui:
		return false
	for overlay_name in ["MenuRoot", "PauseOverlay", "BonfireOverlay", "WorldMapOverlay", "DeathOverlay", "LoadingOverlay"]:
		var n := ui.get_node_or_null(overlay_name) as CanvasItem
		if n and n.visible:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or _dead:
		return
	if _is_any_ui_open():
		if _orbiting:
			cancel_mouse_orbit()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_trigger_attack()
		elif event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
			_toggle_lock_on()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = event.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _orbiting else Input.MOUSE_MODE_VISIBLE
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_spring_arm.spring_length = clamp(_spring_arm.spring_length - zoom_step, min_zoom, max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_spring_arm.spring_length = clamp(_spring_arm.spring_length + zoom_step, min_zoom, max_zoom)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F or event.keycode == KEY_J:
			_trigger_attack(0)
		elif event.keycode == KEY_T or event.keycode == KEY_K:
			_trigger_attack(1)
		elif event.keycode == KEY_C or event.keycode == KEY_L:
			_trigger_attack(2)
		elif event.keycode == KEY_V or event.keycode == KEY_X:
			_trigger_dash()
		elif event.keycode == KEY_R or event.keycode == KEY_H or event.keycode == KEY_G or event.keycode == KEY_1:
			_trigger_flask()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_E:
			if _resting_bonfire == null:
				try_interact_nearby()
		elif event.keycode == KEY_TAB:
			_toggle_lock_on()
	elif event is InputEventJoypadButton and event.pressed:
		_handle_joypad_button(event.button_index)
	elif event is InputEventMouseMotion and _orbiting:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, min_pitch, max_pitch)
		_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	_stamina_regen_wait = stamina_regen_delay
	return true


func _trigger_attack(attack_type: int = 0) -> void:
	# Airborne attack triggers the devastating Jump Ground-Smash!
	if not is_on_floor() and not _jump_smashing and not _attacking and not _drinking:
		if _spend_stamina(24.0):
			_jump_smashing = true
			_attacking = true
			_attack_type = 3
			_attack_timer = 0.0
			_active_attack_duration = 1.2
			_hit_enemies_this_swing.clear()
			velocity.y = -16.5
			var forward := -_visual.global_transform.basis.z.normalized()
			velocity.x = forward.x * 6.5
			velocity.z = forward.z * 6.5
		return
	if _riposte_timer > 0.0 and is_instance_valid(_riposte_target) and _riposte_target.has_method("is_parry_staggered") and _riposte_target.is_parry_staggered():
		var d_rip := global_position.distance_to(_riposte_target.global_position)
		if d_rip <= 6.5:
			_execute_critical_riposte(_riposte_target)
			return
	if attack_type == 2 and _power_cd > 0.0:
		return
	var cost := 12.0 if attack_type == 0 else (26.0 if attack_type == 1 else 24.0)
	if not _attacking:
		if attack_type == 2 and fp < 18.0:
			return
		if not _spend_stamina(cost):
			return
		if attack_type == 2:
			fp = maxf(0.0, fp - 18.0)
		_start_attack(_combo_step if attack_type == 0 else 0, attack_type)
	elif attack_type == 0 and _attack_type == 0 and _attack_timer > _active_attack_duration * 0.42:
		_attack_queued = true


func _execute_critical_riposte(target: Node3D) -> void:
	_riposte_timer = 0.0
	_riposte_target = null
	_blocking = false
	_attacking = true
	_attack_timer = 0.0
	_attack_type = 4
	_active_attack_duration = 0.66
	_hit_enemies_this_swing.clear()
	var to_t := target.global_position - global_position
	to_t.y = 0.0
	if to_t.length_squared() > 0.001:
		var dir := to_t.normalized()
		_visual.rotation.y = atan2(-dir.x, -dir.z)
		velocity.x = dir.x * 16.0
		velocity.z = dir.z * 16.0
		if target.has_method("take_damage"):
			target.take_damage(150.0, dir)
	if _slash_mat:
		_slash_mat.albedo_color = Color(1.0, 0.85, 0.22, 0.98)
	_slash_arc.visible = true
	_slash_arc.scale = Vector3.ONE * 1.65
	_trigger_hitstop(105)
	_add_screen_shake(0.42, 0.32)
	_fov_punch = 8.0
	_spawn_burst(target.global_position + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.85, 0.24), 26, 9.0, 0.14, 0.52)
	if _sfx:
		_sfx.play("smash", 0.05, -1.5)


func _handle_joypad_button(btn: int) -> void:
	if btn == _get_bind("light_attack", JOY_BUTTON_RIGHT_SHOULDER):
		_trigger_attack(0)
	elif btn == _get_bind("heavy_attack", 101):
		_trigger_attack(1)
	elif btn == _get_bind("weapon_art", 100):
		_trigger_attack(2)
	elif btn == _get_bind("flask", JOY_BUTTON_X):
		_trigger_flask()
	elif btn == _get_bind("dash", JOY_BUTTON_LEFT_STICK) and _get_bind("dash", JOY_BUTTON_LEFT_STICK) != _get_bind("sprint", JOY_BUTTON_B):
		_trigger_dash()
	elif btn == _get_bind("jump", JOY_BUTTON_A):
		if is_on_floor() and _spend_stamina(12.0):
			velocity.y = jump_velocity
	elif btn == _get_bind("lock_on", JOY_BUTTON_RIGHT_STICK):
		_toggle_lock_on()
	elif btn == JOY_BUTTON_Y:
		if _resting_bonfire == null:
			try_interact_nearby()


func _get_bind(action_name: String, fallback: int) -> int:
	var net := get_tree().current_scene.get_node_or_null("NetworkManager") if get_tree() and get_tree().current_scene else null
	if net and net.has_method("get_joy_bind"):
		return int(net.get_joy_bind(action_name, fallback))
	return fallback


func grant_flask(amount: int = 1) -> bool:
	fp = minf(max_fp, fp + 25.0)
	if flasks >= max_flasks:
		return false
	flasks = mini(max_flasks, flasks + amount)
	_parry_flash_timer = 0.25
	if _slash_mat:
		_slash_mat.albedo_color = Color(1.0, 0.86, 0.28, 0.82)
	_slash_arc.visible = true
	_slash_arc.scale = Vector3.ONE * 1.05
	return true


func _trigger_flask() -> void:
	if _dead or _drinking or _attacking or flasks <= 0 or health >= max_health:
		return
	_drinking = true
	_drink_timer = 0.0
	_drink_healed = false
	flasks -= 1


func _trigger_dash() -> void:
	if _dash_cd > 0.0 or not _spend_stamina(22.0):
		return
	_dash_cd = dash_cooldown
	var forward := -_visual.global_transform.basis.z.normalized()
	var joy_back := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y) > 0.35
	var key_back := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var is_back_dash := is_instance_valid(_locked_enemy) and (joy_back or key_back)
	var dash_dir := -forward if is_back_dash else forward
	var dash_speed := 26.5 if is_back_dash else 28.5
	velocity.x = dash_dir.x * dash_speed
	velocity.z = dash_dir.z * dash_speed
	if is_on_floor():
		velocity.y = 4.2 if is_back_dash else 4.6
	_dash_anim_duration = 0.32 if is_back_dash else 0.34
	_dash_anim_timer = _dash_anim_duration
	_dash_is_back = is_back_dash
	if is_back_dash:
		_dodge_invuln_timer = maxf(_dodge_invuln_timer, 0.26)
		_body_pivot.rotation.x = 0.28
		_body_pivot.scale = Vector3(0.88, 0.90, 1.20)
		_fov_punch = 5.0
		_add_screen_shake(0.08, 0.11)
		_spawn_burst(global_position + forward * 0.45 + Vector3(0.0, 0.28, 0.0), Color(0.95, 0.92, 0.88), 10, 4.2, 0.10, 0.30)
	else:
		_body_pivot.scale = Vector3(0.84, 0.86, 1.28)
		_fov_punch = 6.5
		_add_screen_shake(0.09, 0.12)
		_spawn_burst(global_position + Vector3(0.0, 0.32, 0.0), Color(1.0, 0.90, 0.94), 12, 4.5, 0.11, 0.35)
	if _sfx:
		_sfx.play("dash", 0.10, -6.0)


func _start_attack(step: int, attack_type: int = 0) -> void:
	_attacking = true
	_attack_timer = 0.0
	_attack_type = attack_type
	_combo_step = step % 3
	_attack_queued = false
	_hit_enemies_this_swing.clear()
	if _sfx:
		_sfx.play("swing", 0.12, -5.5 if attack_type == 0 else -3.0)
	match attack_type:
		0: # 3-hit Sif light combo (finisher is slightly weightier!)
			_active_attack_duration = attack_duration * (1.16 if _combo_step == 2 else 1.0)
		1: # Heavy 360 spin slam
			_active_attack_duration = heavy_duration
		2: # Power blossom dash-cleave
			_active_attack_duration = power_duration
			_power_cd = power_cooldown
			_fov_punch = 5.5

	if is_multiplayer_authority():
		var forward := -_visual.global_transform.basis.z.normalized()
		var lunge := attack_lunge_speed * (1.28 if (attack_type == 0 and _combo_step == 2) else 1.0)
		if attack_type == 0 and _combo_step == 2 and is_on_floor():
			velocity.y = 4.4
		elif attack_type == 1:
			lunge = attack_lunge_speed * 0.85
			if is_on_floor():
				velocity.y = 4.5
		elif attack_type == 2:
			lunge = attack_lunge_speed * 2.15
		velocity.x += forward.x * lunge
		velocity.z += forward.z * lunge
		if _is_networked():
			_rpc_trigger_attack.rpc(_combo_step, _attack_type)


func _is_networked() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


@rpc("authority", "call_remote", "reliable")
func _rpc_trigger_attack(step: int, attack_type: int = 0) -> void:
	_attacking = true
	_attack_timer = 0.0
	_attack_type = attack_type
	_combo_step = step % 3
	_attack_queued = false
	match attack_type:
		0:
			_active_attack_duration = attack_duration * (1.16 if _combo_step == 2 else 1.0)
		1:
			_active_attack_duration = heavy_duration
		2:
			_active_attack_duration = power_duration


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_appearance(skin_id: int, weapon_id: String, armor_id: String, is_resting_now: bool) -> void:
	if skin_id != _current_skin_id:
		apply_skin(skin_id)
	equipped_weapon = weapon_id
	equipped_armor = armor_id
	_apply_equipment_stats()
	if is_resting_now and not _remote_resting:
		_remote_resting = true
		if _sword_pivot and _visual and _sword_pivot.get_parent() != _visual:
			_sword_pivot.reparent(_visual, true)
	elif not is_resting_now and _remote_resting:
		_remote_resting = false
		_attach_sword_to_mouth(false)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_hit_flash() -> void:
	_hit_flash_timer = 0.24
	_set_fox_hit_flash(1.0)


func _broadcast_appearance() -> void:
	if not _is_networked() or not is_multiplayer_authority():
		return
	_rpc_sync_appearance.rpc(_current_skin_id, equipped_weapon, equipped_armor, _resting_bonfire != null)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_state(pos: Vector3, facing: float, horiz_speed: float, on_floor: bool, vel_y: float) -> void:
	_remote_pos = pos
	_remote_facing = facing
	_remote_speed = horiz_speed
	_remote_on_floor = on_floor
	_remote_vel_y = vel_y


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		global_position = global_position.lerp(_remote_pos, clampf(14.0 * delta, 0.0, 1.0))
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _remote_facing, clampf(14.0 * delta, 0.0, 1.0))
		if _hit_flash_timer > 0.0:
			_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
			_set_fox_hit_flash(clampf(_hit_flash_timer / 0.24, 0.0, 1.0))
		if _remote_resting:
			_idle_time += delta
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.42 + sin(_idle_time * 1.8) * 0.008, clampf(8.0 * delta, 0.0, 1.0))
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.72, clampf(8.0 * delta, 0.0, 1.0))
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.68 + sin(_idle_time * 1.5) * 0.025, clampf(6.0 * delta, 0.0, 1.0))
			_leg_fl.position.x = lerpf(_leg_fl.position.x, -0.14, clampf(8.0 * delta, 0.0, 1.0))
			_leg_fr.position.x = lerpf(_leg_fr.position.x, 0.14, clampf(8.0 * delta, 0.0, 1.0))
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.72, clampf(8.0 * delta, 0.0, 1.0))
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.72, clampf(8.0 * delta, 0.0, 1.0))
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 1.15, clampf(8.0 * delta, 0.0, 1.0))
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 1.15, clampf(8.0 * delta, 0.0, 1.0))
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.555, clampf(8.0 * delta, 0.0, 1.0))
			_tail_pivot.rotation.y = lerpf(_tail_pivot.rotation.y, 2.214, clampf(7.0 * delta, 0.0, 1.0))
			_tail_pivot.rotation.z = lerpf(_tail_pivot.rotation.z, -0.557, clampf(8.0 * delta, 0.0, 1.0))
			if _sword_pivot and _sword_pivot.get_parent() == _visual:
				_sword_pivot.position = _sword_pivot.position.lerp(Vector3(-0.78, 0.14, 0.10), clampf(7.0 * delta, 0.0, 1.0))
				_sword_pivot.rotation = _sword_pivot.rotation.lerp(Vector3(0.04, 1.42, -0.10), clampf(7.0 * delta, 0.0, 1.0))
			return
		_animate_fox(delta, _remote_speed, _remote_on_floor, _remote_vel_y)
		_animate_attack(delta)
		return

	if _dead:
		_death_timer += delta
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(4.5 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(4.5 * delta, 0.0, 1.0))
		move_and_slide()
		# Multi-phase dramatic tumble roll onto the grass with natural limb relaxation.
		if _death_timer < 0.72:
			var t := _death_timer / 0.72
			var ease_t := 1.0 - pow(1.0 - t, 2.4)
			var bounce := sin(t * PI) * 0.16
			_visual.rotation.z = lerpf(0.0, PI * 0.48 + TAU * 0.25, ease_t)
			_body_pivot.position.y = lerpf(0.46, 0.27, ease_t) + bounce
			_body_pivot.rotation.x = lerpf(0.0, 0.26, ease_t)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.30, 8.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, 0.35, 8.0 * delta)
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.58, 7.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.32, 7.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.66, 7.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, -0.25, 7.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, -0.40, 6.0 * delta)
			_tail_pivot.rotation.y = lerpf(_tail_pivot.rotation.y, 0.38, 6.0 * delta)
		else:
			_visual.rotation.z = PI * 0.48 + TAU * 0.25
			_body_pivot.position.y = 0.27
		# Slowly orbit camera slightly higher during death screen.
		_yaw += delta * 0.35
		_camera_pivot.rotation = Vector3(clampf(_pitch, -0.55, -0.25), _yaw, 0.0)
		return

	if _resting_bonfire != null:
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		move_and_slide()
		_update_heal_fx(delta)
		# Classic upright sitting fox pose matching the reference: tall chest, level alert head,
		# straight vertical front legs planted together, butt on ground, tail curled around the side/paws!
		_idle_time += delta
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.42 + sin(_idle_time * 1.8) * 0.008, clampf(8.0 * delta, 0.0, 1.0))
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.72, clampf(8.0 * delta, 0.0, 1.0))
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.68 + sin(_idle_time * 1.5) * 0.025, clampf(6.0 * delta, 0.0, 1.0))
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		_leg_fl.position.x = lerpf(_leg_fl.position.x, -0.14, clampf(8.0 * delta, 0.0, 1.0))
		_leg_fr.position.x = lerpf(_leg_fr.position.x, 0.14, clampf(8.0 * delta, 0.0, 1.0))
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.72, clampf(8.0 * delta, 0.0, 1.0))
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.72, clampf(8.0 * delta, 0.0, 1.0))
		_leg_fl.scale.y = lerpf(_leg_fl.scale.y, 1.08, clampf(8.0 * delta, 0.0, 1.0))
		_leg_fr.scale.y = lerpf(_leg_fr.scale.y, 1.08, clampf(8.0 * delta, 0.0, 1.0))
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 1.15, clampf(8.0 * delta, 0.0, 1.0))
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 1.15, clampf(8.0 * delta, 0.0, 1.0))
		_leg_bl.scale.y = lerpf(_leg_bl.scale.y, 0.78, clampf(8.0 * delta, 0.0, 1.0))
		_leg_br.scale.y = lerpf(_leg_br.scale.y, 0.78, clampf(8.0 * delta, 0.0, 1.0))
		# Wrap fluffy tail low along the ground around the right side toward the front paws!
		_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.555, clampf(8.0 * delta, 0.0, 1.0))
		_tail_pivot.rotation.y = lerpf(_tail_pivot.rotation.y, 2.214 + sin(_idle_time * 1.4) * 0.04, clampf(7.0 * delta, 0.0, 1.0))
		_tail_pivot.rotation.z = lerpf(_tail_pivot.rotation.z, -0.557, clampf(8.0 * delta, 0.0, 1.0))
		# Rest the greatsword cleanly on the grass beside the fox so its mouth is empty!
		if _sword_pivot and _sword_pivot.get_parent() == _visual:
			_sword_pivot.position = _sword_pivot.position.lerp(Vector3(-0.78, 0.14, 0.10), clampf(7.0 * delta, 0.0, 1.0))
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(Vector3(0.04, 1.42, -0.10), clampf(7.0 * delta, 0.0, 1.0))
		_update_blink(delta)
		if _ear_l and _ear_r:
			var ear_sw := pow(maxf(0.0, sin(_idle_time * 1.1 + sin(_idle_time * 0.4) * 2.0)), 18.0) * 0.14
			_ear_l.rotation.z = lerpf(_ear_l.rotation.z, _ear_l_base_rot.z + ear_sw, 8.0 * delta)
			_ear_r.rotation.z = lerpf(_ear_r.rotation.z, _ear_r_base_rot.z - ear_sw * 0.5, 8.0 * delta)
		_yaw += delta * 0.12
		_camera_pivot.rotation = Vector3(clampf(_pitch, -0.45, -0.18), _yaw, 0.0)
		return

	var orbit_input := 0.0
	if _power_cd > 0.0:
		_power_cd = maxf(0.0, _power_cd - delta)
	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - delta)
	if _riposte_timer > 0.0:
		_riposte_timer = maxf(0.0, _riposte_timer - delta)
		if _riposte_timer <= 0.0:
			_riposte_target = null
	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
		_slash_arc.visible = true
		_slash_arc.rotation = Vector3(0.0, _parry_flash_timer * 14.0, 0.0)
		_slash_arc.scale = Vector3.ONE * lerpf(1.45, 0.85, _parry_flash_timer / 0.35)
		if _slash_mat:
			_slash_mat.albedo_color = Color(1.0, 0.96, 0.55, (_parry_flash_timer / 0.35) * 0.92)
	# Edge-detect analog triggers: RT = Heavy Spin, LT = Weapon Art.
	var rt_val := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if rt_val > 0.55 and not _rt_held:
		_rt_held = true
		_trigger_attack(1)
	elif rt_val < 0.25:
		_rt_held = false

	var lt_val := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if lt_val > 0.55 and not _lt_held:
		_lt_held = true
		_trigger_attack(2)
	elif lt_val < 0.25:
		_lt_held = false

	var joy_block := Input.is_joy_button_pressed(0, _get_bind("block", JOY_BUTTON_LEFT_SHOULDER))
	var wants_block := (Input.is_key_pressed(KEY_B) or Input.is_key_pressed(KEY_ALT) or joy_block) and not _attacking and not _drinking
	if wants_block:
		if not _blocking:
			_block_held_time = 0.0
		_blocking = true
		_block_held_time += delta
	else:
		_blocking = false
		_block_held_time = 0.0
	if _orbiting and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		cancel_mouse_orbit()
	if _dodge_invuln_timer > 0.0:
		_dodge_invuln_timer = maxf(0.0, _dodge_invuln_timer - delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		_visual.visible = (int(_invuln_timer * 18.0) % 2) == 0
	else:
		_visual.visible = true
	if fp < max_fp:
		fp = minf(max_fp, fp + fp_regen_rate * delta)
	if Input.is_key_pressed(KEY_Q):
		orbit_input += 1.0
	if Input.is_key_pressed(KEY_E):
		orbit_input -= 1.0
	# Right-stick camera orbit on controller.
	var joy_rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var joy_ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(joy_rx) > 0.16:
		_yaw -= joy_rx * keyboard_orbit_speed * 1.15 * delta
		_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	if absf(joy_ry) > 0.16:
		_pitch = clampf(_pitch - joy_ry * keyboard_orbit_speed * 0.85 * delta, min_pitch, max_pitch)
		_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	if orbit_input != 0.0:
		_yaw += orbit_input * keyboard_orbit_speed * delta
		_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif (Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE)) and _spend_stamina(12.0):
		velocity.y = jump_velocity

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	# Left-stick analog movement with radial deadzone and pressure-sensitive walk speed.
	var joy_lx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var joy_ly := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var stick_raw := Vector2(joy_lx, -joy_ly)
	var stick_len := stick_raw.length()
	var deadzone := 0.16
	if stick_len > deadzone:
		var stick_mag := clampf((stick_len - deadzone) / (1.0 - deadzone), 0.0, 1.0)
		# Gentle curve: light tilt = slow prowling walk, full tilt = brisk run.
		var curved_mag := lerpf(0.22, 1.0, pow(stick_mag, 1.35))
		var stick_dir := stick_raw / stick_len
		input_vec += stick_dir * curved_mag
	var move_strength := clampf(input_vec.length(), 0.0, 1.0)
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	var cam_basis := Basis(Vector3.UP, _yaw)
	var forward := -cam_basis.z
	var right := cam_basis.x
	var move_dir := (forward * input_vec.y + right * input_vec.x)
	if move_dir.length_squared() > 0.0001:
		move_dir = move_dir.normalized()

	var sprint_btn := _get_bind("sprint", JOY_BUTTON_B)
	var b_now := Input.is_joy_button_pressed(0, sprint_btn)
	if b_now:
		if not _b_held:
			_b_held = true
			_b_hold_time = 0.0
		else:
			_b_hold_time += delta
	elif _b_held:
		# Released before hold threshold -> crisp tap = Fox Dash!
		if _b_hold_time <= _b_tap_threshold:
			_trigger_dash()
		_b_held = false
		_b_hold_time = 0.0

	var joy_sprint := b_now and _b_hold_time > _b_tap_threshold
	var wants_sprint := (Input.is_key_pressed(KEY_SHIFT) or joy_sprint) and move_strength > 0.55 and stamina > 1.0
	if wants_sprint:
		stamina = maxf(0.0, stamina - 22.0 * delta)
		_stamina_regen_wait = stamina_regen_delay
	elif _stamina_regen_wait > 0.0:
		_stamina_regen_wait = maxf(0.0, _stamina_regen_wait - delta)
	else:
		stamina = minf(max_stamina, stamina + stamina_regen_rate * delta)

	var base_speed := (sprint_speed if wants_sprint else walk_speed) * move_strength
	var target_speed := base_speed * (0.42 if _drinking else (0.50 if _blocking else 1.0))
	var target_vel := move_dir * target_speed

	velocity.x = lerpf(velocity.x, target_vel.x, clampf(acceleration * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, clampf(acceleration * delta, 0.0, 1.0))

	_update_juice(delta)
	if _sword_pickup_timer > 0.0 and _sword_pivot and _sword_pivot.get_parent() == _head_pivot:
		_sword_pickup_timer = maxf(0.0, _sword_pickup_timer - delta)
		_sword_pivot.position = _sword_pivot.position.lerp(MOUTH_SWORD_POS, clampf(12.0 * delta, 0.0, 1.0))
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, clampf(12.0 * delta, 0.0, 1.0))
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.35 * sin((_sword_pickup_timer / 0.36) * PI), clampf(14.0 * delta, 0.0, 1.0))
		if _sword_pickup_timer <= 0.0:
			_sword_pivot.position = MOUTH_SWORD_POS
	move_and_slide()

	# Landing dust & soft squash when hitting the ground from a jump!
	var now_on_floor := is_on_floor()
	if _was_airborne and now_on_floor and _last_vel_y < -5.5 and not _jump_smashing:
		var impact := clampf((-_last_vel_y - 5.5) / 14.0, 0.25, 1.0)
		_body_pivot.scale = Vector3(1.0 + 0.18 * impact, 1.0 - 0.18 * impact, 1.0 + 0.18 * impact)
		_spawn_burst(global_position + Vector3(0.0, 0.15, 0.0), Color(0.86, 0.80, 0.68), 8, 3.2, 0.09, 0.30)
		_add_screen_shake(0.07 * impact, 0.10)
	_was_airborne = not now_on_floor
	_last_vel_y = velocity.y

	# Detect Jump Smash ground impact!
	if _jump_smashing and now_on_floor:
		_jump_smashing = false
		_attacking = false
		_attack_type = 0
		_smash_wave_timer = 0.42
		_hit_enemies_this_swing.clear()
		if is_multiplayer_authority():
			_check_sword_hits(_weapon_damage * 2.3, 6.4, true)
		_body_pivot.scale = Vector3(1.28, 0.66, 1.28)
		_add_screen_shake(0.40, 0.34)
		_fov_punch = 7.5
		_trigger_hitstop(70)
		_spawn_burst(global_position + Vector3(0.0, 0.22, 0.0), Color(1.0, 0.66, 0.22), 26, 8.2, 0.15, 0.50)
		if _sfx:
			_sfx.play("smash", 0.06, -1.5)
		_slash_arc.visible = true
		_slash_arc.rotation = Vector3.ZERO
		if _slash_mat:
			_slash_mat.albedo_color = Color(1.0, 0.62, 0.16, 0.94)

	if _smash_wave_timer > 0.0:
		_smash_wave_timer = maxf(0.0, _smash_wave_timer - delta)
		var wt := 1.0 - (_smash_wave_timer / 0.42)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.42 * (1.0 - wt), 16.0 * delta)
		_slash_arc.visible = true
		_slash_arc.rotation = Vector3(0.0, wt * 2.2, 0.0)
		_slash_arc.scale = Vector3.ONE * lerpf(0.85, 2.75, 1.0 - pow(1.0 - wt, 2.5))
		if _slash_mat:
			_slash_mat.albedo_color = Color(1.0, 0.62, 0.16, (1.0 - wt) * 0.92)
		if _smash_wave_timer <= 0.0 and not _attacking and not _drinking:
			_slash_arc.visible = false
	_body_pivot.scale = _body_pivot.scale.lerp(Vector3.ONE, 12.0 * delta)

	if global_position.y < -20.0:
		global_position = Vector3(0.0, 12.0, 0.0)
		velocity = Vector3.ZERO
		_ensure_above_terrain()

	if is_instance_valid(_locked_enemy):
		if ("_dead" in _locked_enemy and bool(_locked_enemy._dead)) or global_position.distance_to(_locked_enemy.global_position) > 34.0:
			_locked_enemy = null
			if _lock_reticle:
				_lock_reticle.visible = false
		else:
			# Smooth DS3 camera tracking & glowing white lock-on reticle!
			var target_pt := _locked_enemy.global_position + Vector3(0.0, 0.85, 0.0)
			if _lock_reticle:
				_lock_reticle.visible = true
				_lock_reticle.global_position = target_pt
				_lock_reticle.rotation.z += delta * 2.5
			var to_enemy := target_pt - global_position
			var desired_yaw := atan2(-to_enemy.x, -to_enemy.z)
			_yaw = lerp_angle(_yaw, desired_yaw, clampf(8.5 * delta, 0.0, 1.0))
			_pitch = lerpf(_pitch, clampf(-0.28 + (to_enemy.y * 0.04), -0.65, 0.10), clampf(6.0 * delta, 0.0, 1.0))
			_camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	elif _lock_reticle:
		_lock_reticle.visible = false

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_instance_valid(_locked_enemy):
		# Face locked enemy while strafing / circling!
		var to_e := _locked_enemy.global_position - global_position
		var lock_angle := atan2(-to_e.x, -to_e.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, lock_angle, clampf(turn_speed * 1.4 * delta, 0.0, 1.0))
	elif move_dir.length_squared() > 0.01:
		var target_angle := atan2(-move_dir.x, -move_dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, clampf(turn_speed * delta, 0.0, 1.0))

	_animate_fox(delta, horiz_speed, is_on_floor(), velocity.y)
	_animate_attack(delta)
	_animate_flask(delta)
	_update_heal_fx(delta)

	if _is_networked():
		_net_send_accum += delta
		if _net_send_accum >= 0.04:
			_net_send_accum = 0.0
			_rpc_sync_state.rpc(global_position, _visual.rotation.y, horiz_speed, is_on_floor(), velocity.y)


func _update_blink(delta: float) -> void:
	if not _eye_l or not _eye_r:
		return
	if _blink_phase > 0.0:
		_blink_phase = maxf(0.0, _blink_phase - delta)
		var bt := 1.0 - (_blink_phase / 0.15)
		var close_amt := sin(bt * PI)
		var sy := lerpf(1.16, 0.12, close_amt)
		_eye_l.scale.y = sy
		_eye_r.scale.y = sy
	else:
		_eye_l.scale.y = lerpf(_eye_l.scale.y, 1.16, 16.0 * delta)
		_eye_r.scale.y = lerpf(_eye_r.scale.y, 1.16, 16.0 * delta)
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_phase = 0.15
			_blink_timer = _burst_rng.randf_range(2.6, 5.4)


func _animate_fox(delta: float, horiz_speed: float, on_floor: bool, vel_y: float) -> void:
	_idle_time += delta
	_update_blink(delta)
	if _step_dust_cd > 0.0:
		_step_dust_cd = maxf(0.0, _step_dust_cd - delta)

	# Track angular turn rate & acceleration for lifelike banking, head lead & tail inertia
	var d_yaw := angle_difference(_prev_facing, _visual.rotation.y) / maxf(delta, 0.001)
	_turn_rate = lerpf(_turn_rate, clampf(d_yaw, -6.5, 6.5), clampf(11.0 * delta, 0.0, 1.0))
	_prev_facing = _visual.rotation.y
	var accel := clampf((horiz_speed - _prev_horiz_speed) / maxf(delta, 0.001), -18.0, 18.0)
	_accel_pitch = lerpf(_accel_pitch, accel * 0.011, clampf(9.0 * delta, 0.0, 1.0))
	_prev_horiz_speed = horiz_speed

	_leg_fl.position.x = lerpf(_leg_fl.position.x, -0.19, 10.0 * delta)
	_leg_fr.position.x = lerpf(_leg_fr.position.x, 0.19, 10.0 * delta)
	_leg_fl.scale.y = lerpf(_leg_fl.scale.y, 1.0, 10.0 * delta)
	_leg_fr.scale.y = lerpf(_leg_fr.scale.y, 1.0, 10.0 * delta)
	_leg_bl.scale.y = lerpf(_leg_bl.scale.y, 1.0, 10.0 * delta)
	_leg_br.scale.y = lerpf(_leg_br.scale.y, 1.0, 10.0 * delta)
	_tail_pivot.rotation.z = lerpf(_tail_pivot.rotation.z, clampf(_turn_rate * 0.06, -0.25, 0.25), 10.0 * delta)

	var speed_ratio := clampf(horiz_speed / sprint_speed, 0.0, 1.0)
	var moving := horiz_speed > 0.18
	var tail_target_y := 0.0
	var ear_pin := 0.0

	# 1. Dedicated Dash / Back-Dash predatory leap-glide & evasion hop!
	if _dash_anim_timer > 0.0:
		_dash_anim_timer = maxf(0.0, _dash_anim_timer - delta)
		var dt := 1.0 - (_dash_anim_timer / maxf(_dash_anim_duration, 0.01))
		var env := sin(dt * PI)
		if _dash_is_back:
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.44 + env * 0.12, 16.0 * delta)
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.34 * env, 16.0 * delta)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.88 * env, 18.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.82 * env, 18.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, -0.42 * env, 18.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, -0.38 * env, 18.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.52 * env, 14.0 * delta)
			ear_pin = -0.18 * env
		else:
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.40 + env * 0.14, 16.0 * delta)
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.22 * env, 16.0 * delta)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, clampf(-_turn_rate * 0.08, -0.28, 0.28), 12.0 * delta)
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -1.05 * env, 18.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.96 * env, 18.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 1.08 * env, 18.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.98 * env, 18.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, -0.24 * env, 16.0 * delta)
			ear_pin = -0.45 * env
		tail_target_y = -_turn_rate * 0.14
	elif not on_floor:
		# 2. Multi-phase Jump: takeoff stretch -> apex float tuck -> diving landing reach!
		var rise_t := clampf(vel_y / maxf(jump_velocity, 1.0), -1.2, 1.0)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.49 + maxf(0.0, rise_t) * 0.05, 12.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, clampf(-vel_y * 0.058, -0.42, 0.42), 11.0 * delta)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, clampf(-_turn_rate * 0.05, -0.22, 0.22), 10.0 * delta)
		if vel_y > 2.2:
			# Energetic upward launch
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.88, 12.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.76, 12.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.92, 12.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.80, 12.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, -0.34, 10.0 * delta)
			ear_pin = -0.30
		elif vel_y < -2.2:
			# Diving landing anticipation — paws reach for the grass, tail lifts for balance!
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.36, 10.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.28, 10.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.34, 10.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.26, 10.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.32, 8.0 * delta)
			ear_pin = -0.18
		else:
			# Graceful apex hang-time tuck
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.62, 10.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.56, 10.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.58, 10.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.52, 10.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.05, 8.0 * delta)
			ear_pin = -0.14
		tail_target_y = sin(_idle_time * 8.5) * 0.16 - _turn_rate * 0.12
	elif moving:
		# 3. True 3-Gait Quadruped Locomotion (4-beat Prowl -> Diagonal Trot -> Bounding Rotary Gallop!)
		var cycle_speed := lerpf(4.6, 16.2, speed_ratio)
		var prev_phase := _anim_time
		_anim_time += delta * cycle_speed
		if speed_ratio >= 0.70:
			# Full Rotary Gallop: front pair reaches together, hind pair drives powerfully together!
			var g_t := clampf((speed_ratio - 0.70) / 0.30, 0.0, 1.0)
			var swing := lerpf(0.66, 0.96, g_t)
			_leg_fl.rotation.x = sin(_anim_time) * swing
			_leg_fr.rotation.x = sin(_anim_time + 0.36) * swing
			_leg_bl.rotation.x = sin(_anim_time + PI) * swing * 1.06
			_leg_br.rotation.x = sin(_anim_time + PI + 0.36) * swing * 1.06
			var bound := maxf(0.0, sin(_anim_time + 0.18))
			_body_pivot.position.y = 0.43 + bound * lerpf(0.11, 0.17, g_t)
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, cos(_anim_time) * 0.16 - 0.05 - _accel_pitch, 14.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -cos(_anim_time) * 0.10 + 0.06, 14.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, clampf(_turn_rate * 0.05, -0.18, 0.18), 10.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.04 + sin(_anim_time - 0.5) * 0.14, 10.0 * delta)
			ear_pin = lerpf(-0.18, -0.34, g_t)
			# Subtle sprint stride dust puff when hind paws kick off!
			if is_multiplayer_authority() and _step_dust_cd <= 0.0 and sin(prev_phase) <= 0.0 and sin(_anim_time) > 0.0:
				_step_dust_cd = 0.24
				_spawn_burst(global_position + Vector3(0.0, 0.10, 0.0), Color(0.86, 0.82, 0.70), 3, 2.2, 0.06, 0.22)
		elif speed_ratio >= 0.34:
			# Bouncy Diagonal Trot with crisp paw snap & chest bounce
			var tr_t := clampf((speed_ratio - 0.34) / 0.36, 0.0, 1.0)
			var swing := lerpf(0.36, 0.66, tr_t)
			var s_a := sin(_anim_time)
			var s_b := sin(_anim_time + PI)
			_leg_fl.rotation.x = s_a * swing + maxf(0.0, s_a) * 0.08
			_leg_br.rotation.x = sin(_anim_time + 0.18) * swing
			_leg_fr.rotation.x = s_b * swing + maxf(0.0, s_b) * 0.08
			_leg_bl.rotation.x = sin(_anim_time + PI + 0.18) * swing
			var bounce := absf(sin(_anim_time)) * lerpf(0.045, 0.10, tr_t)
			_body_pivot.position.y = 0.45 + bounce
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, sin(_anim_time * 2.0) * 0.055 - _accel_pitch, 12.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -sin(_anim_time * 2.0) * 0.035, 12.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, sin(_anim_time) * 0.045, 10.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, lerpf(0.24, 0.12, tr_t) + sin(_anim_time * 2.0) * 0.07, 10.0 * delta)
			ear_pin = -0.10 * tr_t
		else:
			# Deliberate 4-beat Prowling Walk (slow joystick tilt!)
			var w_t := clampf(speed_ratio / 0.34, 0.0, 1.0)
			var swing := lerpf(0.18, 0.38, w_t)
			_leg_fl.rotation.x = sin(_anim_time) * swing
			_leg_br.rotation.x = sin(_anim_time + PI * 0.5) * swing
			_leg_fr.rotation.x = sin(_anim_time + PI) * swing
			_leg_bl.rotation.x = sin(_anim_time + PI * 1.5) * swing
			_body_pivot.position.y = 0.44 + absf(sin(_anim_time * 2.0)) * 0.025
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.04 - _accel_pitch, 10.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.04, 10.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, sin(_anim_time) * 0.03, 8.0 * delta)
			_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.28 + sin(_anim_time) * 0.04, 8.0 * delta)

		# Dynamic banking into turns + subtle head lead into the curve!
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, clampf(-_turn_rate * 0.072, -0.28, 0.28), 11.0 * delta)
		if not _attacking and not _blocking:
			_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, clampf(_turn_rate * 0.08, -0.32, 0.32), 9.0 * delta)
		tail_target_y = sin(_anim_time * 0.85) * lerpf(0.24, 0.42, speed_ratio) - _turn_rate * 0.14
	else:
		# 4. Living Expressive Idle: breathing, curious glances, ear swivels & flowing tail!
		var breath := sin(_idle_time * 2.3)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.46 + breath * 0.017, 8.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, breath * 0.015, 8.0 * delta)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 8.0 * delta)
		if not _attacking and not _blocking and not _drinking:
			var glance_y := sin(_idle_time * 0.65) * 0.16 * pow(maxf(0.0, sin(_idle_time * 0.28)), 2.0)
			_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, glance_y, 5.0 * delta)
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, sin(_idle_time * 1.4) * 0.035, 6.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, sin(_idle_time * 0.9) * 0.055 + glance_y * 0.25, 6.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, 0.0, 10.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.0, 10.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.0, 10.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.0, 10.0 * delta)
		tail_target_y = sin(_idle_time * 2.5) * 0.26 + sin(_idle_time * 1.1) * 0.08
		_tail_pivot.rotation.x = lerpf(_tail_pivot.rotation.x, 0.34 + breath * 0.045, 6.0 * delta)

	# Spring-damped secondary tail whip!
	var tail_force := (tail_target_y - _tail_spring_y) * 56.0 - _tail_vel_y * 8.2
	_tail_vel_y += tail_force * delta
	_tail_spring_y = clampf(_tail_spring_y + _tail_vel_y * delta, -0.95, 0.95)
	if not _attacking:
		_tail_pivot.rotation.y = _tail_spring_y

	# Expressive ears (pin back during combat/sprint/dash, swivel & twitch during idle)
	if _ear_l and _ear_r:
		if _attacking or _blocking:
			ear_pin = minf(ear_pin, -0.32)
		var twitch := pow(maxf(0.0, sin(_idle_time * 1.7 + sin(_idle_time * 0.5) * 3.0)), 18.0) * 0.18
		_ear_l.rotation.x = lerpf(_ear_l.rotation.x, _ear_l_base_rot.x + ear_pin, 12.0 * delta)
		_ear_r.rotation.x = lerpf(_ear_r.rotation.x, _ear_r_base_rot.x + ear_pin, 12.0 * delta)
		_ear_l.rotation.z = lerpf(_ear_l.rotation.z, _ear_l_base_rot.z + twitch, 14.0 * delta)
		_ear_r.rotation.z = lerpf(_ear_r.rotation.z, _ear_r_base_rot.z - twitch * 0.5, 14.0 * delta)

	# Secondary jiggle on hip LootPouch
	if _pouch:
		var jiggle := sin(_anim_time * 2.0) * 0.09 * speed_ratio - clampf(vel_y * 0.025, -0.22, 0.22)
		_pouch.rotation.z = lerpf(_pouch.rotation.z, _pouch_base_rot.z + jiggle, 12.0 * delta)

	# Hit flinch overlay (subtle directional knockback tilt)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
		var f_env := sin((_flinch_timer / 0.28) * PI)
		_body_pivot.rotation.z += _flinch_side * 0.24 * f_env
		_head_pivot.rotation.x += 0.20 * f_env


func _animate_attack(delta: float) -> void:
	if _block_recoil_timer > 0.0:
		_block_recoil_timer = maxf(0.0, _block_recoil_timer - delta)
	if _parry_whip_timer > 0.0:
		_parry_whip_timer = maxf(0.0, _parry_whip_timer - delta)

	if not _attacking:
		if _parry_whip_timer > 0.0:
			# Heroic outward deflection whip-snap on Perfect Parry!
			var pw := 1.0 - (_parry_whip_timer / 0.34)
			var snap := sin(pw * PI)
			_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, -0.52 * snap, 22.0 * delta)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.18 * snap, 20.0 * delta)
			_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, -0.78 * snap, 22.0 * delta)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(-0.18, -0.82 * snap, 0.32 * snap), 22.0 * delta)
		elif _blocking:
			# Turn neck left so the sideways greatsword swings squarely across the front to block/deflect!
			var recoil := sin((_block_recoil_timer / 0.22) * PI) if _block_recoil_timer > 0.0 else 0.0
			_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.18 + recoil * 0.16, 16.0 * delta)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.38 - recoil * 0.04, 16.0 * delta)
			_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.08 - recoil * 0.16, 16.0 * delta)
			_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.64 - recoil * 0.18, 20.0 * delta)
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, -0.15 - recoil * 0.14, 18.0 * delta)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(0.08 + recoil * 0.12, 0.12 - recoil * 0.25, -0.22 - recoil * 0.18), 20.0 * delta)
		else:
			_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, 12.0 * delta)
			if not _drinking and _parry_flash_timer <= 0.0 and _smash_wave_timer <= 0.0:
				_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 12.0 * delta)
				_slash_arc.visible = false
		return

	if _attack_type == 3:
		# Mid-air downward greatsword plunge pose with neck dipped down into the smash.
		_attack_timer += delta
		var dive_t := clampf(_attack_timer / 0.22, 0.0, 1.0)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.58 + sin(dive_t * PI) * 0.22, 18.0 * delta)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.40, 18.0 * delta)
		_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.92, 16.0 * delta)
		_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.92, 16.0 * delta)
		_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.95, 16.0 * delta)
		_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.95, 16.0 * delta)
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(0.58, 0.0, -1.10), 18.0 * delta)
		return

	_attack_timer += delta
	var t := clampf(_attack_timer / _active_attack_duration, 0.0, 1.0)

	if _attack_type == 4:
		# Critical Riposte: ferocious coiled pounce-thrust into explosive upward golden rip!
		if t < 0.22:
			var w := t / 0.22
			var ew := w * w
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.30, 18.0 * delta)
			_body_pivot.rotation.x = lerpf(0.0, -0.24, ew)
			_body_pivot.rotation.y = lerpf(0.0, -0.78, ew)
			_head_pivot.rotation.y = lerpf(0.0, -0.62, ew)
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.25, -0.75, 0.38) * ew
		elif t < 0.62:
			var s := (t - 0.22) / 0.40
			var es := 1.0 - pow(1.0 - s, 3.0)
			_body_pivot.position.y = lerpf(0.30, 0.56, sin(s * PI))
			_body_pivot.rotation.x = lerpf(-0.24, 0.32, es)
			_body_pivot.rotation.y = lerpf(-0.78, 1.28, es)
			_body_pivot.rotation.z = sin(s * PI) * -0.32
			_head_pivot.rotation.y = lerpf(-0.62, 0.95, es)
			_sword_pivot.rotation = _base_sword_rot + Vector3(lerpf(0.25, -0.35, es), lerpf(-0.75, 1.15, es), lerpf(0.38, -0.30, es))
			_slash_arc.visible = true
			_slash_arc.rotation = Vector3(-0.25, lerpf(-1.2, 1.35, es), 0.32)
			_slash_arc.scale = Vector3.ONE * lerpf(1.25, 1.85, es)
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.88, 0.24, (1.0 - s) * 0.98)
		else:
			var r := (t - 0.62) / 0.38
			var er := r * r * (3.0 - 2.0 * r)
			_body_pivot.rotation.x = lerpf(0.32, 0.0, er)
			_body_pivot.rotation.y = lerpf(1.28, 0.0, er)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
			_head_pivot.rotation.y = lerpf(0.95, 0.0, er)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 12.0 * delta)
			_slash_arc.visible = false
	elif _attack_type == 1:
		# Heavy Attack: dramatic 360-degree golden Sif cyclone spin cleave!
		if t < 0.28:
			var w := t / 0.28
			var ease_w := w * w
			_body_pivot.rotation.y = lerpf(0.0, -0.95, ease_w)
			_body_pivot.rotation.x = lerpf(0.0, -0.28, ease_w)
			_body_pivot.rotation.z = lerpf(0.0, -0.18, ease_w)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.30, 16.0 * delta)
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.55, 14.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, 0.45, 14.0 * delta)
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.16, -0.68, 0.30) * ease_w
			_tail_pivot.rotation.y = -0.65 * ease_w
			_slash_arc.visible = false
		elif t < 0.72:
			var s := (t - 0.28) / 0.44
			var ease_s := 1.0 - pow(1.0 - s, 2.5)
			_body_pivot.rotation.y = lerpf(-0.95, TAU - 0.95, ease_s)
			_body_pivot.rotation.x = lerpf(-0.28, 0.10, ease_s)
			_body_pivot.rotation.z = sin(s * PI) * 0.28
			_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.78, 12.0 * delta)
			_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.68, 12.0 * delta)
			_leg_bl.rotation.x = lerpf(_leg_bl.rotation.x, 0.82, 12.0 * delta)
			_leg_br.rotation.x = lerpf(_leg_br.rotation.x, 0.72, 12.0 * delta)
			_tail_pivot.rotation.y = -0.82
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.0, 0.52, -0.06)
			_slash_arc.visible = true
			_slash_arc.rotation = Vector3(0.0, ease_s * TAU, 0.08)
			_slash_arc.scale = Vector3.ONE * lerpf(1.08, 1.46, sin(s * PI))
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.78, 0.28, (1.0 - s) * 0.88)
			if is_multiplayer_authority():
				_check_sword_hits(_weapon_damage * 1.82, 5.1, true)
		else:
			var r := (t - 0.72) / 0.28
			var er := r * r * (3.0 - 2.0 * r)
			_body_pivot.rotation.y = lerpf(-0.95, 0.0, er)
			_body_pivot.rotation.x = lerpf(0.10, 0.0, er)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
			_slash_arc.visible = false
	elif _attack_type == 2:
		# Weapon Art: iaido low coil -> blinding Blossom Corkscrew Dash-Cleave!
		if t < 0.22:
			var w := t / 0.22
			var ease_w := w * w
			_body_pivot.rotation.y = lerpf(0.0, 1.05, ease_w)
			_body_pivot.rotation.x = lerpf(0.0, -0.32, ease_w)
			_body_pivot.rotation.z = lerpf(0.0, 0.22, ease_w)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.27, 18.0 * delta)
			_head_pivot.rotation.y = lerpf(0.0, 0.72, ease_w)
			_head_pivot.rotation.x = lerpf(0.0, -0.18, ease_w)
			_sword_pivot.rotation = _base_sword_rot + Vector3(0.24, 0.78, 0.42) * ease_w
			_tail_pivot.rotation.y = 0.68 * ease_w
			_slash_arc.visible = false
		elif t < 0.58:
			var s := (t - 0.22) / 0.36
			var ease_s := 1.0 - pow(1.0 - s, 3.0)
			_body_pivot.rotation.y = lerpf(1.05, -1.35, ease_s)
			_body_pivot.rotation.x = lerpf(-0.32, 0.22, ease_s)
			_body_pivot.rotation.z = lerpf(0.22, -0.44, sin(s * PI))
			_head_pivot.rotation.y = lerpf(0.72, -1.02, ease_s)
			_tail_pivot.rotation.y = lerpf(0.68, -0.82, ease_s)
			_sword_pivot.rotation = _base_sword_rot + Vector3(-0.22, lerpf(0.78, -1.18, ease_s), lerpf(0.42, -0.24, ease_s))
			_slash_arc.visible = true
			_slash_arc.rotation = Vector3(0.26, lerpf(1.3, -1.5, ease_s), -0.30)
			_slash_arc.scale = Vector3.ONE * lerpf(1.22, 1.62, ease_s)
			if _slash_mat:
				_slash_mat.albedo_color = Color(1.0, 0.44, 0.82, (1.0 - s) * 0.92)
			if is_multiplayer_authority():
				_check_sword_hits(_weapon_damage * 2.65, 5.6, false)
		else:
			var r := (t - 0.58) / 0.42
			var ease_r := r * r * (3.0 - 2.0 * r)
			_body_pivot.rotation.y = lerpf(-1.35, 0.0, ease_r)
			_body_pivot.rotation.x = lerpf(0.22, 0.0, ease_r)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
			_head_pivot.rotation.y = lerpf(-1.02, 0.0, ease_r)
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
			_slash_arc.visible = false
	else:
		# Light 3-Hit Sif Combo: (0) low cleave -> (1) reverse rising slash -> (2) leaping overhead fang slam!
		if _combo_step == 2:
			if t < 0.30:
				var w := t / 0.30
				var ew := w * w
				_body_pivot.rotation.x = lerpf(0.0, -0.40, ew)
				_body_pivot.rotation.y = lerpf(0.0, 0.44, ew)
				_head_pivot.rotation.x = lerpf(0.0, 0.34, ew)
				_leg_fl.rotation.x = lerpf(_leg_fl.rotation.x, -0.82, 14.0 * delta)
				_leg_fr.rotation.x = lerpf(_leg_fr.rotation.x, -0.72, 14.0 * delta)
				_sword_pivot.rotation = _base_sword_rot + Vector3(-0.38, 0.48, 0.56) * ew
				_tail_pivot.rotation.y = 0.55 * ew
				_slash_arc.visible = false
			elif t < 0.60:
				var s := (t - 0.30) / 0.30
				var es := 1.0 - pow(1.0 - s, 3.0)
				_body_pivot.rotation.x = lerpf(-0.40, 0.44, es)
				_body_pivot.rotation.y = lerpf(0.44, -0.78, es)
				_body_pivot.rotation.z = sin(s * PI) * 0.24
				_head_pivot.rotation.x = lerpf(0.34, -0.36, es)
				_sword_pivot.rotation = _base_sword_rot + Vector3(lerpf(-0.38, 0.48, es), lerpf(0.48, -0.88, es), lerpf(0.56, -0.38, es))
				_tail_pivot.rotation.y = lerpf(0.55, -0.68, es)
				_slash_arc.visible = true
				_slash_arc.rotation = Vector3(0.42, lerpf(0.8, -0.95, es), 0.36)
				_slash_arc.scale = Vector3.ONE * lerpf(1.02, 1.32, es)
				if _slash_mat:
					_slash_mat.albedo_color = Color(1.0, 0.94, 0.68, (1.0 - s) * 0.88)
				if is_multiplayer_authority():
					_check_sword_hits(_weapon_damage * 1.35, 4.5, false)
			else:
				var r := (t - 0.60) / 0.40
				var er := r * r * (3.0 - 2.0 * r)
				_body_pivot.rotation.x = lerpf(0.44, 0.0, er)
				_body_pivot.rotation.y = lerpf(-0.78, 0.0, er)
				_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 12.0 * delta)
				_head_pivot.rotation.x = lerpf(-0.36, 0.0, er)
				_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot, 10.0 * delta)
				_slash_arc.visible = false
		else:
			var dir := 1.0 if _combo_step == 0 else -1.0
			var tilt_up := 0.22 if _combo_step == 1 else -0.10
			if t < 0.26:
				var w := t / 0.26
				var ease_w := w * w
				_body_pivot.rotation.y = lerpf(0.0, -0.68 * dir, ease_w)
				_body_pivot.rotation.x = lerpf(0.0, -0.18, ease_w)
				_body_pivot.rotation.z = lerpf(0.0, -0.16 * dir, ease_w)
				_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.36, 16.0 * delta)
				_head_pivot.rotation.y = lerpf(0.0, -0.68 * dir, ease_w)
				_sword_pivot.rotation = _base_sword_rot + Vector3(0.10, -0.54 * dir, 0.20 * dir) * ease_w
				_tail_pivot.rotation.y = -0.52 * dir * ease_w
				_slash_arc.visible = false
			elif t < 0.56:
				var s := (t - 0.26) / 0.30
				var ease_s := 1.0 - pow(1.0 - s, 3.0)
				_body_pivot.rotation.y = lerpf(-0.68 * dir, 1.15 * dir, ease_s)
				_body_pivot.rotation.x = lerpf(-0.18, 0.14, ease_s)
				_body_pivot.rotation.z = lerpf(-0.16 * dir, 0.22 * dir, ease_s)
				_head_pivot.rotation.y = lerpf(-0.68 * dir, 0.92 * dir, ease_s)
				_sword_pivot.rotation = _base_sword_rot + Vector3(-0.06 + tilt_up * ease_s, lerpf(-0.54 * dir, 0.98 * dir, ease_s), lerpf(0.20 * dir, -0.10 * dir, ease_s))
				_tail_pivot.rotation.y = lerpf(-0.52 * dir, 0.70 * dir, ease_s)

				_slash_arc.visible = true
				_slash_arc.rotation = Vector3(tilt_up, lerpf(-1.0 * dir, 1.0 * dir, ease_s), 0.16 * dir)
				_slash_arc.scale = Vector3.ONE * lerpf(0.92, 1.16, ease_s)
				if _slash_mat:
					_slash_mat.albedo_color = Color(0.85, 0.95, 1.0, (1.0 - s) * 0.82)
				if is_multiplayer_authority():
					_check_sword_hits(_weapon_damage, 4.1, false)
			else:
				var r := (t - 0.56) / 0.44
				var ease_r := r * r * (3.0 - 2.0 * r)
				_body_pivot.rotation.y = lerpf(1.15 * dir, 0.0, ease_r)
				_body_pivot.rotation.x = lerpf(0.14, 0.0, ease_r)
				_body_pivot.rotation.z = lerpf(0.22 * dir, 0.0, ease_r)
				_head_pivot.rotation.y = lerpf(0.92 * dir, 0.0, ease_r)
				_sword_pivot.rotation = _base_sword_rot + Vector3(-0.06, 0.98 * dir, -0.10 * dir) * (1.0 - ease_r)
				_slash_arc.visible = false

	if t >= 1.0:
		if _attack_queued and _attack_type == 0:
			_start_attack(_combo_step + 1, 0)
		else:
			_attacking = false
			_attack_timer = 0.0
			_attack_type = 0


func _setup_heal_fx() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.55, 0.25, 0.75)
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 22.0
	proc.initial_velocity_min = 1.4
	proc.initial_velocity_max = 2.8
	proc.gravity = Vector3(0.0, 0.45, 0.0)
	proc.scale_min = 0.65
	proc.scale_max = 1.35
	proc.damping_min = 0.5
	proc.damping_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.94, 0.45, 0.95))
	grad.add_point(0.55, Color(0.56, 1.0, 0.52, 0.85))
	grad.set_color(1, Color(1.0, 0.90, 0.35, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex

	var mote_mesh := BoxMesh.new()
	mote_mesh.size = Vector3(0.09, 0.14, 0.09)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.albedo_color = Color(1.0, 0.92, 0.48, 0.95)
	mote_mesh.material = mote_mat

	_heal_particles = GPUParticles3D.new()
	_heal_particles.name = "HealParticles"
	_heal_particles.position = Vector3(0.0, 0.35, 0.0)
	_heal_particles.amount = 36
	_heal_particles.lifetime = 0.85
	_heal_particles.emitting = false
	_heal_particles.process_material = proc
	_heal_particles.draw_pass_1 = mote_mesh
	_visual.add_child(_heal_particles)

	_heal_light = OmniLight3D.new()
	_heal_light.name = "HealGlowLight"
	_heal_light.position = Vector3(0.0, 0.85, 0.0)
	_heal_light.light_color = Color(1.0, 0.88, 0.38)
	_heal_light.light_energy = 0.0
	_heal_light.omni_range = 4.5
	_visual.add_child(_heal_light)


func start_heal(amount: float, duration: float = 0.78) -> void:
	var missing := maxf(max_health - (health + _pending_heal), 0.0)
	var gain := minf(amount, missing)
	if gain <= 0.01:
		return
	_pending_heal += gain
	_heal_rate = maxf(_pending_heal / maxf(duration, 0.05), 1.0)
	_heal_glow_timer = maxf(_heal_glow_timer, duration + 0.25)
	if _heal_particles:
		_heal_particles.emitting = true
	if _sfx:
		_sfx.play("heal", 0.04, -5.0)


func _update_heal_fx(delta: float) -> void:
	if _pending_heal > 0.0:
		var step := minf(_pending_heal, maxf(_heal_rate, 1.0) * delta)
		health = minf(max_health, health + step)
		_pending_heal = maxf(0.0, _pending_heal - step)
		if health >= max_health - 0.01:
			health = max_health
			_pending_heal = 0.0
	if _heal_glow_timer > 0.0:
		_heal_glow_timer = maxf(0.0, _heal_glow_timer - delta)
		var env := clampf(_heal_glow_timer / 0.45, 0.0, 1.0)
		var pulse := 0.8 + 0.2 * sin(_heal_glow_timer * 18.0)
		if _heal_light:
			_heal_light.light_energy = 2.4 * env * pulse
		if _heal_particles:
			_heal_particles.emitting = _heal_glow_timer > 0.22
	else:
		if _heal_light:
			_heal_light.light_energy = 0.0
		if _heal_particles:
			_heal_particles.emitting = false


func _animate_flask(delta: float) -> void:
	if not _drinking:
		return
	_drink_timer += delta
	var t := clampf(_drink_timer / flask_drink_duration, 0.0, 1.0)
	# Rhythmic 2-gulp head tilt with happy ear perk & tail wag while sipping the Golden Flask!
	if t < 0.72:
		var lift := sin((t / 0.72) * PI * 0.5)
		var gulp := sin(t * PI * 4.5) * 0.08 * lift
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.38 * lift + gulp, 14.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.08 * lift, 10.0 * delta)
		_tail_pivot.rotation.y = sin(_idle_time * 12.0) * 0.38
		_sword_pivot.rotation = _sword_pivot.rotation.lerp(_base_sword_rot + Vector3(-0.22, 0.0, -0.38 * lift), 12.0 * delta)
	else:
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.0, 12.0 * delta)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, 10.0 * delta)

	if not _drink_healed and t >= 0.38:
		_drink_healed = true
		start_heal(flask_heal_amount, 0.78)
		_slash_arc.visible = true
		_slash_arc.position.y = _slash_base_y - 0.15
		_slash_arc.scale = Vector3.ONE * 0.88
		if _slash_mat:
			_slash_mat.albedo_color = Color(1.0, 0.88, 0.28, 0.78)

	if _drink_healed and t < 0.96:
		var gt := (t - 0.38) / 0.58
		_slash_arc.visible = true
		_slash_arc.position.y = _slash_base_y + lerpf(-0.15, 0.85, gt)
		_slash_arc.rotation = Vector3(0.0, gt * TAU * 1.35, 0.0)
		_slash_arc.scale = Vector3.ONE * lerpf(0.88, 1.28, gt)
		if _slash_mat:
			_slash_mat.albedo_color = Color(lerpf(1.0, 0.55, gt), lerpf(0.88, 1.0, gt), lerpf(0.28, 0.45, gt), (1.0 - gt) * 0.78)

	if t >= 1.0:
		_drinking = false
		_drink_timer = 0.0
		_slash_arc.visible = false
		_slash_arc.position.y = _slash_base_y


func _check_sword_hits(damage: float = 34.0, reach: float = 4.0, full_circle: bool = false) -> void:
	var forward := -_visual.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		return
	forward = forward.normalized()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node3D):
			continue
		var enemy_node := enemy as Node3D
		var eid := enemy_node.get_instance_id()
		if _hit_enemies_this_swing.has(eid):
			continue
		var to_enemy := enemy_node.global_position - global_position
		var horiz := Vector3(to_enemy.x, 0.0, to_enemy.z)
		var dist := horiz.length()
		if dist > reach or absf(to_enemy.y) > 2.8:
			continue
		var dir_to := horiz / maxf(dist, 0.001)
		if not full_circle and dist > 1.3 and forward.dot(dir_to) < 0.12:
			continue
		_hit_enemies_this_swing[eid] = true
		if enemy_node.has_method("take_damage"):
			enemy_node.take_damage(damage, dir_to)
		var is_heavy := damage >= _weapon_damage * 1.6
		_trigger_hitstop(55 if is_heavy else 34)
		_add_screen_shake(0.22 if is_heavy else 0.11, 0.18 if is_heavy else 0.10)
		_spawn_burst(enemy_node.global_position + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.78, 0.28) if is_heavy else Color(1.0, 0.94, 0.72), 18 if is_heavy else 10, 6.8 if is_heavy else 4.8, 0.11 if is_heavy else 0.08, 0.34)
		if _sfx:
			_sfx.play("heavy_hit" if is_heavy else "hit", 0.08, -2.5 if is_heavy else -4.0)


func _process(_delta: float) -> void:
	if _hitstop_end_ms > 0 and Time.get_ticks_msec() >= _hitstop_end_ms:
		_hitstop_end_ms = 0
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	if _hitstop_end_ms > 0:
		Engine.time_scale = 1.0


func _trigger_hitstop(ms: int) -> void:
	if not is_multiplayer_authority():
		return
	Engine.time_scale = 0.08
	_hitstop_end_ms = maxi(_hitstop_end_ms, Time.get_ticks_msec() + ms)


func _add_screen_shake(strength: float, duration: float) -> void:
	if not is_multiplayer_authority():
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(duration, 0.05)
	_shake_timer = maxf(_shake_timer, duration)


func _set_fox_hit_flash(strength: float) -> void:
	for mat in _fur_mats:
		if mat:
			mat.set_shader_parameter("hit_flash", strength)


func _update_juice(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		_set_fox_hit_flash(clampf(_hit_flash_timer / 0.24, 0.0, 1.0))
	if _camera:
		if _shake_timer > 0.0:
			_shake_timer = maxf(0.0, _shake_timer - delta)
			var falloff := clampf(_shake_timer / _shake_duration, 0.0, 1.0)
			var mag := _shake_strength * falloff * falloff
			_camera.h_offset = _burst_rng.randf_range(-mag, mag)
			_camera.v_offset = _burst_rng.randf_range(-mag, mag)
		else:
			_shake_strength = 0.0
			_camera.h_offset = lerpf(_camera.h_offset, 0.0, clampf(18.0 * delta, 0.0, 1.0))
			_camera.v_offset = lerpf(_camera.v_offset, 0.0, clampf(18.0 * delta, 0.0, 1.0))
		_fov_punch = lerpf(_fov_punch, 0.0, clampf(8.5 * delta, 0.0, 1.0))
		_camera.fov = _base_fov + _fov_punch


func _spawn_burst(pos: Vector3, col: Color, count: int, speed: float, size: float, lifetime: float) -> void:
	var scene_root := get_tree().current_scene if get_tree() else null
	var host: Node = scene_root if scene_root else get_parent()
	if not host:
		return
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 85.0
	proc.initial_velocity_min = speed * 0.45
	proc.initial_velocity_max = speed
	proc.gravity = Vector3(0.0, -11.0, 0.0)
	proc.scale_min = 0.65
	proc.scale_max = 1.25
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.material = mat
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = count
	p.lifetime = lifetime
	p.process_material = proc
	p.draw_pass_1 = m
	host.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(lifetime + 0.35)
	tw.tween_callback(p.queue_free)
