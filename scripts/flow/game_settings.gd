class_name GameSettings extends RefCounted

const SECTION := "settings"

var volume := 0.8
var fullscreen := false
var xray_default := true


func to_config(config: ConfigFile) -> void:
	config.set_value(SECTION, "volume", volume)
	config.set_value(SECTION, "fullscreen", fullscreen)
	config.set_value(SECTION, "xray_default", xray_default)


func from_config(config: ConfigFile) -> void:
	volume = clampf(float(config.get_value(SECTION, "volume", volume)), 0.0, 1.0)
	fullscreen = bool(config.get_value(SECTION, "fullscreen", fullscreen))
	xray_default = bool(config.get_value(SECTION, "xray_default", xray_default))
