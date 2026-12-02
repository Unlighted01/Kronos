extends PanelContainer
const Wardrobe = preload("res://costumes/Wardrobe.gd")
var wardrobe: RefCounted
var rows: Dictionary = {}
var cancel: Button
var message: Label

func _ready() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = preload("res://desktop/WoodlandTheme.gd").PAPER
	paper.content_margin_left = 6
	paper.content_margin_right = 6
	add_theme_stylebox_override("panel", paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	message = Label.new()
	message.text = "Choose a little woodland outfit"
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(message)
	cancel = Button.new()
	cancel.text = "Cancel try-on"
	cancel.pressed.connect(wardrobe.cancel_preview)
	heading.add_child(cancel)
	for slot: String in Wardrobe.SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		column.add_child(row)
		var title := Label.new()
		title.text = {"head": "Hat", "neck": "Scarf", "body": "Coat"}[slot]
		title.custom_minimum_size.x = 36
		row.add_child(title)
		var picker := OptionButton.new()
		picker.add_item("None")
		picker.set_item_metadata(0, "")
		for id: String in Wardrobe.ITEMS:
			if Wardrobe.ITEMS[id].slot == slot:
				picker.add_item(Wardrobe.ITEMS[id].name + " · Owned " + str(int(wardrobe.data.owned[id])))
				picker.set_item_metadata(1, id)
				picker.set_item_disabled(1, int(wardrobe.data.owned[id]) == 0)
				picker.select(1 if wardrobe.data.equipped[slot] == id else 0)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(picker)
		var preview := Button.new()
		preview.text = "Try"
		preview.tooltip_text = "Preview on the Shiba without saving"
		preview.pressed.connect(func(): wardrobe.begin_preview(slot, str(picker.get_selected_metadata())))
		row.add_child(preview)
		var equip := Button.new()
		equip.text = "Equip"
		equip.pressed.connect(func(): wardrobe.equip(slot, str(picker.get_selected_metadata())))
		row.add_child(equip)
		var remove := Button.new()
		remove.text = "Remove"
		remove.pressed.connect(func():
			if wardrobe.equip(slot, ""): picker.select(0))
		row.add_child(remove)
		rows[slot] = {"picker": picker, "equip": equip, "remove": remove, "last": wardrobe.data.equipped[slot]}
		picker.item_selected.connect(func(_index: int): refresh())
	wardrobe.changed.connect(refresh)
	refresh()

func refresh() -> void:
	cancel.disabled = wardrobe.preview.is_empty()
	cancel.visible = not wardrobe.preview.is_empty()
	message.text = wardrobe.error if not wardrobe.error.is_empty() else "Trying it on" if not wardrobe.preview.is_empty() else "Choose a little woodland outfit"
	message.tooltip_text = message.text
	message.clip_text = true
	for slot: String in rows:
		var row: Dictionary = rows[slot]
		if row.last != wardrobe.data.equipped[slot]:
			row.picker.select(0 if wardrobe.data.equipped[slot] == "" else 1)
			row.last = wardrobe.data.equipped[slot]
		row.equip.disabled = wardrobe.read_only or wardrobe.data.equipped[slot] == str(row.picker.get_selected_metadata())
		row.remove.disabled = wardrobe.read_only or wardrobe.data.equipped[slot] == ""
