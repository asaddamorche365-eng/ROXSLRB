extends Control
# Full screen HUD layer and the shared top-row layout. Never blocks touches itself.
const VOICE_TOP := 78.0
const VOICE_HEIGHT := 52.0
const TITLE_WIDTH := 280.0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# top right buttons: slot 0 = Emote (edge), 1 = Fly, 2 = Pan
static func place_top_action(button: Button, slot: int) -> void:
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -174.0 - 160.0 * slot
	button.offset_right = -24.0 - 160.0 * slot
	button.offset_top = 24.0
	button.offset_bottom = 92.0
	button.add_theme_font_size_override("font_size", 28)

static func style_readout(label: Label, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
