extends RefCounted
const INK := Color("443c2c")
const PAPER := Color("f4edda")
const MOSS := Color("4e6541")

static func panel(color := PAPER, radius := 8, margin := 6.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

static func make(font_size := 12) -> Theme:
	var theme_value := Theme.new()
	theme_value.default_font_size = font_size
	theme_value.set_color("font_color", "Label", INK)
	for kind: String in ["Button", "OptionButton"]:
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var color := Color("e8ddbf") if state == "hover" else Color("d9cba5") if state == "pressed" else Color("e6dfcd") if state == "disabled" else PAPER
			var style := panel(color, 6, 7)
			if state == "focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = MOSS
				style.set_border_width_all(2)
			theme_value.set_stylebox(state, kind, style)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			theme_value.set_color(state, kind, INK)
		theme_value.set_color("font_disabled_color", kind, Color("6b614c"))
		theme_value.set_color("icon_normal_color", kind, INK)
		theme_value.set_color("icon_hover_color", kind, INK)
		theme_value.set_color("icon_pressed_color", kind, INK)
	theme_value.set_stylebox("panel", "PopupMenu", panel())
	theme_value.set_stylebox("hover", "PopupMenu", panel(Color("e1d5b4")))
	theme_value.set_color("font_color", "PopupMenu", INK)
	theme_value.set_color("font_hover_color", "PopupMenu", INK)
	theme_value.set_stylebox("panel", "TooltipPanel", panel())
	theme_value.set_color("font_color", "TooltipLabel", INK)
	var caret := Image.new()
	caret.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="6"><path d="M1 1L5 5L9 1" fill="none" stroke="#443c2c" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>')
	theme_value.set_icon("arrow", "OptionButton", ImageTexture.create_from_image(caret))
	return theme_value

static func primary(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, panel(MOSS if state == "normal" else Color("3c5031"), 6, 10))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color("fff9e8"))
