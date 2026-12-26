extends ColorRect

signal travel_requested(bonfire: Node3D)
signal waypoint_set(world_xz: Vector2, label: String)
signal waypoint_cleared
signal back_requested

const MAP_HALF := 340.0
const MAP_TEX_SIZE := 200
const MAP_DISPLAY_SIZE := 520.0

const LANDMARKS := [
	{"name": "Royal Castle", "pos": Vector2(0.0, -95.0), "kind": "castle"},
	{"name": "East Outpost", "pos": Vector2(95.0, -25.0), "kind": "outpost"},
	{"name": "West Outpost", "pos": Vector2(-105.0, 45.0), "kind": "outpost"},
	{"name": "North Graves", "pos": Vector2(-72.0, -88.0), "kind": "grave"},
	{"name": "South Graves", "pos": Vector2(58.0, 92.0), "kind": "grave"},
	{"name": "East Graves", "pos": Vector2(132.0, 85.0), "kind": "grave"},
]

var _map_tex_rect: TextureRect = null
var _pins_layer: Control = null
var _summary_label: Label = null
var _sel_name_label: Label = null
var _sel_status_label: Label = null
var _travel_btn: Button = null
var _clear_wp_btn: Button = null
var _dest_list: VBoxContainer = null
var _back_btn: Button = null
var _player_marker: Label = null
var _waypoint_pin: Label = null
var _waypoint_active: bool = false
var _waypoint_xz: Vector2 = Vector2.ZERO
var _waypoint_label: String = ""
var _standalone_mode: bool = false
var _pulse_time: float = 0.0
var _terrain_baked: bool = false

var _current_bonfire: Node3D = null
var _selected_bonfire: Node3D = null
var _pin_buttons: Dictionary = {}
var _pin_rings: Dictionary = {}

var _panel_style: StyleBoxFlat
var _btn_normal: StyleBoxFlat
var _btn_hover: StyleBoxFlat


func _ready() -> void:
	name = "WorldMapOverlay"
	anchors_preset = Control.PRESET_FULL_RECT
	anchor_right = 1.0
	anchor_bottom = 1.0
	color = Color(0.04, 0.03, 0.02, 0.72)
	visible = false
	_init_styles()
	_build_ui()


func _init_styles() -> void:
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.09, 0.07, 0.06, 0.96)
	_panel_style.border_width_left = 2
	_panel_style.border_width_top = 2
	_panel_style.border_width_right = 2
	_panel_style.border_width_bottom = 2
	_panel_style.border_color = Color(0.72, 0.64, 0.48, 0.96)
	_panel_style.corner_radius_top_left = 3
	_panel_style.corner_radius_top_right = 3
	_panel_style.corner_radius_bottom_left = 3
	_panel_style.corner_radius_bottom_right = 3

	_btn_normal = StyleBoxFlat.new()
	_btn_normal.bg_color = Color(0.14, 0.11, 0.09, 0.94)
	_btn_normal.border_width_left = 2
	_btn_normal.border_width_top = 1
	_btn_normal.border_width_right = 1
	_btn_normal.border_width_bottom = 1
	_btn_normal.border_color = Color(0.56, 0.50, 0.38, 0.85)
	_btn_normal.content_margin_left = 10.0
	_btn_normal.content_margin_right = 10.0
	_btn_normal.content_margin_top = 6.0
	_btn_normal.content_margin_bottom = 6.0

	_btn_hover = StyleBoxFlat.new()
	_btn_hover.bg_color = Color(0.28, 0.21, 0.14, 0.98)
	_btn_hover.border_width_left = 3
	_btn_hover.border_width_top = 1
	_btn_hover.border_width_right = 2
	_btn_hover.border_width_bottom = 1
	_btn_hover.border_color = Color(0.95, 0.82, 0.46, 0.98)
	_btn_hover.content_margin_left = 10.0
	_btn_hover.content_margin_right = 10.0
	_btn_hover.content_margin_top = 6.0
	_btn_hover.content_margin_bottom = 6.0


