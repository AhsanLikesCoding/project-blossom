extends Node

@export var default_port: int = 7777
@export var max_players: int = 8
@export var players_path: NodePath = NodePath("../Players")
@export var fox_scene: PackedScene = preload("res://scenes/fox_player.tscn")
@export var enemy_fox_scene: PackedScene = preload("res://scenes/enemy_fox.tscn")
@export var enemy_count: int = 16

const ItemCatalog = preload("res://scripts/item_catalog.gd")

const FOX_SKIN_NAMES := [
	"Red Fox",
	"Arctic Fox",
	"Golden Sun",
	"Blossom Fox",
	"Shadow Fox",
	"Moss Fox",
	"Timber Wolf",
	"Silver Direwolf",
	"Frostfang Wolf",
	"Crimson Alpha",
	"Obsidian Nightwolf",
	"Stormhowl Wolf",
]

const FOX_SKIN_SWATCHES := [
	Color(0.92, 0.43, 0.15),
	Color(0.93, 0.96, 0.99),
	Color(0.96, 0.72, 0.22),
	Color(0.97, 0.62, 0.76),
	Color(0.18, 0.19, 0.25),
	Color(0.30, 0.58, 0.32),
	Color(0.42, 0.37, 0.31),
	Color(0.68, 0.71, 0.76),
	Color(0.56, 0.74, 0.88),
	Color(0.52, 0.13, 0.16),
	Color(0.14, 0.13, 0.18),
	Color(0.28, 0.38, 0.50),
]

@onready var _players_container: Node3D = get_node(players_path)
@onready var _menu_root: Control = get_node("../LobbyUI/MenuRoot")
@onready var _main_buttons: Control = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/MainButtons")
@onready var _coop_panel: Control = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/CoopPanel")
@onready var _skins_panel: Control = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/SkinsPanel")
@onready var _controls_panel: Control = get_node_or_null("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/ControlsPanel") as Control
@onready var _controls_list: VBoxContainer = get_node_or_null("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/ControlsPanel/ControlsList") as VBoxContainer
@onready var _ip_input: LineEdit = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/CoopPanel/IPInput")
@onready var _skin_select: OptionButton = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/SkinsPanel/SkinRow/SkinSelect")
@onready var _skin_swatch: ColorRect = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/SkinsPanel/SkinRow/SkinSwatch")
@onready var _skin_current_label: Label = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/SkinsPanel/SkinCurrentLabel")
@onready var _grass_lod_select: OptionButton = get_node_or_null("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/MainButtons/GrassLodRow/GrassLodSelect") as OptionButton
@onready var _graphics_select: OptionButton = get_node_or_null("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/MainButtons/GraphicsRow/GraphicsSelect") as OptionButton
@onready var _status_label: Label = get_node("../LobbyUI/MenuRoot/Sidebar/Margin/VBox/StatusLabel")
@onready var _hud_label: Label = get_node("../LobbyUI/HudMargin/HudVBox/HudLabel")
@onready var _hp_bar_container: Control = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow") as Control
@onready var _flask_offset_row: Control = get_node_or_null("../LobbyUI/HudMargin/HudVBox/FlaskOffsetRow") as Control
@onready var _player_hp_bar: ProgressBar = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerHpRow/PlayerHpBar") as ProgressBar
@onready var _player_hp_label: Label = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerHpRow/PlayerHpLabel") as Label
@onready var _player_fp_bar: ProgressBar = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerFpRow/PlayerFpBar") as ProgressBar
@onready var _player_fp_label: Label = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerFpRow/PlayerFpLabel") as Label
@onready var _player_stamina_bar: ProgressBar = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerStaminaRow/PlayerStaminaBar") as ProgressBar
@onready var _player_stamina_label: Label = get_node_or_null("../LobbyUI/HudMargin/HudVBox/SoulsHudRow/BarsCol/PlayerStaminaRow/PlayerStaminaLabel") as Label
@onready var _player_flask_label: Label = get_node_or_null("../LobbyUI/HudMargin/HudVBox/FlaskOffsetRow/FlaskPanel/PlayerFlaskRow/PlayerFlaskLabel") as Label
@onready var _flask_icon_1: TextureRect = get_node_or_null("../LobbyUI/HudMargin/HudVBox/FlaskOffsetRow/FlaskPanel/PlayerFlaskRow/FlaskIcon1") as TextureRect
@onready var _flask_icon_2: TextureRect = get_node_or_null("../LobbyUI/HudMargin/HudVBox/FlaskOffsetRow/FlaskPanel/PlayerFlaskRow/FlaskIcon2") as TextureRect
@onready var _flask_icon_3: TextureRect = get_node_or_null("../LobbyUI/HudMargin/HudVBox/FlaskOffsetRow/FlaskPanel/PlayerFlaskRow/FlaskIcon3") as TextureRect
@onready var _death_overlay: Control = get_node_or_null("../LobbyUI/DeathOverlay") as Control
@onready var _pause_overlay: Control = get_node_or_null("../LobbyUI/PauseOverlay") as Control
@onready var _pause_main: Control = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseMain") as Control
@onready var _pause_options: Control = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseOptions") as Control
@onready var _pause_inventory: Control = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseInventory") as Control
@onready var _inv_list: VBoxContainer = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseInventory/InvScroll/InvList") as VBoxContainer
@onready var _pause_equipment: Control = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseEquipment") as Control
@onready var _equip_weapon_label: Label = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseEquipment/EquipWeaponLabel") as Label
@onready var _equip_armor_label: Label = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseEquipment/EquipArmorLabel") as Label
@onready var _equip_stats_label: Label = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseEquipment/EquipStatsLabel") as Label
@onready var _souls_box: Control = get_node_or_null("../LobbyUI/SoulsBox") as Control
@onready var _souls_label: Label = get_node_or_null("../LobbyUI/SoulsBox/SoulsLabel") as Label
@onready var _boss_hud: Control = get_node_or_null("../LobbyUI/BossHud") as Control
@onready var _boss_name_label: Label = get_node_or_null("../LobbyUI/BossHud/BossNameLabel") as Label
@onready var _boss_hp_bar: ProgressBar = get_node_or_null("../LobbyUI/BossHud/BossHpBar") as ProgressBar
@onready var _toast_label: Label = get_node_or_null("../LobbyUI/ToastLabel") as Label
@onready var _pause_grass_select: OptionButton = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseOptions/PauseGrassRow/PauseGrassSelect") as OptionButton
@onready var _pause_graphics_select: OptionButton = get_node_or_null("../LobbyUI/PauseOverlay/Center/Panel/Margin/VBox/PauseOptions/PauseGraphicsRow/PauseGraphicsSelect") as OptionButton
@onready var _loading_overlay: Control = get_node_or_null("../LobbyUI/LoadingOverlay") as Control
@onready var _loading_bar: ProgressBar = get_node_or_null("../LobbyUI/LoadingOverlay/Center/VBox/LoadingBar") as ProgressBar
@onready var _loading_label: Label = get_node_or_null("../LobbyUI/LoadingOverlay/Center/VBox/LoadingLabel") as Label
@onready var _lobby_camera: Camera3D = get_node_or_null("../LobbyCamera") as Camera3D
@onready var _menu_fox_preview: Node3D = get_node_or_null("../MenuFoxPreview") as Node3D

var _is_solo: bool = false
var _local_ip: String = "127.0.0.1"
var _selected_skin: int = 0
var _peer_skins: Dictionary = {}
var _menu_cam_time: float = 0.0
var _menu_cam_base_pos: Vector3 = Vector3.ZERO
var _menu_cam_base_target: Vector3 = Vector3.ZERO
var _in_menu: bool = true

const CONTROLS_CFG_PATH := "user://controls.cfg"
const DEFAULT_JOY_BINDS := {
	"light_attack": JOY_BUTTON_RIGHT_SHOULDER,
	"heavy_attack": 101, # Virtual ID for RT trigger
	"weapon_art": 100,   # Virtual ID for LT trigger
	"flask": JOY_BUTTON_X,
	"jump": JOY_BUTTON_A,
	"dash": JOY_BUTTON_LEFT_STICK,
	"block": JOY_BUTTON_LEFT_SHOULDER,
	"lock_on": JOY_BUTTON_RIGHT_STICK,
	"sprint": JOY_BUTTON_B,
}
const JOY_ACTION_LABELS := {
	"light_attack": "Light Attack",
	"heavy_attack": "Heavy Attack (RT)",
	"weapon_art": "Weapon Art (LT)",
	"flask": "Drink Flask",
	"jump": "Jump",
	"dash": "Fox Dash",
	"block": "Block / Parry",
	"lock_on": "Target Lock-On",
	"sprint": "Sprint",
}
var _joy_binds: Dictionary = {}
var _rebinding_action: String = ""
var _bind_buttons: Dictionary = {}
var _calm_player: AudioStreamPlayer = null
var _combat_player: AudioStreamPlayer = null
var _combat_music_blend: float = 0.0
var _combat_linger_timer: float = 0.0
var _enemy_sync_accum: float = 0.0
var _toast_timer: float = 0.0
var _displayed_hp_ratio: float = 1.0
var _prev_pending_heal: float = 0.0
var _hp_heal_popup_timer: float = 0.0
var _hp_heal_popup_amount: float = 0.0
var _hp_heal_preview: ColorRect = null
var _hp_heal_shimmer: ColorRect = null
var _hp_heal_popup: Label = null
var _bonfire_overlay: ColorRect = null
var _bonfire_title: Label = null
var _bonfire_main: VBoxContainer = null
var _bonfire_level_panel: VBoxContainer = null
var _bonfire_level_info: Label = null
var _bonfire_travel_panel: VBoxContainer = null
var _bonfire_travel_list: VBoxContainer = null
var _bonfire_btn_normal: StyleBoxFlat = null
var _bonfire_btn_hover: StyleBoxFlat = null
var _world_map_panel: ColorRect = null
var _map_standalone_mode: bool = false
var _waypoint_active: bool = false
var _waypoint_xz: Vector2 = Vector2.ZERO
var _waypoint_label: String = ""
var _waypoint_beacon: Node3D = null
var _waypoint_hud: PanelContainer = null
var _waypoint_hud_label: Label = null
var _locator_bar: PanelContainer = null
var _locator_track: Control = null
var _locator_markers: Array[Label] = []
var _skin_select_mode: String = "browse"
var _pending_join_ip: String = ""
var _skin_confirm_btn: Button = null
var _skin_heading_label: Label = null
var _current_bonfire: Node3D = null
var _damage_vignette: ColorRect = null
var _damage_vignette_alpha: float = 0.0
var _prev_player_hp: float = -1.0


func _ready() -> void:
	_local_ip = _detect_local_ip()
	_load_joy_binds()
	_build_controls_ui()
	_setup_heal_hud_fx()
	_setup_bonfire_ui()
	_setup_damage_vignette()
	_setup_waypoint_hud()
	_setup_locator_bar()
	_setup_skin_picker_ui()
	_setup_music()
	if _ip_input:
		_ip_input.text = "127.0.0.1"
	if _hud_label:
		_hud_label.visible = false
	if _hp_bar_container:
		_hp_bar_container.visible = false
	if _flask_offset_row:
		_flask_offset_row.visible = false
	if _souls_box:
		_souls_box.visible = false
	if _boss_hud:
		_boss_hud.visible = false
	if _toast_label:
		_toast_label.visible = false
	if _bonfire_overlay:
		_bonfire_overlay.visible = false
	if _world_map_panel:
		_world_map_panel.visible = false
	if _locator_bar:
		_locator_bar.visible = false
	_on_waypoint_cleared()
	_current_bonfire = null
	_reset_heal_hud_fx()
	if _death_overlay:
		_death_overlay.visible = false
	if _pause_overlay:
		_pause_overlay.visible = false
	if _loading_overlay:
		_loading_overlay.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	_setup_preview_fox()
	show_main_menu()

	if _skin_select:
		_skin_select.clear()
		for i in range(FOX_SKIN_NAMES.size()):
			_skin_select.add_item(FOX_SKIN_NAMES[i], i)
		_skin_select.selected = _selected_skin
		_skin_select.item_selected.connect(_on_skin_selected)
	_update_skin_ui()

	if _grass_lod_select:
		_grass_lod_select.clear()
		_grass_lod_select.add_item("Close", 0)
		_grass_lod_select.add_item("Far", 1)
		_grass_lod_select.add_item("Too Far", 2)
		_grass_lod_select.selected = 1
		_grass_lod_select.item_selected.connect(_on_grass_lod_selected)

	if _graphics_select:
		_graphics_select.clear()
		_graphics_select.add_item("Low", 0)
		_graphics_select.add_item("High", 1)
		_graphics_select.add_item("Very High", 2)
		_graphics_select.add_item("Ultra", 3)
		_graphics_select.add_item("Ultra High", 4)
		_graphics_select.selected = 2
		_graphics_select.item_selected.connect(_on_graphics_selected)

	if _pause_grass_select:
		_pause_grass_select.clear()
		_pause_grass_select.add_item("Close", 0)
		_pause_grass_select.add_item("Far", 1)
		_pause_grass_select.add_item("Too Far", 2)
		_pause_grass_select.selected = 1
		_pause_grass_select.item_selected.connect(_on_grass_lod_selected)

	if _pause_graphics_select:
		_pause_graphics_select.clear()
		_pause_graphics_select.add_item("Low", 0)
		_pause_graphics_select.add_item("High", 1)
		_pause_graphics_select.add_item("Very High", 2)
		_pause_graphics_select.add_item("Ultra", 3)
		_pause_graphics_select.add_item("Ultra High", 4)
		_pause_graphics_select.selected = 2
		_pause_graphics_select.item_selected.connect(_on_graphics_selected)
	_apply_graphics_preset(2)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _setup_music() -> void:
	var calm_stream := load("res://assets/audio/music_calm.wav") as AudioStreamWAV
	var combat_stream := load("res://assets/audio/music_combat.wav") as AudioStreamWAV
	if calm_stream:
		calm_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		calm_stream.loop_end = int(calm_stream.get_length() * calm_stream.mix_rate)
	if combat_stream:
		combat_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		combat_stream.loop_end = int(combat_stream.get_length() * combat_stream.mix_rate)

	_calm_player = AudioStreamPlayer.new()
	_calm_player.name = "CalmMusic"
	_calm_player.stream = calm_stream
	_calm_player.volume_db = -6.0
	add_child(_calm_player)
	if calm_stream:
		_calm_player.play()

	_combat_player = AudioStreamPlayer.new()
	_combat_player.name = "CombatMusic"
	_combat_player.stream = combat_stream
	_combat_player.volume_db = -60.0
	add_child(_combat_player)
	if combat_stream:
		_combat_player.play()


