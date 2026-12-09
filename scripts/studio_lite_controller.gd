extends Node3D

const SETTINGS_PATH := "user://studio_lite_settings.json"
const SAVES_DIR := "user://saves"
const MODELS_DIR := "user://models"

const SPLASH_BG := Color("#121316")
const SURFACE_DARK := Color("#1E2025")
const SURFACE_PANEL := Color("#252830")
const BORDER_SUBTLE := Color("#343842")
const ACCENT_BLUE := Color("#00A2FF")
const ACCENT_BLUE_HOVER := Color("#1AB0FF")
const TEXT_PRIMARY := Color("#F2F4F8")
const TEXT_MUTED := Color("#9AA3B2")
const LOG_INFO := Color("#56B6FF")
const LOG_WARN := Color("#F5C242")
const LOG_ERR := Color("#FF6B6B")

var offline_mode: bool = true
var auto_save_enabled: bool = true
var auto_save_interval_sec: float = 120.0
var is_playtesting: bool = false
var is_paused: bool = false
var active_tab: String = "Home"
var active_dock: String = "Explorer"
var _auto_save_timer: float = 0.0
var _splash_progress: float = 0.0
var _splash_done: bool = false
var _selected_part_name: String = "PhysicsPart"
var _log_entries: Array[String] = []
var _spawn_counter: int = 1

var _splash_overlay: ColorRect
var _progress_bar: ProgressBar
var _status_label: Label
var _hud_root: Control
var _dock_title: Label
var _explorer_list: ItemList
var _props_list: ItemList
var _output_box: RichTextLabel
var _playtest_btn: Button
var _pause_btn: Button
var _step_btn: Button
var _prop_toggle_btn: Button
var _prop_scale_btn: Button
var _tab_buttons: Dictionary = {}
var _dock_buttons: Dictionary = {}

func _ready() -> void:
	Engine.max_fps = 60
	_ensure_local_dirs()
	_load_settings()
	_build_studio_ui()
	_refresh_explorer()
	_refresh_properties()
	_append_log("Studio Lite initialized in offline mode.", "info")

func _process(delta: float) -> void:
	if not _splash_done:
		_splash_progress = minf(1.0, _splash_progress + delta * 0.85)
		if _progress_bar != null:
			_progress_bar.value = _splash_progress * 100.0
		if _status_label != null:
			if _splash_progress < 0.35:
				_status_label.text = "Initializing Studio environment..."
			elif _splash_progress < 0.72:
				_status_label.text = "Loading DataModel, Explorer & Output..."
			else:
				_status_label.text = "Ready"
		if _splash_progress >= 1.0:
			_splash_done = true
			if _splash_overlay != null:
				_splash_overlay.visible = false
			if _hud_root != null:
				_hud_root.visible = true
			_append_log("Workspace ready.", "info")
		return

	if auto_save_enabled:
		_auto_save_timer += delta
		if _auto_save_timer >= auto_save_interval_sec:
			_auto_save_timer = 0.0
			save_local_project("autosave")