func _style_btn(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _btn_normal)
	btn.add_theme_stylebox_override("hover", _btn_hover)
	btn.add_theme_stylebox_override("focus", _btn_hover)
	btn.add_theme_stylebox_override("pressed", _btn_hover)
	btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.66))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.66))
	btn.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", 13)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.anchors_preset = Control.PRESET_FULL_RECT
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel_style)
	center.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	frame.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	margin.add_child(hbox)

	# --- LEFT: INTERACTIVE FULL WORLD MAP ---
	var map_border := PanelContainer.new()
	var mb_style := StyleBoxFlat.new()
	mb_style.bg_color = Color(0.05, 0.06, 0.05, 1.0)
	mb_style.border_width_left = 2
	mb_style.border_width_top = 2
	mb_style.border_width_right = 2
	mb_style.border_width_bottom = 2
	mb_style.border_color = Color(0.68, 0.60, 0.44, 0.92)
	map_border.add_theme_stylebox_override("panel", mb_style)
	hbox.add_child(map_border)

	var map_holder := Control.new()
	map_holder.custom_minimum_size = Vector2(MAP_DISPLAY_SIZE, MAP_DISPLAY_SIZE)
	map_holder.clip_contents = true
	map_border.add_child(map_holder)

	_map_tex_rect = TextureRect.new()
	_map_tex_rect.size = Vector2(MAP_DISPLAY_SIZE, MAP_DISPLAY_SIZE)
	_map_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_tex_rect.gui_input.connect(_on_map_gui_input)
	map_holder.add_child(_map_tex_rect)

	_pins_layer = Control.new()
	_pins_layer.size = Vector2(MAP_DISPLAY_SIZE, MAP_DISPLAY_SIZE)
	_pins_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(_pins_layer)

	# Compass labels
	for c_info in [
		["N", Vector2(MAP_DISPLAY_SIZE * 0.5 - 8.0, 6.0)],
		["S", Vector2(MAP_DISPLAY_SIZE * 0.5 - 8.0, MAP_DISPLAY_SIZE - 26.0)],
		["W", Vector2(10.0, MAP_DISPLAY_SIZE * 0.5 - 10.0)],
		["E", Vector2(MAP_DISPLAY_SIZE - 24.0, MAP_DISPLAY_SIZE * 0.5 - 10.0)],
	]:
		var cl := Label.new()
		cl.text = String(c_info[0])
		cl.position = c_info[1]
		cl.add_theme_font_size_override("font_size", 14)
		cl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62, 0.92))
		cl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
		cl.add_theme_constant_override("outline_size", 4)
		map_holder.add_child(cl)

	# --- RIGHT: SIDEBAR ---
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(288, MAP_DISPLAY_SIZE)
	side.add_theme_constant_override("separation", 10)
	hbox.add_child(side)

	var title := Label.new()
	title.text = "WORLD MAP — TRAVEL"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	title.add_theme_constant_override("outline_size", 4)
	side.add_child(title)

	_summary_label = Label.new()
	_summary_label.text = "0 / 6 Bonfires Lit"
	_summary_label.add_theme_font_size_override("font_size", 13)
	_summary_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76))
	side.add_child(_summary_label)

	var div1 := ColorRect.new()
	div1.custom_minimum_size = Vector2(0, 1)
	div1.color = Color(0.68, 0.60, 0.44, 0.65)
	side.add_child(div1)

	# Selected location info card
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.13, 0.10, 0.08, 0.94)
	card_style.border_width_left = 2
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 1
	card_style.border_color = Color(0.68, 0.60, 0.44, 0.78)
	card_style.content_margin_left = 10.0
	card_style.content_margin_right = 10.0
	card_style.content_margin_top = 8.0
	card_style.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", card_style)
	side.add_child(card)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 5)
	card.add_child(card_v)

	_sel_name_label = Label.new()
	_sel_name_label.text = "Select a Bonfire"
	_sel_name_label.add_theme_font_size_override("font_size", 15)
	_sel_name_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	card_v.add_child(_sel_name_label)

	_sel_status_label = Label.new()
	_sel_status_label.text = "Click a glowing flame on the map."
	_sel_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_status_label.add_theme_font_size_override("font_size", 12)
	_sel_status_label.add_theme_color_override("font_color", Color(0.84, 0.82, 0.74))
	card_v.add_child(_sel_status_label)

	_travel_btn = Button.new()
	_travel_btn.text = "TRAVEL HERE"
	_travel_btn.custom_minimum_size = Vector2(0, 34)
	_travel_btn.disabled = true
	_style_btn(_travel_btn)
	_travel_btn.pressed.connect(func():
		if not _selected_bonfire:
			return
		if not _standalone_mode and _can_travel_to(_selected_bonfire):
			travel_requested.emit(_selected_bonfire)
		elif _selected_bonfire != _current_bonfire:
			_place_waypoint(Vector2(_selected_bonfire.global_position.x, _selected_bonfire.global_position.z), String(_selected_bonfire.display_name))
	)
	card_v.add_child(_travel_btn)

	_clear_wp_btn = Button.new()
	_clear_wp_btn.text = "CLEAR DESTINATION"
	_clear_wp_btn.custom_minimum_size = Vector2(0, 30)
	_clear_wp_btn.visible = false
	_style_btn(_clear_wp_btn)
	_clear_wp_btn.pressed.connect(func():
		_waypoint_active = false
		_clear_wp_btn.visible = false
		_refresh_waypoint_pin()
		waypoint_cleared.emit()
	)
	card_v.add_child(_clear_wp_btn)

	# Quick list of travelable (lit) bonfires
	var list_hdr := Label.new()
	list_hdr.text = "DESTINATIONS (LIT BONFIRES):"
	list_hdr.add_theme_font_size_override("font_size", 12)
	list_hdr.add_theme_color_override("font_color", Color(0.92, 0.82, 0.56))
	side.add_child(list_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(scroll)

	_dest_list = VBoxContainer.new()
	_dest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dest_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_dest_list)

	# Legend
	var legend := Label.new()
	legend.text = "● Gold = Travel  ● Cyan = Here  ○ Unlit  ◆ Sealed\n▲ You   ◈ Destination (Right-Click map to pin)"
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.add_theme_font_size_override("font_size", 11)
	legend.add_theme_color_override("font_color", Color(0.80, 0.78, 0.70))
	side.add_child(legend)

	_back_btn = Button.new()
	_back_btn.text = "←  BACK"
	_back_btn.custom_minimum_size = Vector2(0, 34)
	_style_btn(_back_btn)
	_back_btn.pressed.connect(func(): back_requested.emit())
	side.add_child(_back_btn)