func _update_music(delta: float) -> void:
	if not _calm_player or not _combat_player:
		return
	var in_combat := false
	if not _in_menu:
		var my_id := multiplayer.get_unique_id() if _is_networked_peer() else 1
		var my_fox := _players_container.get_node_or_null(str(my_id)) as Node3D
		if my_fox:
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy.has_method("is_engaged_with") and enemy.is_engaged_with(my_fox):
					in_combat = true
					break
	if in_combat:
		_combat_linger_timer = 3.5
	elif _combat_linger_timer > 0.0:
		_combat_linger_timer = maxf(0.0, _combat_linger_timer - delta)

	var target_blend := 1.0 if (in_combat or _combat_linger_timer > 0.0) else 0.0
	_combat_music_blend = move_toward(_combat_music_blend, target_blend, delta * 0.9)
	_calm_player.volume_db = lerpf(-6.0, -56.0, _combat_music_blend)
	_combat_player.volume_db = lerpf(-56.0, -5.0, _combat_music_blend)


func _process(delta: float) -> void:
	_update_music(delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0 and _toast_label:
			_toast_label.visible = false
	if _in_menu and _lobby_camera and _lobby_camera.current:
		_menu_cam_time += delta
		var sway_x := sin(_menu_cam_time * 0.28) * 0.42
		var sway_y := sin(_menu_cam_time * 0.45) * 0.08
		var previewing_skin := _skins_panel != null and _skins_panel.visible and _menu_fox_preview != null and _menu_fox_preview.visible
		if previewing_skin:
			_menu_fox_preview.rotate_y(delta * 0.68)
			_lobby_camera.position = _menu_cam_base_pos + Vector3(0.0, 0.16, 0.0)
			_lobby_camera.look_at(_menu_cam_base_target, Vector3.UP)
		else:
			_lobby_camera.position = _menu_cam_base_pos + Vector3(sway_x, sway_y, 0.0)
			_lobby_camera.look_at(_menu_cam_base_target + Vector3(sway_x * 0.35, sway_y * 0.5, 0.0), Vector3.UP)
	elif not _in_menu and _player_hp_bar:
		var my_id := multiplayer.get_unique_id() if (multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)) else 1
		var my_fox := _players_container.get_node_or_null(str(my_id)) as Node3D
		if my_fox and "health" in my_fox and "max_health" in my_fox:
			var hp: float = float(my_fox.health)
			var mhp: float = maxf(float(my_fox.max_health), 1.0)
			var pending_heal: float = float(my_fox._pending_heal) if "_pending_heal" in my_fox else 0.0
			var heal_glow: float = float(my_fox._heal_glow_timer) if "_heal_glow_timer" in my_fox else 0.0
			var actual_ratio := clampf(hp / mhp, 0.0, 1.0)
			var target_ratio := clampf((hp + pending_heal) / mhp, 0.0, 1.0)
			if pending_heal > _prev_pending_heal + 0.5:
				_hp_heal_popup_amount = pending_heal
				_hp_heal_popup_timer = 1.25
			_prev_pending_heal = pending_heal
			if actual_ratio < _displayed_hp_ratio:
				_displayed_hp_ratio = actual_ratio
				if _prev_player_hp > hp + 0.5:
					_damage_vignette_alpha = minf(0.32, _damage_vignette_alpha + 0.28)
			else:
				var rise_speed := maxf(0.45, (actual_ratio - _displayed_hp_ratio) * 6.5)
				_displayed_hp_ratio = move_toward(_displayed_hp_ratio, actual_ratio, rise_speed * delta)
			_prev_player_hp = hp
			if _damage_vignette and _damage_vignette_alpha > 0.0:
				_damage_vignette_alpha = maxf(0.0, _damage_vignette_alpha - delta * 1.15)
				_damage_vignette.color = Color(0.86, 0.08, 0.08, _damage_vignette_alpha)
				_damage_vignette.visible = _damage_vignette_alpha > 0.005
			_player_hp_bar.value = _displayed_hp_ratio * 100.0
			var is_healing_now := pending_heal > 0.05 or heal_glow > 0.05 or target_ratio > _displayed_hp_ratio + 0.004
			_update_heal_hud_fx(delta, _displayed_hp_ratio, target_ratio, is_healing_now)
			if _player_hp_label:
				_player_hp_label.text = "  %d / %d" % [int(ceil(hp)), int(mhp)]
		if my_fox and _player_fp_bar and "fp" in my_fox and "max_fp" in my_fox:
			var fp_v: float = float(my_fox.fp)
			var mfp: float = maxf(float(my_fox.max_fp), 1.0)
			_player_fp_bar.value = clampf(fp_v / mfp, 0.0, 1.0) * 100.0
			if _player_fp_label:
				_player_fp_label.text = "  %d / %d" % [int(ceil(fp_v)), int(mfp)]
		if my_fox and _player_stamina_bar and "stamina" in my_fox and "max_stamina" in my_fox:
			var sp: float = float(my_fox.stamina)
			var msp: float = maxf(float(my_fox.max_stamina), 1.0)
			_player_stamina_bar.value = clampf(sp / msp, 0.0, 1.0) * 100.0
			if _player_stamina_label:
				_player_stamina_label.text = "  %d / %d" % [int(ceil(sp)), int(msp)]
		if my_fox and _souls_label and "souls" in my_fox:
			_souls_label.text = "✦  SOULS: %d" % int(my_fox.souls)
		if my_fox and _player_flask_label and "flasks" in my_fox and "max_flasks" in my_fox:
			var f_count: int = int(my_fox.flasks)
			var f_max: int = int(my_fox.max_flasks)
			var icons := [_flask_icon_1, _flask_icon_2, _flask_icon_3]
			for i in range(icons.size()):
				var ic: TextureRect = icons[i]
				if ic:
					ic.visible = i < f_max
					ic.modulate = Color(1, 1, 1, 1) if i < f_count else Color(0.28, 0.25, 0.22, 0.48)
			if my_fox.has_method("get_nearby_bonfire") and my_fox.get_nearby_bonfire() != null and (not my_fox.has_method("is_resting") or not my_fox.is_resting()):
				var nb: Node3D = my_fox.get_nearby_bonfire()
				if nb.has_method("is_unlocked") and not nb.is_unlocked():
					var btitle := String(nb.boss_lock_title) if "boss_lock_title" in nb else "Guardian"
					_player_flask_label.text = "Bonfire Sealed by %s" % btitle
				elif nb.has_method("is_lit") and not nb.is_lit():
					_player_flask_label.text = "Press [Y / E] to Light %s" % String(nb.display_name)
				else:
					_player_flask_label.text = "Press [Y / E] to Rest at %s" % String(nb.display_name)
			elif my_fox.has_method("get_nearby_chest") and my_fox.get_nearby_chest() != null:
				_player_flask_label.text = "Press [E / Enter / Y] to open Chest"
			elif "_riposte_timer" in my_fox and float(my_fox._riposte_timer) > 0.0:
				_player_flask_label.text = "PARRY!  PRESS ATTACK FOR CRITICAL HIT!"
			else:
				_player_flask_label.text = "%d / %d   [R / %s]   •   Block/Parry [B / Alt]" % [f_count, f_max, _joy_button_name(int(_joy_binds.get("flask", JOY_BUTTON_X)))]
		_update_boss_hud(my_fox)
		_update_waypoint_hud(my_fox, delta)
		_update_locator_bar(my_fox)
		if _is_networked_peer() and multiplayer.is_server():
			_enemy_sync_accum += delta
			if _enemy_sync_accum >= 0.06:
				_enemy_sync_accum = 0.0
				_broadcast_enemies_state()


func _setup_preview_fox() -> void:
	if _menu_fox_preview:
		_menu_fox_preview.set_process(false)
		_menu_fox_preview.set_physics_process(false)
		_menu_fox_preview.set_process_unhandled_input(false)
		var cam := _menu_fox_preview.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if cam:
			cam.current = false
		var overlay := _menu_fox_preview.get_node_or_null("CameraPivot/SpringArm3D/Camera3D/OutlineOverlay") as MeshInstance3D
		if overlay:
			overlay.visible = false
		var preview_col := _menu_fox_preview.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if preview_col:
			preview_col.disabled = true
		_menu_fox_preview.visible = false

	# Frame the main menu camera low in the animated grass looking across blossom trees, pines, and snowy peaks.
	var cam_x := 8.0
	var cam_z := 14.0
	var ground_y := 4.0
	var terrain := get_node_or_null("../Terrain")
	if terrain and terrain.has_method("_get_height"):
		ground_y = terrain._get_height(cam_x, cam_z)

	_menu_cam_base_pos = Vector3(cam_x, ground_y + 1.05, cam_z)
	_menu_cam_base_target = Vector3(cam_x - 22.0, ground_y + 4.8, cam_z - 55.0)
	if _lobby_camera:
		_lobby_camera.current = true
		_lobby_camera.position = _menu_cam_base_pos
		_lobby_camera.look_at(_menu_cam_base_target, Vector3.UP)

	if _menu_fox_preview:
		# Place the 3D fox right in the open meadow viewport beside the left menu sidebar!
		var fwd_m := (_menu_cam_base_target - _menu_cam_base_pos)
		fwd_m.y = 0.0
		fwd_m = fwd_m.normalized()
		var right_m := fwd_m.cross(Vector3.UP).normalized()
		var fox_xz := _menu_cam_base_pos + fwd_m * 3.6 + right_m * 0.85
		var fg_y: float = terrain._get_height(fox_xz.x, fox_xz.z) if (terrain and terrain.has_method("_get_height")) else ground_y
		_menu_fox_preview.position = Vector3(fox_xz.x, fg_y, fox_xz.z)
		_menu_fox_preview.look_at(Vector3(_menu_cam_base_pos.x, fg_y, _menu_cam_base_pos.z), Vector3.UP)
		if _menu_fox_preview.has_method("apply_skin"):
			_menu_fox_preview.apply_skin(_selected_skin)


func show_main_menu() -> void:
	_in_menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebinding_action = ""
	if _main_buttons:
		_main_buttons.visible = true
	if _coop_panel:
		_coop_panel.visible = false
	if _skins_panel:
		_skins_panel.visible = false
	if _controls_panel:
		_controls_panel.visible = false
	if _menu_fox_preview:
		_menu_fox_preview.visible = false
	_set_status("")
	_focus_first_in(_main_buttons)


func show_coop_menu() -> void:
	_in_menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebinding_action = ""
	if _main_buttons:
		_main_buttons.visible = false
	if _coop_panel:
		_coop_panel.visible = true
	if _skins_panel:
		_skins_panel.visible = false
	if _controls_panel:
		_controls_panel.visible = false
	if _menu_fox_preview:
		_menu_fox_preview.visible = false
	_set_status("Host IP: %s:%d" % [_local_ip, default_port])
	_focus_first_in(_coop_panel)


func show_skins_menu() -> void:
	_open_skin_picker("browse")