func _build_studio_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StudioUILayer"
	add_child(layer)

	_splash_overlay = ColorRect.new()
	_splash_overlay.color = SPLASH_BG
	_splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_splash_overlay)

	var splash_center := CenterContainer.new()
	splash_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.add_child(splash_center)

	var splash_box := VBoxContainer.new()
	splash_box.custom_minimum_size = Vector2(360, 0)
	splash_box.add_theme_constant_override("separation", 14)
	splash_center.add_child(splash_box)

	var logo_frame := ColorRect.new()
	logo_frame.custom_minimum_size = Vector2(84, 84)
	logo_frame.color = SURFACE_PANEL
	var logo_wrap := CenterContainer.new()
	logo_wrap.add_child(logo_frame)
	splash_box.add_child(logo_wrap)

	var logo_mark := Label.new()
	logo_mark.text = "S"
	logo_mark.add_theme_color_override("font_color", ACCENT_BLUE)
	logo_mark.add_theme_font_size_override("font_size", 42)
	logo_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_frame.add_child(logo_mark)

	var title_lbl := Label.new()
	title_lbl.text = "STUDIO LITE"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
	title_lbl.add_theme_font_size_override("font_size", 22)
	splash_box.add_child(title_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(340, 12)
	splash_box.add_child(_progress_bar)

	_status_label = Label.new()
	_status_label.text = "Loading Studio..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", TEXT_MUTED)
	_status_label.add_theme_font_size_override("font_size", 13)
	splash_box.add_child(_status_label)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.visible = false
	layer.add_child(_hud_root)

	# Top mezzanine + ribbon bar
	var top_bar := ColorRect.new()
	top_bar.color = SURFACE_DARK
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, 76)
	_hud_root.add_child(top_bar)

	var top_vbox := VBoxContainer.new()
	top_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_vbox.add_theme_constant_override("separation", 4)
	top_bar.add_child(top_vbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	top_vbox.add_child(tab_row)

	var badge := Label.new()
	badge.text = "  [S] Studio Lite"
	badge.add_theme_color_override("font_color", ACCENT_BLUE_HOVER)
	tab_row.add_child(badge)

	for tab_name in ["Home", "Model", "UI", "Script"]:
		var tb := Button.new()
		tb.text = tab_name
		tb.toggle_mode = true
		tb.button_pressed = (tab_name == active_tab)
		tb.pressed.connect(_on_tab_selected.bind(tab_name))
		tab_row.add_child(tb)
		_tab_buttons[tab_name] = tb

	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 6)
	top_vbox.add_child(tool_row)

	var spacer := Label.new()
	spacer.text = "  "
	tool_row.add_child(spacer)

	_playtest_btn = Button.new()
	_playtest_btn.text = "Play"
	_playtest_btn.pressed.connect(_on_playtest_pressed)
	tool_row.add_child(_playtest_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "Pause"
	_pause_btn.pressed.connect(_on_pause_pressed)
	tool_row.add_child(_pause_btn)

	_step_btn = Button.new()
	_step_btn.text = "Step"
	_step_btn.pressed.connect(_on_step_pressed)
	tool_row.add_child(_step_btn)

	var spawn_btn := Button.new()
	spawn_btn.text = "+ Part"
	spawn_btn.pressed.connect(_on_spawn_part_pressed)
	tool_row.add_child(spawn_btn)

	_prop_toggle_btn = Button.new()
	_prop_toggle_btn.text = "Anchor"
	_prop_toggle_btn.pressed.connect(_on_toggle_anchor_pressed)
	tool_row.add_child(_prop_toggle_btn)

	_prop_scale_btn = Button.new()
	_prop_scale_btn.text = "Scale+"
	_prop_scale_btn.pressed.connect(_on_scale_part_pressed)
	tool_row.add_child(_prop_scale_btn)

	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.pressed.connect(_on_save_pressed)
	tool_row.add_child(save_btn)

	# Left docked panel (Explorer / Properties)
	var left_panel := ColorRect.new()
	left_panel.color = SURFACE_PANEL
	left_panel.position = Vector2(0, 78)
	left_panel.size = Vector2(230, 310)
	_hud_root.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	left_panel.add_child(left_vbox)

	var dock_switch_row := HBoxContainer.new()
	dock_switch_row.add_theme_constant_override("separation", 4)
	left_vbox.add_child(dock_switch_row)

	for d_name in ["Explorer", "Properties"]:
		var db := Button.new()
		db.text = d_name
		db.toggle_mode = true
		db.button_pressed = (d_name == active_dock)
		db.pressed.connect(_on_dock_selected.bind(d_name))
		dock_switch_row.add_child(db)
		_dock_buttons[d_name] = db

	_dock_title = Label.new()
	_dock_title.text = "  Explorer"
	_dock_title.add_theme_color_override("font_color", TEXT_PRIMARY)
	left_vbox.add_child(_dock_title)

	_explorer_list = ItemList.new()
	_explorer_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_explorer_list.item_selected.connect(_on_explorer_item_selected)
	left_vbox.add_child(_explorer_list)

	_props_list = ItemList.new()
	_props_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_props_list.visible = false
	left_vbox.add_child(_props_list)

	# Bottom Output dock
	var output_panel := ColorRect.new()
	output_panel.color = SURFACE_DARK
	output_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	output_panel.custom_minimum_size = Vector2(0, 128)
	_hud_root.add_child(output_panel)

	var out_vbox := VBoxContainer.new()
	out_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	output_panel.add_child(out_vbox)

	var out_hdr := HBoxContainer.new()
	out_vbox.add_child(out_hdr)

	var out_lbl := Label.new()
	out_lbl.text = "  Output"
	out_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
	out_hdr.add_child(out_lbl)

	var clear_btn := Button.new()
	clear_btn.text = "Clear"
	clear_btn.pressed.connect(_on_clear_output_pressed)
	out_hdr.add_child(clear_btn)

	_output_box = RichTextLabel.new()
	_output_box.bbcode_enabled = true
	_output_box.scroll_following = true
	_output_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output_box.add_theme_color_override("default_color", TEXT_MUTED)
	out_vbox.add_child(_output_box)

func _on_tab_selected(tab_name: String) -> void:
	active_tab = tab_name
	for k in _tab_buttons.keys():
		var b: Button = _tab_buttons[k]
		b.button_pressed = (k == tab_name)
	_append_log("Switched ribbon tab to %s." % tab_name, "info")

func _on_dock_selected(dock_name: String) -> void:
	active_dock = dock_name
	for k in _dock_buttons.keys():
		var b: Button = _dock_buttons[k]
		b.button_pressed = (k == dock_name)
	if _dock_title != null:
		_dock_title.text = "  %s" % dock_name
	if _explorer_list != null:
		_explorer_list.visible = (dock_name == "Explorer")
	if _props_list != null:
		_props_list.visible = (dock_name == "Properties")
	_refresh_properties()

func _on_playtest_pressed() -> void:
	is_playtesting = not is_playtesting
	is_paused = false
	get_tree().paused = false
	if _playtest_btn != null:
		_playtest_btn.text = "Stop" if is_playtesting else "Play"
	if _pause_btn != null:
		_pause_btn.text = "Pause"
	if is_playtesting:
		_append_log("Playtest started (Client/Server simulation).", "info")
	else:
		_append_log("Playtest stopped.", "info")
	_refresh_properties()

func _on_pause_pressed() -> void:
	if not is_playtesting:
		_append_log("Start Play before pausing simulation.", "warn")
		return
	is_paused = not is_paused
	get_tree().paused = is_paused
	if _pause_btn != null:
		_pause_btn.text = "Resume" if is_paused else "Pause"
	_append_log("Playtest %s." % ("paused" if is_paused else "resumed"), "info")

func _on_step_pressed() -> void:
	_append_log("Stepped simulation frame (1/60s).", "info")

func _refresh_explorer() -> void:
	if _explorer_list == null:
		return
	_explorer_list.clear()
	for child in get_children():
		if child is StaticBody3D or child is RigidBody3D:
			_explorer_list.add_item(child.name)
	_refresh_properties()

func _refresh_properties() -> void:
	if _props_list == null:
		return
	_props_list.clear()
	var target := get_node_or_null(NodePath(_selected_part_name))
	if target == null:
		_props_list.add_item("Name: %s" % _selected_part_name)
		return
	_props_list.add_item("Name: %s" % target.name)
	_props_list.add_item("ClassName: %s" % target.get_class())
	if target is RigidBody3D:
		_props_list.add_item("Anchored: %s" % str(target.freeze))
	else:
		_props_list.add_item("Anchored: true")
	if target is Node3D:
		var pos: Vector3 = target.position
		var scl: Vector3 = target.scale
		_props_list.add_item("Position: (%.1f, %.1f, %.1f)" % [pos.x, pos.y, pos.z])
		_props_list.add_item("Scale: (%.1f, %.1f, %.1f)" % [scl.x, scl.y, scl.z])

func _on_explorer_item_selected(index: int) -> void:
	if _explorer_list == null or index < 0:
		return
	_selected_part_name = _explorer_list.get_item_text(index)
	_refresh_properties()
	_append_log("Selected %s." % _selected_part_name, "info")

func _on_spawn_part_pressed() -> void:
	var part := RigidBody3D.new()
	part.name = "Part_%d" % _spawn_counter
	_spawn_counter += 1
	part.position = Vector3(randf_range(-3.0, 3.0), 6.0, randf_range(-3.0, 3.0))

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(1.5, 1.5, 1.5)
	mesh_inst.mesh = box_mesh
	part.add_child(mesh_inst)

	var col_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.5, 1.5, 1.5)
	col_shape.shape = box_shape
	part.add_child(col_shape)

	add_child(part)
	_selected_part_name = part.name
	_refresh_explorer()
	_append_log("Inserted %s into Workspace." % part.name, "info")