func _world_to_map(xz: Vector2) -> Vector2:
	var u := clampf((xz.x + MAP_HALF) / (MAP_HALF * 2.0), 0.03, 0.97)
	var v := clampf((xz.y + MAP_HALF) / (MAP_HALF * 2.0), 0.03, 0.97)
	return Vector2(u * MAP_DISPLAY_SIZE, v * MAP_DISPLAY_SIZE)


func _map_to_world(mp: Vector2) -> Vector2:
	var u := clampf(mp.x / MAP_DISPLAY_SIZE, 0.02, 0.98)
	var v := clampf(mp.y / MAP_DISPLAY_SIZE, 0.02, 0.98)
	return Vector2(lerpf(-MAP_HALF, MAP_HALF, u), lerpf(-MAP_HALF, MAP_HALF, v))


func _on_map_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_RIGHT or (_standalone_mode and mb.button_index == MOUSE_BUTTON_LEFT):
		var wxz := _map_to_world(mb.position)
		var label := "Custom Marker"
		for lm in LANDMARKS:
			if wxz.distance_to(lm["pos"]) < 26.0:
				label = String(lm["name"])
				wxz = lm["pos"]
				break
		_place_waypoint(wxz, label)


func _place_waypoint(wxz: Vector2, label: String) -> void:
	_waypoint_active = true
	_waypoint_xz = wxz
	_waypoint_label = label
	if _clear_wp_btn:
		_clear_wp_btn.visible = true
	_refresh_waypoint_pin()
	waypoint_set.emit(wxz, label)


func sync_waypoint(active: bool, wxz: Vector2 = Vector2.ZERO, label: String = "") -> void:
	_waypoint_active = active
	_waypoint_xz = wxz
	_waypoint_label = label
	if _clear_wp_btn:
		_clear_wp_btn.visible = active
	_refresh_waypoint_pin()


func _refresh_waypoint_pin() -> void:
	if not _pins_layer:
		return
	if _waypoint_pin and is_instance_valid(_waypoint_pin):
		_waypoint_pin.queue_free()
		_waypoint_pin = null
	if not _waypoint_active:
		return
	var mp := _world_to_map(_waypoint_xz)
	_waypoint_pin = Label.new()
	_waypoint_pin.text = "◈ %s" % _waypoint_label
	_waypoint_pin.position = mp + Vector2(-8.0, -11.0)
	_waypoint_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waypoint_pin.add_theme_font_size_override("font_size", 13)
	_waypoint_pin.add_theme_color_override("font_color", Color(0.42, 0.98, 1.0))
	_waypoint_pin.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.12, 0.96))
	_waypoint_pin.add_theme_constant_override("outline_size", 4)
	_pins_layer.add_child(_waypoint_pin)