func open_solo_skin_select() -> void:
	_open_skin_picker("solo")


func open_host_skin_select() -> void:
	_open_skin_picker("host")


func open_join_skin_select() -> void:
	_pending_join_ip = _ip_input.text.strip_edges() if _ip_input else "127.0.0.1"
	if _pending_join_ip.is_empty():
		_pending_join_ip = "127.0.0.1"
	_open_skin_picker("join")


func _open_skin_picker(mode: String) -> void:
	_skin_select_mode = mode
	_in_menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebinding_action = ""
	if _main_buttons:
		_main_buttons.visible = false
	if _coop_panel:
		_coop_panel.visible = false
	if _skins_panel:
		_skins_panel.visible = true
	if _controls_panel:
		_controls_panel.visible = false
	if _menu_fox_preview:
		_menu_fox_preview.visible = true
		if _menu_fox_preview.has_method("apply_skin"):
			_menu_fox_preview.apply_skin(_selected_skin)
	if _skin_heading_label:
		match mode:
			"solo": _skin_heading_label.text = "CHOOSE SKIN — SOLO"
			"host": _skin_heading_label.text = "CHOOSE SKIN — HOST LAN"
			"join": _skin_heading_label.text = "CHOOSE SKIN — JOIN LAN"
			_: _skin_heading_label.text = "FOX SKINS"
	if _skin_confirm_btn:
		match mode:
			"solo":
				_skin_confirm_btn.visible = true
				_skin_confirm_btn.text = "✿  START SOLO  ✿"
			"host":
				_skin_confirm_btn.visible = true
				_skin_confirm_btn.text = "✿  HOST SERVER  ✿"
			"join":
				_skin_confirm_btn.visible = true
				_skin_confirm_btn.text = "✿  JOIN %s  ✿" % _pending_join_ip
			_:
				_skin_confirm_btn.visible = false
	match mode:
		"join": _set_status("Pick your 3D fox skin before joining %s" % _pending_join_ip)
		"host": _set_status("Pick your 3D fox skin before hosting")
		"solo": _set_status("Pick your 3D fox skin to begin your journey")
		_: _set_status("Live 3D fox skin preview")
	_focus_first_in(_skins_panel)


func _on_skin_confirm_pressed() -> void:
	match _skin_select_mode:
		"solo":
			start_solo()
		"host":
			host_game()
		"join":
			join_game(_pending_join_ip)
		_:
			show_main_menu()


func _on_skins_back_pressed() -> void:
	if _skin_select_mode == "host" or _skin_select_mode == "join":
		show_coop_menu()
	else:
		show_main_menu()


func _cycle_skin(delta_dir: int) -> void:
	var n := FOX_SKIN_NAMES.size()
	_selected_skin = (_selected_skin + delta_dir + n) % n
	if _skin_select:
		_skin_select.selected = _selected_skin
	_update_skin_ui()


func _setup_skin_picker_ui() -> void:
	if not _skins_panel:
		return
	_skin_heading_label = _skins_panel.get_node_or_null("SkinsHeading") as Label
	var skin_row := _skins_panel.get_node_or_null("SkinRow") as HBoxContainer
	if skin_row:
		var prev_b := Button.new()
		prev_b.text = "◀"
		prev_b.custom_minimum_size = Vector2(34, 32)
		prev_b.pressed.connect(_cycle_skin.bind(-1))
		skin_row.add_child(prev_b)
		skin_row.move_child(prev_b, 0)
		var next_b := Button.new()
		next_b.text = "▶"
		next_b.custom_minimum_size = Vector2(34, 32)
		next_b.pressed.connect(_cycle_skin.bind(1))
		skin_row.add_child(next_b)

	_skin_confirm_btn = Button.new()
	_skin_confirm_btn.name = "SkinConfirmButton"
	_skin_confirm_btn.text = "✿  CONFIRM & PLAY  ✿"
	_skin_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_skin_confirm_btn.visible = false
	var primary_st := StyleBoxFlat.new()
	primary_st.bg_color = Color(0.24, 0.68, 0.22, 1.0)
	primary_st.border_width_left = 2
	primary_st.border_width_top = 2
	primary_st.border_width_right = 2
	primary_st.border_width_bottom = 4
	primary_st.border_color = Color(0.12, 0.42, 0.11, 1.0)
	primary_st.corner_radius_top_left = 10
	primary_st.corner_radius_top_right = 10
	primary_st.corner_radius_bottom_left = 10
	primary_st.corner_radius_bottom_right = 10
	_skin_confirm_btn.add_theme_stylebox_override("normal", primary_st)
	_skin_confirm_btn.add_theme_stylebox_override("hover", primary_st)
	_skin_confirm_btn.add_theme_stylebox_override("focus", primary_st)
	_skin_confirm_btn.add_theme_font_size_override("font_size", 16)
	_skin_confirm_btn.add_theme_color_override("font_color", Color(1.0, 0.99, 0.93))
	_skin_confirm_btn.add_theme_color_override("font_outline_color", Color(0.08, 0.24, 0.06, 0.95))
	_skin_confirm_btn.add_theme_constant_override("outline_size", 3)
	_skin_confirm_btn.pressed.connect(_on_skin_confirm_pressed)
	_skins_panel.add_child(_skin_confirm_btn)
	var back_b := _skins_panel.get_node_or_null("SkinsBackButton")
	if back_b:
		_skins_panel.move_child(_skin_confirm_btn, back_b.get_index())


func show_controls_menu() -> void:
	_in_menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebinding_action = ""
	if _main_buttons:
		_main_buttons.visible = false
	if _coop_panel:
		_coop_panel.visible = false
	if _skins_panel:
		_skins_panel.visible = false
	if _controls_panel:
		_controls_panel.visible = true
	if _menu_fox_preview:
		_menu_fox_preview.visible = false
	_refresh_controls_ui()
	_set_status("Left Stick: Move • Right Stick: Camera")
	_focus_first_in(_controls_panel)


func _focus_first_in(container: Control) -> void:
	if not container:
		return
	call_deferred("_focus_first_deferred", container)


func _focus_first_deferred(container: Control) -> void:
	if not container or not container.visible:
		return
	for node in container.find_children("*", "Control", true, false):
		var c := node as Control
		if c and c.visible and c.focus_mode != Control.FOCUS_NONE and (c is BaseButton or c is LineEdit):
			c.grab_focus()
			return


func get_joy_bind(action_name: String, fallback: int) -> int:
	return int(_joy_binds.get(action_name, fallback))


func reset_joy_binds() -> void:
	_joy_binds = DEFAULT_JOY_BINDS.duplicate()
	_rebinding_action = ""
	_save_joy_binds()
	_refresh_controls_ui()
	_set_status("Controller binds reset to defaults")


func _load_joy_binds() -> void:
	_joy_binds = DEFAULT_JOY_BINDS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLS_CFG_PATH) == OK:
		for key in DEFAULT_JOY_BINDS.keys():
			_joy_binds[key] = int(cfg.get_value("joypad_v3", key, DEFAULT_JOY_BINDS[key]))


func _save_joy_binds() -> void:
	var cfg := ConfigFile.new()
	for key in _joy_binds.keys():
		cfg.set_value("joypad_v3", key, int(_joy_binds[key]))
	cfg.save(CONTROLS_CFG_PATH)


func _joy_button_name(btn: int) -> String:
	match btn:
		JOY_BUTTON_A: return "A / Cross"
		JOY_BUTTON_B: return "B / Circle"
		JOY_BUTTON_X: return "X / Square"
		JOY_BUTTON_Y: return "Y / Triangle"
		JOY_BUTTON_LEFT_SHOULDER: return "LB / L1"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB / R1"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_DPAD_UP: return "D-Pad Up"
		JOY_BUTTON_DPAD_DOWN: return "D-Pad Down"
		JOY_BUTTON_DPAD_LEFT: return "D-Pad Left"
		JOY_BUTTON_DPAD_RIGHT: return "D-Pad Right"
		JOY_BUTTON_START: return "Start"
		JOY_BUTTON_BACK: return "Back"
		100: return "LT / L2"
		101: return "RT / R2"
		_: return "Btn %d" % btn


func _build_controls_ui() -> void:
	if not _controls_list:
		return
	for c in _controls_list.get_children():
		c.queue_free()
	_bind_buttons.clear()
	for key in DEFAULT_JOY_BINDS.keys():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.text = String(JOY_ACTION_LABELS.get(key, key))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(118, 28)
		btn.add_theme_font_size_override("font_size", 12)
		btn.text = _joy_button_name(int(_joy_binds.get(key, DEFAULT_JOY_BINDS[key])))
		btn.pressed.connect(_start_rebind.bind(key))
		row.add_child(btn)
		_bind_buttons[key] = btn
		_controls_list.add_child(row)


func _refresh_controls_ui() -> void:
	for key in _bind_buttons.keys():
		var btn := _bind_buttons[key] as Button
		if btn:
			btn.text = "Press..." if _rebinding_action == key else _joy_button_name(int(_joy_binds.get(key, DEFAULT_JOY_BINDS[key])))


func _start_rebind(action_name: String) -> void:
	_rebinding_action = action_name
	_refresh_controls_ui()
	_set_status("Press a controller button for %s" % String(JOY_ACTION_LABELS.get(action_name, action_name)))


func _unhandled_input(event: InputEvent) -> void:
	# Toggle World Map anytime while playing with M or Xbox Back/Select button!
	if not _in_menu and not (_death_overlay and _death_overlay.visible) and not (_loading_overlay and _loading_overlay.visible) and not (_pause_overlay and _pause_overlay.visible):
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK):
			if _world_map_panel and _world_map_panel.visible:
				_close_world_map_to_bonfire()
			else:
				open_world_map_standalone()
			get_viewport().set_input_as_handled()
			return

	# Toggle Pause Menu with Esc or Xbox Menu (three lines / Start) while in game.
	if not _in_menu and not (_death_overlay and _death_overlay.visible) and not (_loading_overlay and _loading_overlay.visible):
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
			if _world_map_panel and _world_map_panel.visible:
				_close_world_map_to_bonfire()
			elif _bonfire_overlay and _bonfire_overlay.visible:
				close_bonfire_menu()
			elif _pause_overlay and _pause_overlay.visible:
				resume_game()
			else:
				open_pause_menu()
			get_viewport().set_input_as_handled()
			return

	if _rebinding_action != "" and event is InputEventJoypadButton and event.pressed:
		_joy_binds[_rebinding_action] = event.button_index
		var done_name := String(JOY_ACTION_LABELS.get(_rebinding_action, _rebinding_action))
		_rebinding_action = ""
		_save_joy_binds()
		_refresh_controls_ui()
		_set_status("%s bound to %s" % [done_name, _joy_button_name(event.button_index)])
		get_viewport().set_input_as_handled()
		return

	# Full D-Pad + A/B navigation across Main Menu, Pause Menu, Bonfire Menu, sub-panels, and YOU DIED screen.
	var death_open := _death_overlay != null and _death_overlay.visible
	var pause_open := _pause_overlay != null and _pause_overlay.visible
	var map_open := _world_map_panel != null and _world_map_panel.visible
	var bonfire_open := (_bonfire_overlay != null and _bonfire_overlay.visible) or map_open
	if not _in_menu and not death_open and not pause_open and not bonfire_open:
		return
	if not (event is InputEventJoypadButton and event.pressed):
		return

	var focused := get_viewport().gui_get_focus_owner()
	# If an OptionButton popup is currently open, let D-Pad Up/Down cycle items and A confirm.
	if focused is OptionButton:
		var ob_pop := (focused as OptionButton).get_popup()
		if ob_pop and ob_pop.visible:
			if event.button_index == JOY_BUTTON_DPAD_DOWN:
				var next_i := (ob_pop.get_focused_item() + 1) % maxi(ob_pop.item_count, 1)
				ob_pop.set_focused_item(next_i)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == JOY_BUTTON_DPAD_UP:
				var prev_i := (ob_pop.get_focused_item() - 1 + ob_pop.item_count) % maxi(ob_pop.item_count, 1)
				ob_pop.set_focused_item(prev_i)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == JOY_BUTTON_A:
				var chosen := ob_pop.get_focused_item()
				if chosen >= 0:
					(focused as OptionButton).selected = chosen
					(focused as OptionButton).item_selected.emit(chosen)
				ob_pop.hide()
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == JOY_BUTTON_B:
				ob_pop.hide()
				get_viewport().set_input_as_handled()
				return

	match event.button_index:
		JOY_BUTTON_DPAD_DOWN:
			_move_menu_focus(1)
			get_viewport().set_input_as_handled()
		JOY_BUTTON_DPAD_UP:
			_move_menu_focus(-1)
			get_viewport().set_input_as_handled()
		JOY_BUTTON_DPAD_RIGHT:
			if focused is OptionButton:
				var ob := focused as OptionButton
				if ob.item_count > 0:
					var next := (ob.selected + 1) % ob.item_count
					ob.selected = next
					ob.item_selected.emit(next)
				get_viewport().set_input_as_handled()
			elif death_open:
				_move_menu_focus(1)
				get_viewport().set_input_as_handled()
		JOY_BUTTON_DPAD_LEFT:
			if focused is OptionButton:
				var ob := focused as OptionButton
				if ob.item_count > 0:
					var prev := (ob.selected - 1 + ob.item_count) % ob.item_count
					ob.selected = prev
					ob.item_selected.emit(prev)
				get_viewport().set_input_as_handled()
			elif death_open:
				_move_menu_focus(-1)
				get_viewport().set_input_as_handled()
		JOY_BUTTON_A:
			if focused is OptionButton:
				var ob_a := focused as OptionButton
				ob_a.show_popup()
				var pop := ob_a.get_popup()
				if pop and ob_a.selected >= 0:
					pop.set_focused_item(ob_a.selected)
				get_viewport().set_input_as_handled()
			elif focused is BaseButton:
				(focused as BaseButton).pressed.emit()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_B:
			if map_open:
				_close_world_map_to_bonfire()
				get_viewport().set_input_as_handled()
			elif bonfire_open:
				if (_bonfire_level_panel and _bonfire_level_panel.visible) or (_bonfire_travel_panel and _bonfire_travel_panel.visible):
					show_bonfire_main()
				else:
					close_bonfire_menu()
				get_viewport().set_input_as_handled()
			elif pause_open:
				if (_pause_options and _pause_options.visible) or (_pause_inventory and _pause_inventory.visible) or (_pause_equipment and _pause_equipment.visible):
					show_pause_main()
				else:
					resume_game()
				get_viewport().set_input_as_handled()
			elif _in_menu and _main_buttons and not _main_buttons.visible:
				if _skins_panel and _skins_panel.visible:
					_on_skins_back_pressed()
				else:
					show_main_menu()
				get_viewport().set_input_as_handled()