func _on_toggle_anchor_pressed() -> void:
	var target := get_node_or_null(NodePath(_selected_part_name))
	if target is RigidBody3D:
		target.freeze = not target.freeze
		_refresh_properties()
		_append_log("%s Anchored = %s" % [target.name, str(target.freeze)], "info")
	else:
		_append_log("Select a RigidBody3D part to toggle Anchored.", "warn")

func _on_scale_part_pressed() -> void:
	var target := get_node_or_null(NodePath(_selected_part_name))
	if target is Node3D:
		target.scale = target.scale * 1.15
		_refresh_properties()
		_append_log("Scaled %s." % target.name, "info")

func _on_save_pressed() -> void:
	if save_local_project("manual_save"):
		_append_log("Saved local place snapshot to user://saves/manual_save.json", "info")
	else:
		_append_log("Failed to save local place snapshot.", "err")

func _on_clear_output_pressed() -> void:
	_log_entries.clear()
	if _output_box != null:
		_output_box.clear()

func _append_log(message: String, level: String) -> void:
	var hex := "#9AA3B2"
	if level == "info":
		hex = "#56B6FF"
	elif level == "warn":
		hex = "#F5C242"
	elif level == "err":
		hex = "#FF6B6B"
	var line := "[color=%s][%s] %s[/color]" % [hex, level.to_upper(), message]
	_log_entries.append(line)
	if _output_box != null:
		_output_box.append_text(line + "\n")