func _bake_terrain_texture(terrain: Node) -> void:
	if _terrain_baked:
		return
	var img := Image.create(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGBA8)
	var has_h: bool = terrain != null and terrain.has_method("_get_height")
	var sample_step := (MAP_HALF * 2.0) / float(MAP_TEX_SIZE)
	for py in range(MAP_TEX_SIZE):
		var wz := -MAP_HALF + (float(py) + 0.5) * sample_step
		for px in range(MAP_TEX_SIZE):
			var wx := -MAP_HALF + (float(px) + 0.5) * sample_step
			var h: float = terrain._get_height(wx, wz) if has_h else 4.0
			var hx: float = terrain._get_height(wx + sample_step, wz) if has_h else h
			var hz: float = terrain._get_height(wx, wz + sample_step) if has_h else h
			var dx := (hx - h) / maxf(sample_step, 0.01)
			var dz := (hz - h) / maxf(sample_step, 0.01)
			var n := Vector3(-dx, 1.0, -dz).normalized()
			var shade := clampf(n.dot(Vector3(-0.45, 0.80, -0.38).normalized()) * 0.65 + 0.42, 0.42, 1.25)

			var col: Color
			if h < 11.0:
				col = Color(0.24, 0.46, 0.22).lerp(Color(0.36, 0.56, 0.24), clampf(h / 11.0, 0.0, 1.0))
			elif h < 26.0:
				col = Color(0.36, 0.56, 0.24).lerp(Color(0.46, 0.44, 0.28), clampf((h - 11.0) / 15.0, 0.0, 1.0))
			elif h < 42.0:
				col = Color(0.46, 0.44, 0.28).lerp(Color(0.52, 0.50, 0.52), clampf((h - 26.0) / 16.0, 0.0, 1.0))
			else:
				col = Color(0.52, 0.50, 0.52).lerp(Color(0.90, 0.92, 0.96), clampf((h - 42.0) / 14.0, 0.0, 1.0))

			# Faint brass grid lines every 100m
			if absf(fmod(absf(wx), 100.0)) < sample_step * 0.45 or absf(fmod(absf(wz), 100.0)) < sample_step * 0.45:
				col = col.lerp(Color(0.75, 0.68, 0.48), 0.14)

			img.set_pixel(px, py, Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
	_map_tex_rect.texture = ImageTexture.create_from_image(img)
	_terrain_baked = true


func open_map(terrain: Node, current_bf: Node3D, player_pos: Vector3, standalone: bool = false) -> void:
	_current_bonfire = current_bf
	_standalone_mode = standalone
	_selected_bonfire = null
	_bake_terrain_texture(terrain)
	_rebuild_pins_and_list(player_pos)
	_refresh_waypoint_pin()
	if _clear_wp_btn:
		_clear_wp_btn.visible = _waypoint_active
	visible = true


func _can_travel_to(bf: Node3D) -> bool:
	return bf != null and bf != _current_bonfire and bf.has_method("is_lit") and bf.is_lit()


func _rebuild_pins_and_list(player_pos: Vector3) -> void:
	for c in _pins_layer.get_children():
		c.queue_free()
	for c in _dest_list.get_children():
		c.queue_free()
	_pin_buttons.clear()
	_pin_rings.clear()

	# Landmark labels first (behind bonfire pins)
	for lm in LANDMARKS:
		var mp := _world_to_map(lm["pos"])
		var icon := "■" if lm["kind"] == "castle" else ("⌂" if lm["kind"] == "outpost" else "†")
		var col := Color(0.98, 0.86, 0.48) if lm["kind"] == "castle" else (Color(0.94, 0.90, 0.80) if lm["kind"] == "outpost" else Color(0.72, 0.88, 0.78))
		var lbl := Label.new()
		lbl.text = "%s %s" % [icon, String(lm["name"])]
		lbl.position = mp + Vector2(-42.0, -24.0)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", col)
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
		lbl.add_theme_constant_override("outline_size", 3)
		_pins_layer.add_child(lbl)

	# Bonfire pins across the whole map
	var bonfires := get_tree().get_nodes_in_group("bonfires")
	var lit_count := 0
	var first_travelable: Node3D = null
	for bf in bonfires:
		if not (bf is Node3D):
			continue
		var is_lit: bool = bf.has_method("is_lit") and bf.is_lit()
		var is_unlocked: bool = (not bf.has_method("is_unlocked")) or bf.is_unlocked()
		var is_here: bool = (bf == _current_bonfire)
		if is_lit:
			lit_count += 1
			if not is_here and first_travelable == null:
				first_travelable = bf

		var mp := _world_to_map(Vector2(bf.global_position.x, bf.global_position.z))
		# Soft pulse halo ring behind pin
		var ring := ColorRect.new()
		ring.size = Vector2(28, 28)
		ring.position = mp - Vector2(14, 14)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_here:
			ring.color = Color(0.35, 0.92, 1.0, 0.42)
		elif is_lit:
			ring.color = Color(1.0, 0.72, 0.16, 0.45)
		elif not is_unlocked:
			ring.color = Color(0.62, 0.34, 0.96, 0.34)
		else:
			ring.color = Color(0.55, 0.55, 0.55, 0.18)
		_pins_layer.add_child(ring)
		_pin_rings[bf] = ring

		var pin := Button.new()
		pin.size = Vector2(26, 26)
		pin.position = mp - Vector2(13, 13)
		pin.focus_mode = Control.FOCUS_NONE
		var p_style := StyleBoxFlat.new()
		p_style.corner_radius_top_left = 13
		p_style.corner_radius_top_right = 13
		p_style.corner_radius_bottom_left = 13
		p_style.corner_radius_bottom_right = 13
		p_style.border_width_left = 2
		p_style.border_width_top = 2
		p_style.border_width_right = 2
		p_style.border_width_bottom = 2
		if is_here:
			pin.text = "◉"
			p_style.bg_color = Color(0.14, 0.56, 0.72, 0.98)
			p_style.border_color = Color(0.84, 0.98, 1.0)
		elif is_lit:
			pin.text = "●"
			p_style.bg_color = Color(0.86, 0.46, 0.08, 0.98)
			p_style.border_color = Color(1.0, 0.94, 0.52)
		elif not is_unlocked:
			pin.text = "◆"
			p_style.bg_color = Color(0.32, 0.14, 0.54, 0.96)
			p_style.border_color = Color(0.76, 0.56, 1.0)
		else:
			pin.text = "○"
			p_style.bg_color = Color(0.22, 0.22, 0.22, 0.88)
			p_style.border_color = Color(0.68, 0.66, 0.60)
		pin.add_theme_stylebox_override("normal", p_style)
		pin.add_theme_stylebox_override("hover", p_style)
		pin.add_theme_stylebox_override("pressed", p_style)
		pin.add_theme_font_size_override("font_size", 12)
		pin.mouse_entered.connect(_select_bonfire.bind(bf))
		pin.pressed.connect(func():
			_select_bonfire(bf)
			if not _standalone_mode and _can_travel_to(bf):
				travel_requested.emit(bf)
			elif bf != _current_bonfire:
				_place_waypoint(Vector2(bf.global_position.x, bf.global_position.z), String(bf.display_name))
		)
		_pins_layer.add_child(pin)
		_pin_buttons[bf] = pin

		# Short bonfire name underneath each pin
		var nm_lbl := Label.new()
		nm_lbl.text = String(bf.display_name)
		nm_lbl.position = mp + Vector2(-46.0, 14.0)
		nm_lbl.add_theme_font_size_override("font_size", 10)
		nm_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56) if is_lit else (Color(0.82, 0.64, 1.0) if not is_unlocked else Color(0.76, 0.74, 0.70)))
		nm_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.96))
		nm_lbl.add_theme_constant_override("outline_size", 3)
		_pins_layer.add_child(nm_lbl)

		# Sidebar destination button (ONLY lit bonfires!)
		if is_lit:
			var db := Button.new()
			db.custom_minimum_size = Vector2(0, 32)
			db.text = "%s%s" % [String(bf.display_name), "  (Here)" if is_here else ""]
			db.disabled = is_here
			_style_btn(db)
			db.focus_entered.connect(_select_bonfire.bind(bf))
			db.mouse_entered.connect(_select_bonfire.bind(bf))
			db.pressed.connect(func():
				if _can_travel_to(bf):
					travel_requested.emit(bf)
			)
			_dest_list.add_child(db)

	# Player position arrow marker
	_player_marker = Label.new()
	_player_marker.text = "▲"
	_player_marker.position = _world_to_map(Vector2(player_pos.x, player_pos.z)) - Vector2(7.0, 10.0)
	_player_marker.add_theme_font_size_override("font_size", 14)
	_player_marker.add_theme_color_override("font_color", Color(0.32, 1.0, 0.46))
	_player_marker.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.04, 0.95))
	_player_marker.add_theme_constant_override("outline_size", 4)
	_pins_layer.add_child(_player_marker)

	_summary_label.text = (
		"%d / %d Bonfires Lit  •  Click anywhere to set destination" % [lit_count, bonfires.size()]
		if _standalone_mode
		else "%d / %d Bonfires Lit  •  Left-click gold = Travel  •  Right-click = Pin" % [lit_count, bonfires.size()]
	)
	if lit_count <= 1:
		var hint := Label.new()
		hint.text = "Explore the map and light more bonfires with [Y / E] to travel to them."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", Color(0.84, 0.78, 0.64))
		_dest_list.add_child(hint)

	if first_travelable:
		_select_bonfire(first_travelable)
	elif _current_bonfire:
		_select_bonfire(_current_bonfire)