func open_pause_menu() -> void:
	if not _pause_overlay:
		return
	var fox := _get_local_fox()
	if fox and fox.has_method("cancel_mouse_orbit"):
		fox.cancel_mouse_orbit()
	_pause_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _is_solo:
		get_tree().paused = true
	show_pause_main()


func resume_game() -> void:
	if _pause_overlay:
		_pause_overlay.visible = false
	get_tree().paused = false


func show_pause_main() -> void:
	if _pause_main:
		_pause_main.visible = true
	if _pause_options:
		_pause_options.visible = false
	if _pause_inventory:
		_pause_inventory.visible = false
	if _pause_equipment:
		_pause_equipment.visible = false
	_focus_first_in(_pause_main)


func show_pause_options() -> void:
	if _pause_main:
		_pause_main.visible = false
	if _pause_options:
		_pause_options.visible = true
	if _pause_inventory:
		_pause_inventory.visible = false
	if _pause_equipment:
		_pause_equipment.visible = false
	_focus_first_in(_pause_options)


func show_pause_inventory() -> void:
	if _pause_main:
		_pause_main.visible = false
	if _pause_options:
		_pause_options.visible = false
	if _pause_equipment:
		_pause_equipment.visible = false
	if _pause_inventory:
		_pause_inventory.visible = true
	_rebuild_inventory_ui()
	_focus_first_in(_pause_inventory)


func show_pause_equipment() -> void:
	if _pause_main:
		_pause_main.visible = false
	if _pause_options:
		_pause_options.visible = false
	if _pause_inventory:
		_pause_inventory.visible = false
	if _pause_equipment:
		_pause_equipment.visible = true
	_refresh_equipment_ui()
	_focus_first_in(_pause_equipment)


func _get_local_fox() -> Node3D:
	var my_id := multiplayer.get_unique_id() if _is_networked_peer() else 1
	return _players_container.get_node_or_null(str(my_id)) as Node3D


func _rebuild_inventory_ui() -> void:
	if not _inv_list:
		return
	for c in _inv_list.get_children():
		c.queue_free()
	var fox := _get_local_fox()
	if not fox or not ("inventory" in fox):
		return
	var inv: Array = fox.inventory
	if inv.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Your pouch is empty. Open chests or defeat foes!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
		_inv_list.add_child(empty_lbl)
		return

	var eq_w := String(fox.equipped_weapon) if "equipped_weapon" in fox else ""
	var eq_a := String(fox.equipped_armor) if "equipped_armor" in fox else ""
	for i in range(inv.size()):
		var item_id := String(inv[i])
		var item: Dictionary = ItemCatalog.get_item(item_id)
		if item.is_empty():
			continue
		var card := PanelContainer.new()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		card.add_child(v)

		var title := Label.new()
		var item_type := String(item.get("type", ""))
		var equipped_mark := ""
		if item_type == "weapon" and item_id == eq_w:
			equipped_mark = "  [EQUIPPED]"
		elif item_type == "armor" and item_id == eq_a:
			equipped_mark = "  [EQUIPPED]"
		title.text = "%s (%s)%s" % [String(item.get("name", item_id)), item_type.capitalize(), equipped_mark]
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.54) if not equipped_mark.is_empty() else Color(0.96, 0.93, 0.85))
		v.add_child(title)

		var desc := Label.new()
		desc.text = String(item.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.82, 0.80, 0.74))
		v.add_child(desc)

		var btn := Button.new()
		btn.text = "USE" if item_type == "consumable" else ("EQUIPPED" if not equipped_mark.is_empty() else "EQUIP")
		btn.disabled = (item_type != "consumable" and not equipped_mark.is_empty())
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(_on_inventory_item_pressed.bind(i))
		v.add_child(btn)
		_inv_list.add_child(card)


func _on_inventory_item_pressed(idx: int) -> void:
	var fox := _get_local_fox()
	if not fox or not fox.has_method("equip_or_use_item"):
		return
	var msg := String(fox.equip_or_use_item(idx))
	if not msg.is_empty():
		_show_toast(msg)
	_rebuild_inventory_ui()
	_refresh_equipment_ui()


func _refresh_equipment_ui() -> void:
	var fox := _get_local_fox()
	if not fox:
		return
	var w_item: Dictionary = ItemCatalog.get_item(String(fox.equipped_weapon)) if "equipped_weapon" in fox else {}
	var a_item: Dictionary = ItemCatalog.get_item(String(fox.equipped_armor)) if "equipped_armor" in fox else {}
	if _equip_weapon_label:
		_equip_weapon_label.text = "Weapon: %s\n  DMG: %d  •  %s" % [
			String(w_item.get("name", "None")),
			int(w_item.get("damage", 34)),
			String(w_item.get("desc", ""))
		]
	if _equip_armor_label:
		_equip_armor_label.text = "Armor: %s\n  +%d HP  •  %d%% DEF  •  %s" % [
			String(a_item.get("name", "None")),
			int(a_item.get("bonus_hp", 0)),
			int(round(float(a_item.get("defense", 0.0)) * 100.0)),
			String(a_item.get("desc", ""))
		]
	if _equip_stats_label:
		var def_pct := int(round(float(fox._armor_defense) * 100.0)) if "_armor_defense" in fox else 0
		var dmg := int(fox._weapon_damage) if "_weapon_damage" in fox else 34
		var mhp := int(fox.max_health) if "max_health" in fox else 100
		var s := int(fox.souls) if "souls" in fox else 0
		_equip_stats_label.text = "Total Attack: %d   •   Max HP: %d\nDamage Reduction: %d%%   •   Souls: %d" % [dmg, mhp, def_pct, s]


func _setup_waypoint_hud() -> void:
	var ui_root := get_node_or_null("../LobbyUI")
	if not ui_root:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.07, 0.88)
	style.border_width_left = 2
	style.border_width_top = 1
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.42, 0.88, 0.96, 0.85)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	_waypoint_hud = PanelContainer.new()
	_waypoint_hud.name = "WaypointHud"
	_waypoint_hud.anchors_preset = Control.PRESET_CENTER_TOP
	_waypoint_hud.anchor_left = 0.5
	_waypoint_hud.anchor_right = 0.5
	_waypoint_hud.offset_left = -165.0
	_waypoint_hud.offset_right = 165.0
	_waypoint_hud.offset_top = 56.0
	_waypoint_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waypoint_hud.add_theme_stylebox_override("panel", style)
	_waypoint_hud.visible = false
	ui_root.add_child(_waypoint_hud)

	_waypoint_hud_label = Label.new()
	_waypoint_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waypoint_hud_label.add_theme_font_size_override("font_size", 13)
	_waypoint_hud_label.add_theme_color_override("font_color", Color(0.72, 0.98, 1.0))
	_waypoint_hud_label.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08, 0.95))
	_waypoint_hud_label.add_theme_constant_override("outline_size", 3)
	_waypoint_hud.add_child(_waypoint_hud_label)


func _on_waypoint_set(wxz: Vector2, label: String) -> void:
	_waypoint_active = true
	_waypoint_xz = wxz
	_waypoint_label = label
	_spawn_waypoint_beacon(wxz)
	_show_toast("Destination set: %s  (Follow the cyan light beam!)" % label, 3.2)


func _on_waypoint_cleared() -> void:
	_waypoint_active = false
	_waypoint_label = ""
	if _waypoint_beacon and is_instance_valid(_waypoint_beacon):
		_waypoint_beacon.queue_free()
		_waypoint_beacon = null
	if _waypoint_hud:
		_waypoint_hud.visible = false


func _spawn_waypoint_beacon(wxz: Vector2) -> void:
	if _waypoint_beacon and is_instance_valid(_waypoint_beacon):
		_waypoint_beacon.queue_free()
		_waypoint_beacon = null
	var root_parent := get_parent()
	if not root_parent:
		return
	var terrain := get_node_or_null("../Terrain")
	var gy: float = terrain._get_height(wxz.x, wxz.y) if (terrain and terrain.has_method("_get_height")) else 4.0

	_waypoint_beacon = Node3D.new()
	_waypoint_beacon.name = "WaypointBeacon"

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.32, 0.94, 1.0, 0.28)
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.22
	beam_mesh.bottom_radius = 0.48
	beam_mesh.height = 75.0
	beam_mesh.radial_segments = 12
	var beam := MeshInstance3D.new()
	beam.mesh = beam_mesh
	beam.position = Vector3(0.0, 37.5, 0.0)
	beam.material_override = beam_mat
	_waypoint_beacon.add_child(beam)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.76, 1.0, 1.0, 0.85)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.9
	ring_mesh.outer_radius = 1.25
	ring_mesh.rings = 18
	ring_mesh.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.name = "BeaconRing"
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, 1.8, 0.0)
	ring.material_override = ring_mat
	_waypoint_beacon.add_child(ring)

	root_parent.add_child(_waypoint_beacon)
	_waypoint_beacon.global_position = Vector3(wxz.x, gy, wxz.y)


func _update_waypoint_hud(my_fox: Node3D, delta: float) -> void:
	if not _waypoint_active or not my_fox:
		if _waypoint_hud:
			_waypoint_hud.visible = false
		return
	var p_xz := Vector2(my_fox.global_position.x, my_fox.global_position.z)
	var dist := p_xz.distance_to(_waypoint_xz)
	if dist <= 6.5:
		var arrived_name := _waypoint_label
		_on_waypoint_cleared()
		_show_toast("Arrived at %s!" % arrived_name, 3.0)
		return
	if _waypoint_beacon and is_instance_valid(_waypoint_beacon):
		var ring := _waypoint_beacon.get_node_or_null("BeaconRing") as Node3D
		if ring:
			ring.rotation.y += delta * 2.0
			ring.position.y = 1.8 + sin(Time.get_ticks_msec() * 0.004) * 0.45
	if _waypoint_hud and _waypoint_hud_label:
		_waypoint_hud.visible = true
		var dir_w := (_waypoint_xz - p_xz).normalized()
		var cam := get_viewport().get_camera_3d()
		var arrow := "↑"
		if cam:
			var fwd := Vector2(-cam.global_transform.basis.z.x, -cam.global_transform.basis.z.z).normalized()
			var rgt := Vector2(cam.global_transform.basis.x.x, cam.global_transform.basis.x.z).normalized()
			var ang := atan2(dir_w.dot(rgt), dir_w.dot(fwd))
			var oct := int(round(ang / (PI * 0.25)))
			var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
			arrow = arrows[(oct % 8 + 8) % 8]
		_waypoint_hud_label.text = "◈ %s   %s  %dm   [M: Map]" % [_waypoint_label, arrow, int(round(dist))]