func _ensure_local_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MODELS_DIR))

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		_save_settings()
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		offline_mode = bool(parsed.get("offline_mode", true))
		auto_save_enabled = bool(parsed.get("auto_save_enabled", true))
		auto_save_interval_sec = maxf(15.0, float(parsed.get("auto_save_interval_sec", 120.0)))

func _save_settings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"offline_mode": offline_mode,
		"auto_save_enabled": auto_save_enabled,
		"auto_save_interval_sec": auto_save_interval_sec,
	}, "\t"))

func set_offline_mode(enabled: bool) -> void:
	offline_mode = enabled
	_save_settings()

func set_auto_save(enabled: bool, interval_sec: float = 120.0) -> void:
	auto_save_enabled = enabled
	auto_save_interval_sec = maxf(15.0, interval_sec)
	_save_settings()

func save_local_project(slot_name: String = "manual_save") -> bool:
	_ensure_local_dirs()
	var safe_name := slot_name.strip_edges()
	if safe_name.is_empty():
		safe_name = "manual_save"
	var target_path := "%s/%s.json" % [SAVES_DIR, safe_name]
	var file := FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		return false
	var payload := {
		"timestamp_unix": Time.get_unix_time_from_system(),
		"offline_mode": offline_mode,
		"auto_save_enabled": auto_save_enabled,
		"parts": [
			{"name": "Baseplate", "anchored": true},
			{"name": "PhysicsPart", "anchored": false},
		]
	}
	file.store_string(JSON.stringify(payload, "\t"))
	return true
