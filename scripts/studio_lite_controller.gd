extends Node3D

const SETTINGS_PATH := "user://studio_lite_settings.json"
const SAVES_DIR := "user://saves"
const MODELS_DIR := "user://models"

var offline_mode: bool = true
var auto_save_enabled: bool = true
var auto_save_interval_sec: float = 120.0
var _auto_save_timer: float = 0.0

func _ready() -> void:
	_ensure_local_dirs()
	_load_settings()

func _process(delta: float) -> void:
	if auto_save_enabled:
		_auto_save_timer += delta
		if _auto_save_timer >= auto_save_interval_sec:
			_auto_save_timer = 0.0
			save_local_project("autosave")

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