func _setup_locator_bar() -> void:
	var ui_root := get_node_or_null("../LobbyUI")
	if not ui_root:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.84)
	style.border_width_left = 2
	style.border_width_top = 1
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.68, 0.62, 0.48, 0.88)
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	_locator_bar = PanelContainer.new()
	_locator_bar.name = "LocatorBar"
	_locator_bar.anchors_preset = Control.PRESET_CENTER_TOP
	_locator_bar.anchor_left = 0.5
	_locator_bar.anchor_right = 0.5
	_locator_bar.offset_left = -220.0
	_locator_bar.offset_right = 220.0
	_locator_bar.offset_top = 12.0
	_locator_bar.offset_bottom = 48.0
	_locator_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locator_bar.add_theme_stylebox_override("panel", style)
	_locator_bar.visible = false
	ui_root.add_child(_locator_bar)

	_locator_track = Control.new()
	_locator_track.custom_minimum_size = Vector2(436, 32)
	_locator_track.clip_contents = true
	_locator_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locator_bar.add_child(_locator_track)

	# Subtle center tick line
	var tick := ColorRect.new()
	tick.size = Vector2(2, 8)
	tick.position = Vector2(217, 0)
	tick.color = Color(0.98, 0.88, 0.56, 0.85)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locator_track.add_child(tick)


func _clear_locator_markers() -> void:
	for lbl in _locator_markers:
		if lbl and is_instance_valid(lbl):
			lbl.queue_free()
	_locator_markers.clear()


func _add_locator_marker(text: String, rel_angle: float, col: Color, fsize: int = 11, y_off: float = 8.0) -> void:
	if not _locator_track:
		return
	var half_fov := deg_to_rad(82.0)
	if absf(rel_angle) > half_fov:
		return
	var u := 0.5 + (rel_angle / half_fov) * 0.48
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = Vector2(u * 436.0 - float(text.length()) * 3.2, y_off)
	_locator_track.add_child(lbl)
	_locator_markers.append(lbl)


func _update_locator_bar(my_fox: Node3D) -> void:
	if not _locator_bar or not _locator_track:
		return
	if _in_menu or not my_fox or (_death_overlay and _death_overlay.visible) or (_loading_overlay and _loading_overlay.visible):
		_locator_bar.visible = false
		return
	_locator_bar.visible = true
	_clear_locator_markers()

	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var fwd := Vector2(-cam.global_transform.basis.z.x, -cam.global_transform.basis.z.z).normalized()
	var rgt := Vector2(cam.global_transform.basis.x.x, cam.global_transform.basis.x.z).normalized()
	var my_xz := Vector2(my_fox.global_position.x, my_fox.global_position.z)

	# 1. Cardinal compass labels
	for c_pair in [
		["N", Vector2(0.0, -1.0)],
		["NE", Vector2(0.707, -0.707)],
		["E", Vector2(1.0, 0.0)],
		["SE", Vector2(0.707, 0.707)],
		["S", Vector2(0.0, 1.0)],
		["SW", Vector2(-0.707, 0.707)],
		["W", Vector2(-1.0, 0.0)],
		["NW", Vector2(-0.707, -0.707)],
	]:
		var d: Vector2 = c_pair[1]
		var ang := atan2(d.dot(rgt), d.dot(fwd))
		var is_major: bool = String(c_pair[0]).length() == 1
		_add_locator_marker(String(c_pair[0]), ang, Color(0.96, 0.90, 0.68, 0.90 if is_major else 0.55), 11 if is_major else 9, 1.0 if is_major else 3.0)

	# 2. Remote multiplayer players (shows skin color + live distance!)
	for child in _players_container.get_children():
		if child == my_fox or not (child is Node3D):
			continue
		var pid := int(String(child.name))
		var skin_id := clampi(int(_peer_skins.get(pid, 0)), 0, FOX_SKIN_NAMES.size() - 1)
		var other_xz := Vector2((child as Node3D).global_position.x, (child as Node3D).global_position.z)
		var delta_xz := other_xz - my_xz
		var dist := int(round(delta_xz.length()))
		if dist > 0:
			var ang := atan2(delta_xz.dot(rgt), delta_xz.dot(fwd))
			var short_name := String(FOX_SKIN_NAMES[skin_id]).split(" ")[0]
			_add_locator_marker("● %s %dm" % [short_name, dist], ang, FOX_SKIN_SWATCHES[skin_id].lightened(0.25), 10, 16.0)

	# 3. Nearby bonfires (gold if lit, soft grey if unlit)
	for bf in get_tree().get_nodes_in_group("bonfires"):
		if not (bf is Node3D):
			continue
		var b_xz := Vector2((bf as Node3D).global_position.x, (bf as Node3D).global_position.z)
		var delta_b := b_xz - my_xz
		var dist_b := delta_b.length()
		if dist_b > 5.0 and dist_b < 160.0:
			var ang_b := atan2(delta_b.dot(rgt), delta_b.dot(fwd))
			var is_lit: bool = bf.has_method("is_lit") and bf.is_lit()
			_add_locator_marker("✦", ang_b, Color(1.0, 0.78, 0.24) if is_lit else Color(0.75, 0.74, 0.70, 0.65), 11, 15.0)

	# 4. Royal Castle landmark beacon
	var castle_d := Vector2(0.0, -95.0) - my_xz
	if castle_d.length() > 18.0 and castle_d.length() < 260.0:
		var ang_c := atan2(castle_d.dot(rgt), castle_d.dot(fwd))
		_add_locator_marker("■", ang_c, Color(0.98, 0.84, 0.42, 0.82), 10, 16.0)

	# 5. Active waypoint marker
	if _waypoint_active:
		var wp_d := _waypoint_xz - my_xz
		if wp_d.length() > 4.0:
			var ang_w := atan2(wp_d.dot(rgt), wp_d.dot(fwd))
			_add_locator_marker("◈", ang_w, Color(0.38, 0.98, 1.0), 13, 14.0)


func _setup_damage_vignette() -> void:
	var ui_root := get_node_or_null("../LobbyUI")
	if not ui_root:
		return
	_damage_vignette = ColorRect.new()
	_damage_vignette.name = "DamageFlash"
	_damage_vignette.anchors_preset = Control.PRESET_FULL_RECT
	_damage_vignette.anchor_right = 1.0
	_damage_vignette.anchor_bottom = 1.0
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_vignette.color = Color(0.86, 0.08, 0.08, 0.0)
	_damage_vignette.visible = false
	ui_root.add_child(_damage_vignette)


func _setup_heal_hud_fx() -> void:
	if not _player_hp_bar:
		return
	_hp_heal_preview = ColorRect.new()
	_hp_heal_preview.name = "HealPreview"
	_hp_heal_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_heal_preview.color = Color(1.0, 0.88, 0.34, 0.62)
	_hp_heal_preview.visible = false
	_player_hp_bar.add_child(_hp_heal_preview)

	_hp_heal_shimmer = ColorRect.new()
	_hp_heal_shimmer.name = "HealShimmer"
	_hp_heal_shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_heal_shimmer.color = Color(0.75, 1.0, 0.56, 0.0)
	_hp_heal_shimmer.visible = false
	_player_hp_bar.add_child(_hp_heal_shimmer)

	var hp_row := _player_hp_bar.get_parent()
	if hp_row:
		_hp_heal_popup = Label.new()
		_hp_heal_popup.name = "HealPopup"
		_hp_heal_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_heal_popup.add_theme_font_size_override("font_size", 12)
		_hp_heal_popup.add_theme_color_override("font_color", Color(0.68, 1.0, 0.50, 1.0))
		_hp_heal_popup.add_theme_color_override("font_outline_color", Color(0.06, 0.14, 0.04, 0.95))
		_hp_heal_popup.add_theme_constant_override("outline_size", 3)
		_hp_heal_popup.visible = false
		hp_row.add_child(_hp_heal_popup)


func _update_heal_hud_fx(delta: float, disp_ratio: float, target_ratio: float, healing: bool) -> void:
	if not _player_hp_bar:
		return
	var bw := _player_hp_bar.size.x
	var bh := _player_hp_bar.size.y
	if _hp_heal_preview:
		if target_ratio > disp_ratio + 0.004 and bw > 1.0:
			var x0 := disp_ratio * bw
			var x1 := target_ratio * bw
			var pulse := 0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.018)
			_hp_heal_preview.position = Vector2(x0, 1.0)
			_hp_heal_preview.size = Vector2(maxf(x1 - x0, 2.0), maxf(bh - 2.0, 2.0))
			_hp_heal_preview.color = Color(1.0, 0.88, 0.34, pulse)
			_hp_heal_preview.visible = true
		else:
			_hp_heal_preview.visible = false

	if _hp_heal_shimmer:
		if healing and bw > 1.0:
			var sweep := fmod(Time.get_ticks_msec() * 0.0022, 1.0)
			var fill_w := maxf(disp_ratio * bw, 1.0)
			var sw := 32.0
			var sx := lerpf(-sw, fill_w, sweep)
			var clamped_x := clampf(sx, 0.0, fill_w)
			var clamped_end := clampf(sx + sw, 0.0, fill_w)
			_hp_heal_shimmer.position = Vector2(clamped_x, 1.0)
			_hp_heal_shimmer.size = Vector2(maxf(clamped_end - clamped_x, 0.0), maxf(bh - 2.0, 2.0))
			_hp_heal_shimmer.color = Color(1.0, 0.96, 0.62, 0.42)
			_hp_heal_shimmer.visible = clamped_end > clamped_x
		else:
			_hp_heal_shimmer.visible = false

	if healing:
		var glow_pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.016)
		_player_hp_bar.self_modulate = Color(1.0 + 0.24 * glow_pulse, 1.0 + 0.22 * glow_pulse, 0.86)
		if _player_hp_label:
			_player_hp_label.modulate = Color(0.82, 1.0, 0.58)
	else:
		_player_hp_bar.self_modulate = _player_hp_bar.self_modulate.lerp(Color.WHITE, clampf(8.0 * delta, 0.0, 1.0))
		if _player_hp_label:
			_player_hp_label.modulate = _player_hp_label.modulate.lerp(Color.WHITE, clampf(8.0 * delta, 0.0, 1.0))

	if _hp_heal_popup:
		if _hp_heal_popup_timer > 0.0:
			_hp_heal_popup_timer = maxf(0.0, _hp_heal_popup_timer - delta)
			var alpha := clampf(_hp_heal_popup_timer / 0.55, 0.0, 1.0)
			_hp_heal_popup.text = "  +%d" % int(round(_hp_heal_popup_amount))
			_hp_heal_popup.modulate = Color(1.0, 1.0, 1.0, alpha)
			_hp_heal_popup.visible = true
		else:
			_hp_heal_popup.visible = false


func _reset_heal_hud_fx() -> void:
	_displayed_hp_ratio = 1.0
	_prev_pending_heal = 0.0
	_hp_heal_popup_timer = 0.0
	if _hp_heal_preview:
		_hp_heal_preview.visible = false
	if _hp_heal_shimmer:
		_hp_heal_shimmer.visible = false
	if _hp_heal_popup:
		_hp_heal_popup.visible = false
	if _player_hp_bar:
		_player_hp_bar.self_modulate = Color.WHITE
	if _player_hp_label:
		_player_hp_label.modulate = Color.WHITE


func _style_bonfire_btn(btn: Button) -> void:
	if not btn or not _bonfire_btn_normal or not _bonfire_btn_hover:
		return
	btn.add_theme_stylebox_override("normal", _bonfire_btn_normal)
	btn.add_theme_stylebox_override("hover", _bonfire_btn_hover)
	btn.add_theme_stylebox_override("focus", _bonfire_btn_hover)
	btn.add_theme_stylebox_override("pressed", _bonfire_btn_hover)
	btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.68))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.68))
	btn.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 0.95))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", 14)