func _select_bonfire(bf: Node3D) -> void:
	_selected_bonfire = bf
	if not bf:
		return
	var is_lit: bool = bf.has_method("is_lit") and bf.is_lit()
	var is_unlocked: bool = (not bf.has_method("is_unlocked")) or bf.is_unlocked()
	var is_here: bool = (bf == _current_bonfire)

	_sel_name_label.text = String(bf.display_name)
	if is_here:
		_sel_status_label.text = "● YOU ARE HERE\nCurrently resting at this bonfire."
		_sel_status_label.add_theme_color_override("font_color", Color(0.54, 0.94, 1.0))
		_travel_btn.text = "TRAVEL HERE"
		_travel_btn.disabled = true
	elif is_lit and not _standalone_mode:
		_sel_status_label.text = "★ READY TO TRAVEL\nClick flame or TRAVEL HERE (Right-click to pin)."
		_sel_status_label.add_theme_color_override("font_color", Color(0.68, 1.0, 0.56))
		_travel_btn.text = "TRAVEL HERE"
		_travel_btn.disabled = false
	elif is_lit and _standalone_mode:
		_sel_status_label.text = "★ LIT BONFIRE\nSet as destination or rest at a bonfire to travel."
		_sel_status_label.add_theme_color_override("font_color", Color(0.68, 1.0, 0.56))
		_travel_btn.text = "SET DESTINATION"
		_travel_btn.disabled = false
	elif not is_unlocked:
		var bt := String(bf.boss_lock_title) if "boss_lock_title" in bf else "a Guardian"
		_sel_status_label.text = "◆ BOSS SEALED\nDefeat %s to unlock." % bt
		_sel_status_label.add_theme_color_override("font_color", Color(0.80, 0.62, 1.0))
		_travel_btn.text = "SET DESTINATION"
		_travel_btn.disabled = false
	else:
		_sel_status_label.text = "○ UNLIT\nMark it as destination and press [Y / E] on arrival."
		_sel_status_label.add_theme_color_override("font_color", Color(0.80, 0.78, 0.72))
		_travel_btn.text = "SET DESTINATION"
		_travel_btn.disabled = false


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	var pulse := 0.72 + 0.28 * sin(_pulse_time * 5.0)
	for bf in _pin_rings.keys():
		var ring: ColorRect = _pin_rings[bf]
		if not ring:
			continue
		var selected: bool = (bf == _selected_bonfire)
		var is_lit: bool = bf.has_method("is_lit") and bf.is_lit()
		if selected:
			ring.modulate = Color(1.3, 1.3, 1.3, 0.95)
			ring.scale = Vector2.ONE * (1.2 + 0.18 * pulse)
			ring.pivot_offset = ring.size * 0.5
		elif is_lit:
			ring.modulate = Color(1.0, 1.0, 1.0, 0.55 + 0.35 * pulse)
			ring.scale = Vector2.ONE * (0.95 + 0.12 * pulse)
			ring.pivot_offset = ring.size * 0.5
		else:
			ring.modulate = Color(1.0, 1.0, 1.0, 0.65)
			ring.scale = Vector2.ONE
