extends Node
# Tiny key/value store in user://save.cfg (login token, username, settings).

const PATH := "user://save.cfg"
var _cfg := ConfigFile.new()

func _ready() -> void:
	_cfg.load(PATH)

func get_value(key: String, default: Variant = null) -> Variant:
	return _cfg.get_value("main", key, default)

func set_value(key: String, value: Variant) -> void:
	_cfg.set_value("main", key, value)
	_cfg.save(PATH)

func clear() -> void:
	_cfg.clear()
	_cfg.save(PATH)