func _setup_bonfire_ui() -> void:
	var ui_root := get_node_or_null("../LobbyUI")
	if not ui_root:
		return
	# Exact same dark-charcoal & aged-brass Souls styling as the top-left HP/FP/Stamina HUD
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.09, 0.07, 0.06, 0.91)
	bg_style.border_width_left = 2
	bg_style.border_width_top = 2
	bg_style.border_width_right = 2
	bg_style.border_width_bottom = 2
	bg_style.border_color = Color(0.68, 0.62, 0.48, 0.94)
	bg_style.corner_radius_top_left = 2
	bg_style.corner_radius_top_right = 2
	bg_style.corner_radius_bottom_left = 2
	bg_style.corner_radius_bottom_right = 2

	_bonfire_btn_normal = StyleBoxFlat.new()
	_bonfire_btn_normal.bg_color = Color(0.14, 0.11, 0.09, 0.92)
	_bonfire_btn_normal.border_width_left = 2
	_bonfire_btn_normal.border_width_top = 1
	_bonfire_btn_normal.border_width_right = 1
	_bonfire_btn_normal.border_width_bottom = 1
	_bonfire_btn_normal.border_color = Color(0.56, 0.50, 0.38, 0.85)
	_bonfire_btn_normal.content_margin_left = 12.0
	_bonfire_btn_normal.content_margin_right = 12.0
	_bonfire_btn_normal.content_margin_top = 7.0
	_bonfire_btn_normal.content_margin_bottom = 7.0

	_bonfire_btn_hover = StyleBoxFlat.new()
	_bonfire_btn_hover.bg_color = Color(0.28, 0.21, 0.14, 0.96)
	_bonfire_btn_hover.border_width_left = 3
	_bonfire_btn_hover.border_width_top = 1
	_bonfire_btn_hover.border_width_right = 2
	_bonfire_btn_hover.border_width_bottom = 1
	_bonfire_btn_hover.border_color = Color(0.92, 0.80, 0.48, 0.98)
	_bonfire_btn_hover.content_margin_left = 12.0
	_bonfire_btn_hover.content_margin_right = 12.0
	_bonfire_btn_hover.content_margin_top = 7.0
	_bonfire_btn_hover.content_margin_bottom = 7.0

	_bonfire_overlay = ColorRect.new()
	_bonfire_overlay.name = "BonfireOverlay"
	_bonfire_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_bonfire_overlay.anchors_preset = Control.PRESET_FULL_RECT
	_bonfire_overlay.anchor_right = 1.0
	_bonfire_overlay.anchor_bottom = 1.0
	_bonfire_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_bonfire_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bonfire_overlay.visible = false
	ui_root.add_child(_bonfire_overlay)

	# Anchor top-left right under the HP/FP/Stamina/Flask HUD so bars stay visible while resting/leveling!
	var panel := PanelContainer.new()
	panel.name = "BonfirePanel"
	panel.anchors_preset = Control.PRESET_TOP_LEFT
	panel.position = Vector2(16.0, 158.0)
	panel.custom_minimum_size = Vector2(360, 0)
	panel.add_theme_stylebox_override("panel", bg_style)
	_bonfire_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_bonfire_title = Label.new()
	_bonfire_title.text = "BONFIRE"
	_bonfire_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bonfire_title.add_theme_font_size_override("font_size", 18)
	_bonfire_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_bonfire_title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	_bonfire_title.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_bonfire_title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color(0.68, 0.62, 0.48, 0.65)
	vbox.add_child(divider)

	# Main Bonfire Menu
	_bonfire_main = VBoxContainer.new()
	_bonfire_main.add_theme_constant_override("separation", 6)
	vbox.add_child(_bonfire_main)

	var btn_lvl := Button.new()
	btn_lvl.text = "LEVEL UP"
	btn_lvl.custom_minimum_size = Vector2(0, 34)
	btn_lvl.pressed.connect(show_bonfire_level_up)
	_style_bonfire_btn(btn_lvl)
	_bonfire_main.add_child(btn_lvl)

	var btn_travel := Button.new()
	btn_travel.text = "TRAVEL"
	btn_travel.custom_minimum_size = Vector2(0, 34)
	btn_travel.pressed.connect(show_bonfire_travel)
	_style_bonfire_btn(btn_travel)
	_bonfire_main.add_child(btn_travel)

	var btn_rest := Button.new()
	btn_rest.text = "RESTORE VITALITY & FLASKS"
	btn_rest.custom_minimum_size = Vector2(0, 34)
	btn_rest.pressed.connect(_on_bonfire_restore)
	_style_bonfire_btn(btn_rest)
	_bonfire_main.add_child(btn_rest)

	var btn_leave := Button.new()
	btn_leave.text = "LEAVE BONFIRE"
	btn_leave.custom_minimum_size = Vector2(0, 34)
	btn_leave.pressed.connect(close_bonfire_menu)
	_style_bonfire_btn(btn_leave)
	_bonfire_main.add_child(btn_leave)

	# Level Up Sub-panel
	_bonfire_level_panel = VBoxContainer.new()
	_bonfire_level_panel.visible = false
	_bonfire_level_panel.add_theme_constant_override("separation", 6)
	vbox.add_child(_bonfire_level_panel)

	_bonfire_level_info = Label.new()
	_bonfire_level_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bonfire_level_info.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	_bonfire_level_info.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.92))
	_bonfire_level_info.add_theme_constant_override("outline_size", 3)
	_bonfire_level_info.add_theme_font_size_override("font_size", 13)
	_bonfire_level_panel.add_child(_bonfire_level_info)

	for pair in [
		["vigor", "VIGOR  (+15 Max HP)"],
		["mind", "MIND  (+15 Max FP)"],
		["endurance", "ENDURANCE  (+15 Max Stamina)"],
		["strength", "STRENGTH  (+5 Attack)"],
	]:
		var s_btn := Button.new()
		s_btn.text = String(pair[1])
		s_btn.custom_minimum_size = Vector2(0, 32)
		s_btn.pressed.connect(_on_level_up_stat.bind(String(pair[0])))
		_style_bonfire_btn(s_btn)
		_bonfire_level_panel.add_child(s_btn)

	var lvl_back := Button.new()
	lvl_back.text = "←  BACK"
	lvl_back.pressed.connect(show_bonfire_main)
	_style_bonfire_btn(lvl_back)
	_bonfire_level_panel.add_child(lvl_back)

	# Travel Sub-panel
	_bonfire_travel_panel = VBoxContainer.new()
	_bonfire_travel_panel.visible = false
	_bonfire_travel_panel.add_theme_constant_override("separation", 6)
	vbox.add_child(_bonfire_travel_panel)

	var travel_scroll := ScrollContainer.new()
	travel_scroll.custom_minimum_size = Vector2(328, 180)
	_bonfire_travel_panel.add_child(travel_scroll)

	_bonfire_travel_list = VBoxContainer.new()
	_bonfire_travel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bonfire_travel_list.add_theme_constant_override("separation", 6)
	travel_scroll.add_child(_bonfire_travel_list)

	var tr_back := Button.new()
	tr_back.text = "←  BACK"
	tr_back.pressed.connect(show_bonfire_main)
	_style_bonfire_btn(tr_back)
	_bonfire_travel_panel.add_child(tr_back)

	# Full interactive World Map overlay for Travel
	var map_script := load("res://scripts/world_map_panel.gd") as Script
	if map_script:
		_world_map_panel = ColorRect.new()
		_world_map_panel.process_mode = Node.PROCESS_MODE_ALWAYS
		_world_map_panel.set_script(map_script)
		_world_map_panel.travel_requested.connect(_travel_to_bonfire)
		_world_map_panel.waypoint_set.connect(_on_waypoint_set)
		_world_map_panel.waypoint_cleared.connect(_on_waypoint_cleared)
		_world_map_panel.back_requested.connect(_close_world_map_to_bonfire)
		ui_root.add_child(_world_map_panel)


func open_bonfire_menu(bf: Node3D) -> void:
	if not _bonfire_overlay:
		return
	var fox := _get_local_fox()
	if fox and fox.has_method("cancel_mouse_orbit"):
		fox.cancel_mouse_orbit()
	_current_bonfire = bf
	_bonfire_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _bonfire_title:
		_bonfire_title.text = String(bf.display_name).to_upper()
	show_bonfire_main()


func close_bonfire_menu() -> void:
	if _bonfire_overlay:
		_bonfire_overlay.visible = false
	if _world_map_panel:
		_world_map_panel.visible = false
	_current_bonfire = null
	var fox := _get_local_fox()
	if fox and fox.has_method("stand_up_from_bonfire"):
		fox.stand_up_from_bonfire()


func show_bonfire_main() -> void:
	if _bonfire_main:
		_bonfire_main.visible = true
	if _bonfire_level_panel:
		_bonfire_level_panel.visible = false
	if _bonfire_travel_panel:
		_bonfire_travel_panel.visible = false
	_focus_first_in(_bonfire_main)


func show_bonfire_level_up() -> void:
	if _bonfire_main:
		_bonfire_main.visible = false
	if _bonfire_travel_panel:
		_bonfire_travel_panel.visible = false
	if _bonfire_level_panel:
		_bonfire_level_panel.visible = true
	_refresh_bonfire_level_ui()
	_focus_first_in(_bonfire_level_panel)


func _refresh_bonfire_level_ui() -> void:
	if not _bonfire_level_info:
		return
	var fox := _get_local_fox()
	if not fox or not ("level" in fox):
		return
	var cost: int = int(fox.get_level_up_cost()) if fox.has_method("get_level_up_cost") else 150
	_bonfire_level_info.text = "Lv %d  •  Souls: %d  •  Cost: %d\nVIG %d  |  MND %d  |  END %d  |  STR %d" % [
		int(fox.level),
		int(fox.souls),
		cost,
		int(fox.stat_vigor),
		int(fox.stat_mind),
		int(fox.stat_endurance),
		int(fox.stat_strength),
	]


func _on_level_up_stat(stat_key: String) -> void:
	var fox := _get_local_fox()
	if not fox or not fox.has_method("level_up_stat"):
		return
	var msg := String(fox.level_up_stat(stat_key))
	if not msg.is_empty():
		_show_toast(msg)
	_refresh_bonfire_level_ui()


func _on_bonfire_restore() -> void:
	var fox := _get_local_fox()
	if fox and fox.has_method("restore_at_bonfire"):
		fox.restore_at_bonfire()
		_show_toast("Vitality & Golden Flasks Restored!")


func open_world_map_standalone() -> void:
	if not _world_map_panel:
		return
	_map_standalone_mode = true
	var fox := _get_local_fox()
	if fox and fox.has_method("cancel_mouse_orbit"):
		fox.cancel_mouse_orbit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var terrain := get_node_or_null("../Terrain")
	var p_pos := fox.global_position if fox else Vector3.ZERO
	_world_map_panel.sync_waypoint(_waypoint_active, _waypoint_xz, _waypoint_label)
	_world_map_panel.open_map(terrain, _current_bonfire, p_pos, true)
	_focus_first_in(_world_map_panel)


func _close_world_map_to_bonfire() -> void:
	if _world_map_panel:
		_world_map_panel.visible = false
	if _map_standalone_mode:
		_map_standalone_mode = false
		return
	if _bonfire_overlay:
		_bonfire_overlay.visible = true
	show_bonfire_main()


func show_bonfire_travel() -> void:
	if _world_map_panel:
		_map_standalone_mode = false
		if _bonfire_overlay:
			_bonfire_overlay.visible = false
		var terrain := get_node_or_null("../Terrain")
		var fox := _get_local_fox()
		var p_pos := fox.global_position if fox else Vector3.ZERO
		_world_map_panel.sync_waypoint(_waypoint_active, _waypoint_xz, _waypoint_label)
		_world_map_panel.open_map(terrain, _current_bonfire, p_pos, false)
		_focus_first_in(_world_map_panel)
		return
	if _bonfire_main:
		_bonfire_main.visible = false
	if _bonfire_level_panel:
		_bonfire_level_panel.visible = false
	if _bonfire_travel_panel:
		_bonfire_travel_panel.visible = true
	_rebuild_bonfire_travel_ui()
	_focus_first_in(_bonfire_travel_panel)


func _rebuild_bonfire_travel_ui() -> void:
	if not _bonfire_travel_list:
		return
	for c in _bonfire_travel_list.get_children():
		c.queue_free()
	var lit_count := 0
	for bf in get_tree().get_nodes_in_group("bonfires"):
		if not (bf.has_method("is_lit") and bf.is_lit()):
			continue
		lit_count += 1
		var is_here: bool = (_current_bonfire == bf)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 34)
		btn.text = "%s%s" % [String(bf.display_name), "  (Here)" if is_here else ""]
		btn.disabled = is_here
		_style_bonfire_btn(btn)
		btn.pressed.connect(_travel_to_bonfire.bind(bf))
		_bonfire_travel_list.add_child(btn)
	if lit_count <= 1:
		var hint := Label.new()
		hint.text = "Light more bonfires in the world to unlock travel destinations."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_color_override("font_color", Color(0.84, 0.78, 0.64))
		hint.add_theme_font_size_override("font_size", 13)
		_bonfire_travel_list.add_child(hint)


func _travel_to_bonfire(bf: Node3D) -> void:
	close_bonfire_menu()
	await _show_loading("Traveling to %s..." % String(bf.display_name), 0.85)
	var fox := _get_local_fox()
	if fox and bf.has_method("get_travel_position"):
		fox.global_position = bf.get_travel_position()
		fox.velocity = Vector3.ZERO
		if "_active_bonfire_id" in fox:
			fox._active_bonfire_id = String(bf.bonfire_id)
		if "_heal_glow_timer" in fox:
			fox._heal_glow_timer = 0.8
	if _loading_overlay:
		_loading_overlay.visible = false
	_show_toast("Arrived at %s" % String(bf.display_name))


func _show_toast(msg: String, duration: float = 3.2) -> void:
	if not _toast_label:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = duration


func _update_boss_hud(my_fox: Node3D) -> void:
	if not _boss_hud or not _boss_name_label or not _boss_hp_bar:
		return
	if not my_fox:
		_boss_hud.visible = false
		return
	var active_boss: Node3D = null
	var best_dist := 68.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not ("is_boss" in enemy and enemy.is_boss):
			continue
		if "_dead" in enemy and enemy._dead:
			continue
		var d := my_fox.global_position.distance_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			active_boss = enemy as Node3D
	if active_boss:
		_boss_hud.visible = true
		_boss_name_label.text = String(active_boss.boss_title) if ("boss_title" in active_boss and not String(active_boss.boss_title).is_empty()) else "ANCIENT GUARDIAN"
		var hp: float = float(active_boss.health) if "health" in active_boss else 100.0
		var mhp: float = maxf(float(active_boss.max_health) if "max_health" in active_boss else 100.0, 1.0)
		_boss_hp_bar.value = clampf(hp / mhp, 0.0, 1.0) * 100.0
	else:
		_boss_hud.visible = false


func quit_session() -> void:
	get_tree().paused = false
	if _pause_overlay:
		_pause_overlay.visible = false
	return_to_main_menu()


func _move_menu_focus(dir: int) -> void:
	var active_container: Control = null
	if _world_map_panel and _world_map_panel.visible:
		active_container = _world_map_panel
	elif _bonfire_overlay and _bonfire_overlay.visible:
		if _bonfire_level_panel and _bonfire_level_panel.visible:
			active_container = _bonfire_level_panel
		elif _bonfire_travel_panel and _bonfire_travel_panel.visible:
			active_container = _bonfire_travel_panel
		else:
			active_container = _bonfire_main
	elif _pause_overlay and _pause_overlay.visible:
		if _pause_options and _pause_options.visible:
			active_container = _pause_options
		elif _pause_inventory and _pause_inventory.visible:
			active_container = _pause_inventory
		elif _pause_equipment and _pause_equipment.visible:
			active_container = _pause_equipment
		else:
			active_container = _pause_main
	elif _death_overlay and _death_overlay.visible:
		active_container = _death_overlay
	elif _main_buttons and _main_buttons.visible:
		active_container = _main_buttons
	elif _coop_panel and _coop_panel.visible:
		active_container = _coop_panel
	elif _skins_panel and _skins_panel.visible:
		active_container = _skins_panel
	elif _controls_panel and _controls_panel.visible:
		active_container = _controls_panel
	if not active_container:
		return

	var items: Array[Control] = []
	for node in active_container.find_children("*", "Control", true, false):
		var c := node as Control
		if c and c.visible and c.focus_mode != Control.FOCUS_NONE and (c is BaseButton or c is LineEdit):
			items.append(c)
	if items.is_empty():
		return

	var focused := get_viewport().gui_get_focus_owner()
	var idx := items.find(focused)
	if idx == -1:
		items[0].grab_focus()
	else:
		items[(idx + dir + items.size()) % items.size()].grab_focus()


func quit_game() -> void:
	get_tree().quit()


func _on_skin_selected(index: int) -> void:
	_selected_skin = clampi(index, 0, FOX_SKIN_NAMES.size() - 1)
	_update_skin_ui()


func _on_grass_lod_selected(index: int) -> void:
	var terrain := get_node_or_null("../Terrain")
	if terrain and terrain.has_method("set_grass_lod"):
		terrain.set_grass_lod(index)
	if _grass_lod_select:
		_grass_lod_select.selected = index
	if _pause_grass_select:
		_pause_grass_select.selected = index


func _on_graphics_selected(index: int) -> void:
	_apply_graphics_preset(index)
	if _graphics_select:
		_graphics_select.selected = index
	if _pause_graphics_select:
		_pause_graphics_select.selected = index


func _apply_graphics_preset(preset: int) -> void:
	var p := clampi(preset, 0, 4)
	var vp := get_viewport()
	var env_node := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	var env: Environment = env_node.environment if env_node else null
	var sun := get_node_or_null("../DirectionalLight3D") as DirectionalLight3D
	var terrain := get_node_or_null("../Terrain")
	var lobby_outline := get_node_or_null("../LobbyCamera/OutlineOverlay") as MeshInstance3D

	var target_grass_lod := 1
	var outline_on := true
	match p:
		0: # Low
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			if sun:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			if env:
				env.glow_enabled = false
				env.ssao_enabled = false
			target_grass_lod = 0
			outline_on = false
		1: # High
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			if sun:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			if env:
				env.glow_enabled = true
				env.ssao_enabled = true
				env.glow_intensity = 0.30
			target_grass_lod = 1
		2: # Very High
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			if sun:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			if env:
				env.glow_enabled = true
				env.ssao_enabled = true
				env.glow_intensity = 0.38
			target_grass_lod = 1
		3: # Ultra
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
			if sun:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			if env:
				env.glow_enabled = true
				env.ssao_enabled = true
				env.glow_intensity = 0.48
			target_grass_lod = 2
		4: # Ultra High
			vp.msaa_3d = Viewport.MSAA_8X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(8192, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
			if sun:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			if env:
				env.glow_enabled = true
				env.ssao_enabled = true
				env.glow_intensity = 0.56
			target_grass_lod = 2

	if lobby_outline:
		lobby_outline.visible = outline_on
	if terrain and terrain.has_method("set_grass_lod"):
		terrain.set_grass_lod(target_grass_lod)
	if _grass_lod_select:
		_grass_lod_select.selected = target_grass_lod


func _update_skin_ui() -> void:
	if _skin_swatch:
		_skin_swatch.color = FOX_SKIN_SWATCHES[_selected_skin]
	if _skin_current_label:
		_skin_current_label.text = "Selected: %s" % FOX_SKIN_NAMES[_selected_skin]
	if _menu_fox_preview and _menu_fox_preview.has_method("apply_skin"):
		_menu_fox_preview.apply_skin(_selected_skin)


func host_game() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(default_port, max_players)
	if err != OK:
		_set_status("Could not host on port %d (err %d)" % [default_port, err])
		return
	multiplayer.multiplayer_peer = peer
	_is_solo = false
	_peer_skins.clear()
	_peer_skins[1] = _selected_skin
	_enter_game()
	_spawn_player(1, _selected_skin)
	_spawn_enemies()
	_update_hud()


func join_game(address: String = "") -> void:
	var target := address.strip_edges()
	if target.is_empty():
		target = _ip_input.text.strip_edges()
	if target.is_empty():
		target = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target, default_port)
	if err != OK:
		_set_status("Could not connect to %s:%d" % [target, default_port])
		return
	multiplayer.multiplayer_peer = peer
	_is_solo = false
	_set_status("Connecting to %s:%d..." % [target, default_port])


func start_solo() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_is_solo = true
	_peer_skins.clear()
	_peer_skins[1] = _selected_skin
	_enter_game()
	_spawn_player(1, _selected_skin)
	_spawn_enemies()
	_update_hud()


func _enter_game() -> void:
	_in_menu = false
	if _menu_root:
		_menu_root.visible = false
	if _menu_fox_preview:
		_menu_fox_preview.visible = false
	if _hud_label:
		_hud_label.visible = true
	if _hp_bar_container:
		_hp_bar_container.visible = true
	if _flask_offset_row:
		_flask_offset_row.visible = true
	if _souls_box:
		_souls_box.visible = true


func _set_status(text: String) -> void:
	if _status_label:
		_status_label.text = text


func _update_hud() -> void:
	if not _hud_label:
		return
	var count := _players_container.get_child_count()
	var skin_name: String = FOX_SKIN_NAMES[_selected_skin]
	if _is_solo:
		_hud_label.text = "%s  •  WASD/LS Move  •  LMB/RB Light  •  T/RT Heavy  •  C/LT Weapon Art  •  R/X Flask" % skin_name
	elif multiplayer.is_server():
		_hud_label.text = "Hosting LAN (%s:%d)  •  %s  •  %d fox(es)" % [_local_ip, default_port, skin_name, count]
	else:
		_hud_label.text = "Connected (LAN)  •  %s  •  %d fox(es)" % [skin_name, count]


func _get_safe_spawn_pos(slot_idx: int) -> Vector3:
	var angle := float(slot_idx) * 1.4
	var radius := 0.0 if slot_idx == 0 else 2.8
	var x := cos(angle) * radius
	var z := sin(angle) * radius
	var y := 12.0
	var terrain := get_node_or_null("../Terrain")
	if terrain and terrain.has_method("_get_height"):
		y = terrain._get_height(x, z) + 2.0
	return Vector3(x, y, z)


func _spawn_player(peer_id: int, skin_id: int = 0) -> void:
	if _players_container.has_node(str(peer_id)):
		return
	var fox := fox_scene.instantiate() as CharacterBody3D
	fox.name = str(peer_id)
	fox.set_multiplayer_authority(peer_id)
	var idx := _players_container.get_child_count()
	var spawn_pos := _get_safe_spawn_pos(idx)
	fox.position = spawn_pos
	_players_container.add_child(fox, true)
	if fox.has_method("set_spawn_position"):
		fox.set_spawn_position(spawn_pos)
	if fox.has_method("apply_skin"):
		fox.apply_skin(skin_id)
	if fox.has_signal("player_died") and peer_id == (multiplayer.get_unique_id() if _is_networked_peer() else 1):
		if not fox.player_died.is_connected(_on_local_player_died):
			fox.player_died.connect(_on_local_player_died)
	if fox.has_signal("loot_received") and peer_id == (multiplayer.get_unique_id() if _is_networked_peer() else 1):
		if not fox.loot_received.is_connected(_show_toast):
			fox.loot_received.connect(_show_toast)
	_update_hud()


func _is_networked_peer() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _on_local_player_died() -> void:
	if _death_overlay:
		_death_overlay.visible = true
		_death_overlay.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.55)
		tw.tween_property(_death_overlay, "modulate:a", 1.0, 0.55)
		_focus_first_in(_death_overlay)


func respawn_player() -> void:
	if _death_overlay:
		_death_overlay.visible = false
	await _show_loading("Respawning...", 1.05)
	var my_id := multiplayer.get_unique_id() if _is_networked_peer() else 1
	var my_fox := _players_container.get_node_or_null(str(my_id))
	if my_fox and my_fox.has_method("respawn_at"):
		var target_spawn := _get_safe_spawn_pos(0)
		if "_active_bonfire_id" in my_fox and String(my_fox._active_bonfire_id) != "":
			for bf in get_tree().get_nodes_in_group("bonfires"):
				if "bonfire_id" in bf and String(bf.bonfire_id) == String(my_fox._active_bonfire_id) and bf.has_method("is_lit") and bf.is_lit():
					target_spawn = bf.get_travel_position()
					break
		my_fox.respawn_at(target_spawn)
	if _loading_overlay:
		_loading_overlay.visible = false


func return_to_main_menu() -> void:
	if _death_overlay:
		_death_overlay.visible = false
	await _show_loading("Returning to Main Menu...", 0.95)
	_clear_enemies()
	_peer_skins.clear()
	for child in _players_container.get_children():
		child.queue_free()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_in_menu = true
	if _menu_root:
		_menu_root.visible = true
	if _lobby_camera:
		_lobby_camera.current = true
	if _hud_label:
		_hud_label.visible = false
	if _hp_bar_container:
		_hp_bar_container.visible = false
	if _flask_offset_row:
		_flask_offset_row.visible = false
	if _souls_box:
		_souls_box.visible = false
	if _boss_hud:
		_boss_hud.visible = false
	if _toast_label:
		_toast_label.visible = false
	if _bonfire_overlay:
		_bonfire_overlay.visible = false
	if _world_map_panel:
		_world_map_panel.visible = false
	if _locator_bar:
		_locator_bar.visible = false
	_on_waypoint_cleared()
	_current_bonfire = null
	_reset_heal_hud_fx()
	show_main_menu()
	if _loading_overlay:
		_loading_overlay.visible = false


func _show_loading(message: String, duration: float) -> void:
	if not _loading_overlay:
		return
	if _loading_label:
		_loading_label.text = message
	if _loading_bar:
		_loading_bar.value = 0.0
	_loading_overlay.visible = true
	var tw := create_tween()
	if _loading_bar:
		tw.tween_property(_loading_bar, "value", 100.0, duration).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func _apply_skin_to_node(peer_id: int, skin_id: int) -> void:
	_peer_skins[peer_id] = skin_id
	var fox := _players_container.get_node_or_null(str(peer_id))
	if fox and fox.has_method("apply_skin"):
		fox.apply_skin(skin_id)


@rpc("any_peer", "reliable")
func _rpc_register_skin(skin_id: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var safe_skin := clampi(skin_id, 0, FOX_SKIN_NAMES.size() - 1)
	_peer_skins[sender_id] = safe_skin
	_rpc_apply_skin.rpc(sender_id, safe_skin)
	# Ensure the joining client spawns strictly above terrain at its authoritative position.
	var fox := _players_container.get_node_or_null(str(sender_id))
	if fox:
		_rpc_set_spawn.rpc_id(sender_id, fox.position)
	for pid in _peer_skins.keys():
		if pid != sender_id:
			_rpc_apply_skin.rpc_id(sender_id, pid, int(_peer_skins[pid]))
	# Send full enemy/boss spawn snapshot + bonfires + opened chests + player gear to joining client!
	_send_world_sync_to_peer(sender_id)
	for pnode in _players_container.get_children():
		if pnode.has_method("_broadcast_appearance"):
			pnode._broadcast_appearance()


func _send_world_sync_to_peer(peer_id: int) -> void:
	var enemies_root := get_node_or_null("../Enemies")
	if enemies_root:
		var desc: Array = []
		for e in enemies_root.get_children():
			if not (e is Node3D):
				continue
			if "_dead" in e and e._dead:
				continue
			desc.append({
				"name": String(e.name),
				"pos": (e as Node3D).global_position,
				"scale": (e as Node3D).scale.x,
				"hp": float(e.health),
				"max_hp": float(e.max_health),
				"is_boss": bool(e.is_boss) if "is_boss" in e else false,
				"title": String(e.boss_title) if "boss_title" in e else "",
				"souls": int(e.souls_reward) if "souls_reward" in e else 120,
				"drop": String(e.guaranteed_drop) if "guaranteed_drop" in e else "",
			})
		_rpc_sync_enemies_spawn.rpc_id(peer_id, desc)

	var lit_ids: Array = []
	var unlocked_ids: Array = []
	for bf in get_tree().get_nodes_in_group("bonfires"):
		if bf.has_method("is_lit") and bf.is_lit():
			lit_ids.append(String(bf.bonfire_id))
		if bf.has_method("is_unlocked") and bf.is_unlocked():
			unlocked_ids.append(String(bf.bonfire_id))
	var opened_chests: Array = []
	for ch in get_tree().get_nodes_in_group("loot_chests"):
		if ch.has_method("is_opened") and ch.is_opened():
			opened_chests.append(String(ch.name))
	_rpc_sync_world_state.rpc_id(peer_id, lit_ids, unlocked_ids, opened_chests)


func _broadcast_enemies_state() -> void:
	var enemies_root := get_node_or_null("../Enemies")
	if not enemies_root:
		return
	var states: Array = []
	for e in enemies_root.get_children():
		if not (e is Node3D):
			continue
		var vis := (e as Node3D).get_node_or_null("Visual") as Node3D
		states.append([
			String(e.name),
			(e as Node3D).global_position,
			vis.rotation.y if vis else 0.0,
			float(e.health) if "health" in e else 0.0,
			bool(e._attacking) if "_attacking" in e else false,
			(float(e._stagger_timer) > 0.0) if "_stagger_timer" in e else false,
			bool(e._dead) if "_dead" in e else false,
		])
	if not states.is_empty():
		_rpc_sync_enemies_state.rpc(states)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_enemies_spawn(desc_list: Array) -> void:
	var existing := get_node_or_null("../Enemies")
	if existing:
		get_parent().remove_child(existing)
		existing.queue_free()
	var enemies_root := Node3D.new()
	enemies_root.name = "Enemies"
	get_parent().add_child(enemies_root)
	for d in desc_list:
		var enemy := enemy_fox_scene.instantiate() as CharacterBody3D
		enemy.name = String(d["name"])
		enemy.position = d["pos"]
		enemy.scale = Vector3.ONE * float(d["scale"])
		enemy.max_health = float(d["max_hp"])
		enemy.is_boss = bool(d["is_boss"])
		enemy.boss_title = String(d["title"])
		enemy.souls_reward = int(d["souls"])
		enemy.guaranteed_drop = String(d["drop"])
		enemies_root.add_child(enemy)
		enemy.health = float(d["hp"])
		if enemy.has_method("set_remote_puppet"):
			enemy.set_remote_puppet(true)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_enemies_state(states: Array) -> void:
	var enemies_root := get_node_or_null("../Enemies")
	if not enemies_root:
		return
	for st in states:
		var enemy := enemies_root.get_node_or_null(String(st[0]))
		if enemy and enemy.has_method("apply_net_state"):
			enemy.apply_net_state(st[1], float(st[2]), float(st[3]), bool(st[4]), bool(st[5]), bool(st[6]))


func request_enemy_hit(enemy_name: String, damage: float, kb_dir: Vector3) -> void:
	if _is_networked_peer() and not multiplayer.is_server():
		_rpc_enemy_hit.rpc_id(1, enemy_name, damage, kb_dir)


@rpc("any_peer", "reliable")
func _rpc_enemy_hit(enemy_name: String, damage: float, kb_dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var enemies_root := get_node_or_null("../Enemies")
	if not enemies_root:
		return
	var enemy := enemies_root.get_node_or_null(enemy_name)
	if enemy and enemy.has_method("take_damage"):
		enemy.take_damage(clampf(damage, 0.0, 260.0), kb_dir)


func broadcast_enemy_killed(enemy_name: String, is_boss: bool, souls_reward: int, drop_id: String) -> void:
	if _is_networked_peer() and multiplayer.is_server():
		_rpc_enemy_killed.rpc(enemy_name, is_boss, souls_reward, drop_id)


@rpc("authority", "call_remote", "reliable")
func _rpc_enemy_killed(enemy_name: String, is_boss: bool, souls_reward: int, drop_id: String) -> void:
	var my_fox := _get_local_fox()
	if my_fox and my_fox.has_method("add_souls"):
		my_fox.add_souls(souls_reward)
	if is_boss:
		if drop_id != "" and my_fox and my_fox.has_method("add_loot"):
			my_fox.add_loot(drop_id)
		for bf in get_tree().get_nodes_in_group("bonfires"):
			if "boss_lock_id" in bf and String(bf.boss_lock_id) == enemy_name:
				if bf.has_method("force_unlock_visual"):
					bf.force_unlock_visual()
				_show_toast("BONFIRE UNLOCKED: %s" % String(bf.display_name), 3.6)


func notify_bonfire_lit(bonfire_id: String) -> void:
	if not _is_networked_peer():
		return
	if multiplayer.is_server():
		_rpc_bonfire_lit.rpc(bonfire_id)
	else:
		_rpc_bonfire_lit.rpc_id(1, bonfire_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_bonfire_lit(bonfire_id: String) -> void:
	for bf in get_tree().get_nodes_in_group("bonfires"):
		if "bonfire_id" in bf and String(bf.bonfire_id) == bonfire_id:
			if bf.has_method("force_light_visual"):
				bf.force_light_visual()
			break
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() != 0 and multiplayer.get_remote_sender_id() != 1:
		_rpc_bonfire_lit.rpc(bonfire_id)


func notify_chest_opened(chest_name: String) -> void:
	if not _is_networked_peer():
		return
	if multiplayer.is_server():
		_rpc_chest_opened.rpc(chest_name)
	else:
		_rpc_chest_opened.rpc_id(1, chest_name)


@rpc("any_peer", "call_local", "reliable")
func _rpc_chest_opened(chest_name: String) -> void:
	for ch in get_tree().get_nodes_in_group("loot_chests"):
		if String(ch.name) == chest_name:
			if ch.has_method("force_open_visual"):
				ch.force_open_visual()
			break
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() != 0 and multiplayer.get_remote_sender_id() != 1:
		_rpc_chest_opened.rpc(chest_name)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_world_state(lit_ids: Array, unlocked_ids: Array, opened_chests: Array) -> void:
	for bf in get_tree().get_nodes_in_group("bonfires"):
		var bid := String(bf.bonfire_id) if "bonfire_id" in bf else ""
		if unlocked_ids.has(bid) and bf.has_method("force_unlock_visual"):
			bf.force_unlock_visual()
		if lit_ids.has(bid) and bf.has_method("force_light_visual"):
			bf.force_light_visual()
	for ch in get_tree().get_nodes_in_group("loot_chests"):
		if opened_chests.has(String(ch.name)) and ch.has_method("force_open_visual"):
			ch.force_open_visual()


@rpc("authority", "call_remote", "reliable")
func _rpc_set_spawn(spawn_pos: Vector3) -> void:
	var my_id := multiplayer.get_unique_id()
	var fox := _players_container.get_node_or_null(str(my_id))
	if fox and fox.has_method("set_spawn_position"):
		fox.set_spawn_position(spawn_pos)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_skin(peer_id: int, skin_id: int) -> void:
	_apply_skin_to_node(peer_id, skin_id)


func _remove_player(peer_id: int) -> void:
	_peer_skins.erase(peer_id)
	var node := _players_container.get_node_or_null(str(peer_id))
	if node:
		node.queue_free()
	call_deferred("_update_hud")


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		var skin := int(_peer_skins.get(peer_id, 0))
		_spawn_player(peer_id, skin)
	call_deferred("_update_hud")


func _on_peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		_remove_player(peer_id)
	call_deferred("_update_hud")


func _on_connected_to_server() -> void:
	_enter_game()
	_rpc_register_skin.rpc_id(1, _selected_skin)
	_update_hud()


func _on_connection_failed() -> void:
	_set_status("Connection failed. Check IP / firewall.")
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _spawn_enemies() -> void:
	var existing := get_node_or_null("../Enemies")
	if existing:
		get_parent().remove_child(existing)
		existing.queue_free()
	var enemies_root := Node3D.new()
	enemies_root.name = "Enemies"
	get_parent().add_child(enemies_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var terrain := get_node_or_null("../Terrain")
	for i in range(enemy_count):
		var angle := (TAU / float(enemy_count)) * float(i) + rng.randf_range(-0.25, 0.25)
		var dist := rng.randf_range(14.0, 92.0)
		var x := cos(angle) * dist
		var z := sin(angle) * dist
		var y := 6.0
		if terrain and terrain.has_method("_get_height"):
			y = terrain._get_height(x, z) + 1.2
		var enemy := enemy_fox_scene.instantiate() as CharacterBody3D
		enemy.name = "EnemyFox_%d" % i
		enemy.position = Vector3(x, y, z)
		enemies_root.add_child(enemy)

	_spawn_boss(enemies_root, terrain, "Boss_Sif", "Sif, Warden of the Castle", Vector2(0.0, -90.0), 480.0, 2.05, 1200, "sovereign_aegis")
	_spawn_boss(enemies_root, terrain, "Boss_Marrow", "Marrow, Reaper of the Graves", Vector2(-72.0, -82.0), 420.0, 1.85, 950, "abyssal_shadowblade")


func _spawn_boss(parent: Node3D, terrain: Node, node_name: String, title: String, xz: Vector2, hp: float, boss_scale: float, souls: int, drop_id: String) -> void:
	var y := 6.0
	if terrain and terrain.has_method("_get_height"):
		y = terrain._get_height(xz.x, xz.y) + 1.6 * boss_scale
	var boss := enemy_fox_scene.instantiate() as CharacterBody3D
	boss.name = node_name
	boss.position = Vector3(xz.x, y, xz.y)
	boss.scale = Vector3.ONE * boss_scale
	boss.max_health = hp
	boss.is_boss = true
	boss.boss_title = title
	boss.souls_reward = souls
	boss.guaranteed_drop = drop_id
	boss.aggro_radius = 28.0
	boss.attack_range = 4.2
	boss.chase_speed = 6.2
	parent.add_child(boss)


func _clear_enemies() -> void:
	var existing := get_node_or_null("../Enemies")
	if existing:
		existing.queue_free()


func _on_server_disconnected() -> void:
	_in_menu = true
	_clear_enemies()
	_peer_skins.clear()
	for child in _players_container.get_children():
		child.queue_free()
	if _menu_root:
		_menu_root.visible = true
	if _menu_fox_preview:
		_menu_fox_preview.visible = true
	if _lobby_camera:
		_lobby_camera.current = true
	if _hud_label:
		_hud_label.visible = false
	if _hp_bar_container:
		_hp_bar_container.visible = false
	if _flask_offset_row:
		_flask_offset_row.visible = false
	if _souls_box:
		_souls_box.visible = false
	if _boss_hud:
		_boss_hud.visible = false
	if _toast_label:
		_toast_label.visible = false
	if _bonfire_overlay:
		_bonfire_overlay.visible = false
	if _world_map_panel:
		_world_map_panel.visible = false
	if _locator_bar:
		_locator_bar.visible = false
	_on_waypoint_cleared()
	_current_bonfire = null
	_reset_heal_hud_fx()
	if _death_overlay:
		_death_overlay.visible = false
	if _pause_overlay:
		_pause_overlay.visible = false
	if _loading_overlay:
		_loading_overlay.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	show_main_menu()
	_set_status("Host disconnected.")
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _detect_local_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "127.0.0.1"
