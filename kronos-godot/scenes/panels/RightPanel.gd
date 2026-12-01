extends PanelContainer
class_name RightPanel

## Right Panel for Kronos Desktop Workspace.
## Handles Pet Vitals ([VITALS]), Inventory Bag ([BAG] with Feed/Equip/Decor actions),
## and Workspace Settings & Audio Controls ([CONFIG]).

# ==============================================================================
# 🎛️ NODE REFERENCES
# ==============================================================================
@onready var title_label: Label = $VBox/Header/HBox/Title
@onready var close_btn: Button = $VBox/Header/HBox/CloseButton
@onready var tab_container: TabContainer = $VBox/TabContainer
@onready var tab_bar_scroll: ScrollContainer = $VBox/TabBarScroll
@onready var tab_vitals_btn: Button = $VBox/TabBarScroll/TabHBox/TabVitalsBtn
@onready var tab_bag_btn: Button = $VBox/TabBarScroll/TabHBox/TabBagBtn
@onready var tab_config_btn: Button = $VBox/TabBarScroll/TabHBox/TabConfigBtn

@onready var pet_prev_btn: Button = $VBox/PetSelectorHBox/PetPrevBtn
@onready var pet_next_btn: Button = $VBox/PetSelectorHBox/PetNextBtn
@onready var pet_name_lbl: Label = $VBox/PetSelectorHBox/PetNameLbl

# Vitals Tab References
@onready var vitals_lvl_badge: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/HeaderCard/HBox/LevelBadge
@onready var vitals_coins_badge: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/HeaderCard/HBox/CoinsBadge
@onready var exp_label: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/ExpCard/VBox/HBox/ExpLabel
@onready var exp_bar: ProgressBar = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/ExpCard/VBox/ExpBar
@onready var kp_label: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/KpCard/HBox/KpLabel
@onready var energy_val_label: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/EnergyCard/VBox/HBox/EnergyValLabel
@onready var energy_buff_badge: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/EnergyCard/VBox/HBox/BuffBadge
@onready var energy_bar: ProgressBar = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/EnergyCard/VBox/EnergyBar
@onready var joy_val_label: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/JoyCard/VBox/HBox/JoyValLabel
@onready var joy_bar: ProgressBar = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/JoyCard/VBox/JoyBar
@onready var friendship_hearts_label: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/FriendshipCard/VBox/HBox/FriendshipHearts
@onready var friendship_bar: ProgressBar = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/FriendshipCard/VBox/FriendshipBar
@onready var streak_badge: Label = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/StreakCard/StreakLabel
@onready var call_pet_btn: Button = $VBox/TabContainer/VITALS/ScrollContainer/VitalsVBox/CallPetCard/CallPetBtn

# Bag Tab References
@onready var bag_list_vbox: VBoxContainer = $VBox/TabContainer/BAG/ScrollContainer/BagVBox

# Audio & Alerts References
@onready var master_slider: HSlider = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/MasterRow/MasterSlider
@onready var mute_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/MasterRow/MuteBtn
@onready var ambience_slider: HSlider = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/AmbienceRow/AmbienceSlider
@onready var ambience_toggle_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/AmbienceRow/AmbienceToggleBtn
@onready var sfx_slider: HSlider = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/SfxRow/SfxSlider
@onready var test_sfx_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/SfxRow/TestSfxBtn
@onready var timer_notif_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/NotifsRow/TimerNotifBtn
@onready var pet_nudge_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AudioCard/VBox/NotifsRow/PetNudgeBtn

# Config Tab UI references
@onready var scale_dropdown: OptionButton = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/ScaleCard/VBox/ScaleDropdown
@onready var pin_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/PinCard/VBox/PinButton
@onready var work_time_input: LineEdit = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/TimerCard/VBox/Grid/WorkVBox/WorkTimeInput
@onready var break_time_input: LineEdit = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/TimerCard/VBox/Grid/BreakVBox/BreakTimeInput
@onready var cycle_input: LineEdit = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/TimerCard/VBox/Grid/CycleVBox/CycleInput
@onready var mode_toggle_btn: OptionButton = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/TimerCard/VBox/ModeRow/ModeToggleBtn
@onready var apply_timer_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/TimerCard/VBox/ApplyTimerBtn

# AI BYOK Config References
@onready var ai_provider_dropdown: OptionButton = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/ProviderRow/ProviderDropdown
@onready var ai_key_input: LineEdit = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/KeyRow/KeyInput
@onready var ai_key_toggle_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/KeyRow/KeyToggleBtn
@onready var ai_help_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/AIHeaderRow/AIHelpBtn
@onready var ai_test_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/TestRow/TestAIBtn
@onready var ai_status_lbl: Label = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/AICard/VBox/AIStatusLbl

@onready var manual_save_btn: Button = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/SaveCard/VBox/ManualSaveBtn
@onready var save_status_label: Label = $VBox/TabContainer/CONFIG/ScrollContainer/ConfigVBox/SaveCard/VBox/SaveStatusLabel

# ==============================================================================
# 📊 INTERNAL STATE
# ==============================================================================
var _current_scale_preset: float = 1.25
var _pet_target_modal: PanelContainer = null

# ==============================================================================
# ⚙️ LIFECYCLE
# ==============================================================================
func _ready() -> void:
	if pet_prev_btn:
		pet_prev_btn.pressed.connect(func(): _cycle_active_pet(-1))
	if pet_next_btn:
		pet_next_btn.pressed.connect(func(): _cycle_active_pet(1))

	if TimerEngine and mode_toggle_btn:
		mode_toggle_btn.selected = TimerEngine.current_mode
		
	if tab_container:
		tab_container.tab_changed.connect(_on_tab_changed)
		
	_connect_ui_signals()
	_connect_event_bus()
	
	# Initial UI updates
	_update_pet_selector_header()
	_refresh_vitals_tab()
	_refresh_bag_tab()
	_refresh_config_ui()
	_on_tab_changed(0)
	_bind_all_tactile_buttons()

func _connect_ui_signals() -> void:
	if close_btn:
		close_btn.pressed.connect(_on_close_pressed)
		
	if tab_bar_scroll:
		tab_bar_scroll.gui_input.connect(_on_tab_bar_gui_input)
		
	if tab_vitals_btn:
		tab_vitals_btn.pressed.connect(func(): _switch_tab(0))
	if tab_bag_btn:
		tab_bag_btn.pressed.connect(func(): _switch_tab(1))
	if tab_config_btn:
		tab_config_btn.pressed.connect(func(): _switch_tab(2))
		
	# Audio & Notification Controls
	if master_slider:
		master_slider.value_changed.connect(func(v): GameState.set_audio_setting("master_volume", v))
	if mute_btn:
		mute_btn.pressed.connect(_on_mute_toggled)
	if ambience_slider:
		ambience_slider.value_changed.connect(func(v): GameState.set_audio_setting("ambience_volume", v))
	if ambience_toggle_btn:
		ambience_toggle_btn.pressed.connect(_on_ambience_toggled)
	if sfx_slider:
		sfx_slider.value_changed.connect(func(v): GameState.set_audio_setting("sfx_volume", v))
	if test_sfx_btn:
		test_sfx_btn.pressed.connect(func():
			if AudioManager:
				AudioManager.play_sfx("bell")
		)
	if timer_notif_btn:
		timer_notif_btn.pressed.connect(_on_timer_notifs_toggled)
	if pet_nudge_btn:
		pet_nudge_btn.pressed.connect(_on_pet_nudges_toggled)

	if scale_dropdown:
		scale_dropdown.item_selected.connect(_on_scale_dropdown_selected)
		
	if pin_btn:
		pin_btn.pressed.connect(_on_pin_toggle_pressed)
		
	if apply_timer_btn:
		apply_timer_btn.pressed.connect(_on_apply_timers_pressed)
		
	if manual_save_btn:
		manual_save_btn.pressed.connect(_on_manual_save_pressed)
		
	if call_pet_btn:
		call_pet_btn.pressed.connect(_on_call_pet_pressed)

	# AI BYOK Signals
	if ai_provider_dropdown:
		ai_provider_dropdown.item_selected.connect(_on_ai_provider_selected)
	if ai_key_input:
		ai_key_input.text_changed.connect(_on_ai_key_changed)
	if ai_key_toggle_btn:
		ai_key_toggle_btn.pressed.connect(_on_ai_key_toggle_pressed)
	if ai_help_btn:
		ai_help_btn.pressed.connect(_on_ai_help_pressed)
	if ai_test_btn:
		ai_test_btn.pressed.connect(_on_ai_test_pressed)

func _connect_event_bus() -> void:
	EventBus.exp_changed.connect(_on_exp_changed)
	EventBus.active_pet_selected.connect(_on_active_pet_selected)
	EventBus.pet_list_changed.connect(_on_pet_list_changed)

	EventBus.level_up.connect(_on_level_up)
	EventBus.energy_changed.connect(_on_energy_changed)
	EventBus.joy_changed.connect(_on_joy_changed)
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.knowledge_points_changed.connect(_on_kp_changed)
	EventBus.streak_changed.connect(_on_streak_changed)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.item_used.connect(_on_item_used)
	EventBus.cosmetic_equipped.connect(_on_cosmetic_equipped)
	EventBus.cosmetic_unequipped.connect(_on_cosmetic_unequipped)
	EventBus.decor_placed.connect(func(_i, _r, _p): _refresh_bag_tab())
	EventBus.session_completed.connect(_on_session_completed)
	EventBus.audio_settings_changed.connect(_refresh_audio_ui)
	EventBus.room_changed.connect(func(_r): _refresh_vitals_tab())
	EventBus.pet_room_changed.connect(func(_r): _refresh_vitals_tab())
	EventBus.pet_called.connect(func(_r): _refresh_vitals_tab())
	EventBus.window_scale_changed.connect(_on_window_scale_changed)
	EventBus.window_pin_toggled.connect(_on_window_pin_toggled)
	EventBus.save_completed.connect(_on_save_completed)
	EventBus.affection_changed.connect(func(_p, _l, _x, _d): _refresh_vitals_tab())

func _switch_tab(idx: int) -> void:
	if AudioManager:
		AudioManager.play_sfx("click")
	if tab_container:
		tab_container.current_tab = idx
	_on_tab_changed(idx)

func _on_tab_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			if tab_bar_scroll:
				tab_bar_scroll.scroll_horizontal -= 35
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			if tab_bar_scroll:
				tab_bar_scroll.scroll_horizontal += 35
			get_viewport().set_input_as_handled()

func _on_tab_changed(tab_idx: int) -> void:
	if not title_label:
		return
	match tab_idx:
		0: title_label.text = "◈ VITALS"
		1: title_label.text = "◈ SATCHEL"
		2: title_label.text = "◈ SANCTUM CONFIG"
		
	var buttons: Array = [tab_vitals_btn, tab_bag_btn, tab_config_btn]
	for i in range(buttons.size()):
		var btn: Button = buttons[i]
		if btn:
			btn.modulate = Color(0.31, 0.82, 0.91) if i == tab_idx else Color(0.7, 0.7, 0.7, 0.8)

# ==============================================================================
# 📊 TAB 1: VITALS
# ==============================================================================
func _refresh_vitals_tab() -> void:
	if not GameState:
		return
		
	# Level & Coins badges
	if vitals_lvl_badge:
		vitals_lvl_badge.text = "LVL %d" % GameState.level
	if vitals_coins_badge:
		vitals_coins_badge.text = "%d G" % GameState.coins
		
	# EXP Bar
	var req_exp: int = GameState.get_exp_required_for_level(GameState.level)
	if exp_label:
		exp_label.text = "%d / %d" % [GameState.exp, req_exp]
	if exp_bar:
		exp_bar.max_value = float(req_exp)
		exp_bar.value = float(GameState.exp)
		
	# Knowledge Points
	if kp_label:
		kp_label.text = "%d KP" % GameState.knowledge_points
		
	# Energy Bar & Buff Badge
	var is_buffed: bool = GameState.is_energy_buffed()
	if energy_val_label:
		energy_val_label.text = "%d%%" % int(round(GameState.get_active_energy()))
	if energy_buff_badge:
		energy_buff_badge.visible = is_buffed
	if energy_bar:
		energy_bar.max_value = GameState.MAX_ENERGY
		energy_bar.value = GameState.get_active_energy()
		energy_bar.modulate = Color(0.3, 1.0, 0.4) if is_buffed else Color(0.96, 0.62, 0.04)
		
	# Joy Bar
	if joy_val_label:
		joy_val_label.text = "%d%%" % int(round(GameState.get_active_joy()))
	if joy_bar:
		joy_bar.max_value = GameState.MAX_JOY
		joy_bar.value = GameState.get_active_joy()
		
	# Friendship / Affection
	var pet = GameState.active_pets[GameState.selected_pet_index] if GameState.selected_pet_index < GameState.active_pets.size() else null
	var pet_id: String = pet.get("id", "pet_shiba") if pet else "pet_shiba"
	var aff: Dictionary = GameState.get_pet_affection(pet_id)
	var affection_lvl: int = aff.get("level", 1)
	var affection_exp: int = aff.get("xp", 0)
	var req_aff_exp: int = aff.get("max_xp", 50)
	
	if friendship_hearts_label:
		var hearts_str: String = ""
		for h in range(min(5, affection_lvl)):
			hearts_str += "♥ "
		friendship_hearts_label.text = hearts_str + "Lv.%d" % affection_lvl
		
	if friendship_bar:
		friendship_bar.max_value = float(req_aff_exp)
		friendship_bar.value = float(affection_exp)
		
	# Streak
	if streak_badge:
		streak_badge.text = "%d SESSIONS" % GameState.streak
		
	# Call Companion Button State
	if call_pet_btn:
		var sel_idx: int = GameState.selected_pet_index
		var is_outside: bool = GameState.is_pet_outside(sel_idx)
		if is_outside:
			var rem: float = GameState.get_pet_expedition_remaining(sel_idx)
			var mins: int = int(rem / 60.0)
			var secs: int = int(rem) % 60
			call_pet_btn.text = "🌿 OUTSIDE (%02d:%02d) - WHISTLE" % [mins, secs]
			call_pet_btn.disabled = false
			call_pet_btn.modulate = Color(0.95, 0.78, 0.25)
		else:
			var in_view: bool = (GameState.active_pets[sel_idx].get("room", "") == GameState.active_view_room) if sel_idx < GameState.active_pets.size() else true
			if in_view:
				call_pet_btn.text = "🐾 COMPANION IS HERE"
				call_pet_btn.disabled = true
				call_pet_btn.modulate = Color(0.6, 0.8, 0.6, 0.7)
			else:
				var pet_r: String = GameState.active_pets[sel_idx].get("room", "room_bedroom") if sel_idx < GameState.active_pets.size() else "room_bedroom"
				var r_name: String = GameState.ITEM_DEFINITIONS.get(pet_r, {}).get("name", "Another Room")
				call_pet_btn.text = "🏃 FETCH TO HERE (In %s)" % r_name
				call_pet_btn.disabled = false
				call_pet_btn.modulate = Color(0.31, 0.82, 0.91)

func _on_call_pet_pressed() -> void:
	if not GameState:
		return
	var sel_idx: int = GameState.selected_pet_index
	if GameState.is_pet_outside(sel_idx):
		# Whistle inside early!
		GameState.recall_pet_from_outside(sel_idx)
		if AudioManager:
			AudioManager.play_sfx("bell")
		if NotificationManager:
			NotificationManager.show_toast("🔔 Whistled companion inside from stroll!", NotificationManager.ToastType.SUCCESS)
		_refresh_vitals_tab()
		return
		
	var cur_view: String = GameState.active_view_room
	var cur_name: String = GameState.ITEM_DEFINITIONS.get(cur_view, {}).get("name", "this room")
	
	# If other pets are in the current room, dispatch one to fetch!
	var in_room_fetcher: int = -1
	for i in range(GameState.active_pets.size()):
		if i != sel_idx and GameState.active_pets[i].get("room", "") == cur_view and not GameState.active_pets[i].get("is_outside", false):
			in_room_fetcher = i
			break
			
	if in_room_fetcher != -1:
		GameState.send_pet_to_fetch(in_room_fetcher, sel_idx)
		if AudioManager:
			AudioManager.play_sfx("chirp")
		if NotificationManager:
			var fetcher_name: String = GameState.active_pets[in_room_fetcher].get("name", "Companion")
			var target_name: String = GameState.active_pets[sel_idx].get("name", "friend")
			NotificationManager.show_toast("🐾 %s went to fetch %s!" % [fetcher_name, target_name], NotificationManager.ToastType.INFO)
	else:
		GameState.call_pet_to_view()
		if AudioManager:
			AudioManager.play_sfx("bell")
		if NotificationManager:
			NotificationManager.show_toast("🔔 Called your companion to the %s!" % cur_name, NotificationManager.ToastType.SUCCESS)
	_refresh_vitals_tab()

# ==============================================================================
# 🎒 TAB 2: INVENTORY BAG
# ==============================================================================
func _refresh_bag_tab() -> void:
	if not bag_list_vbox or not GameState:
		return
		
	for child in bag_list_vbox.get_children():
		child.queue_free()
		
	var inv: Array[Dictionary] = GameState.inventory
	
	if inv.is_empty():
		var empty_card: PanelContainer = PanelContainer.new()
		empty_card.custom_minimum_size = Vector2(0, 50)
		empty_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		var center: CenterContainer = CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_card.add_child(center)
		
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "BAG IS EMPTY\nVisit Shop (Left Panel)!"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 8)
		empty_lbl.modulate = Color(0.58, 0.64, 0.72)
		center.add_child(empty_lbl)
		
		bag_list_vbox.add_child(empty_card)
		return
		
	for item in inv:
		var card: PanelContainer = _create_bag_item_card(item)
		bag_list_vbox.add_child(card)

func _create_bag_item_card(item: Dictionary) -> PanelContainer:
	var item_id: String = item.get("item_id", item.get("id", ""))
	var count: int = item.get("quantity", item.get("count", 1))
	var item_def: Dictionary = GameState.get_item_def(item_id)
	if item_def.is_empty():
		item_def = item.get("metadata", {})
		
	var item_name: String = item_def.get("name", item_id.replace("_", " ").capitalize())
	var item_category: String = item_def.get("category", item_def.get("type", "snack")).to_lower()
	var icon: String = item_def.get("icon", "📦")
	var description: String = item_def.get("description", "")
	
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var sbox: StyleBoxFlat = StyleBoxFlat.new()
	sbox.content_margin_left = 6
	sbox.content_margin_top = 6
	sbox.content_margin_right = 6
	sbox.content_margin_bottom = 6
	sbox.bg_color = Color(0.06, 0.08, 0.13, 0.95)
	sbox.border_width_left = 1
	sbox.border_width_top = 1
	sbox.border_width_right = 1
	sbox.border_width_bottom = 1
	sbox.border_color = Color(0.18, 0.22, 0.32, 0.8)
	sbox.corner_radius_top_left = 4
	sbox.corner_radius_top_right = 4
	sbox.corner_radius_bottom_right = 4
	sbox.corner_radius_bottom_left = 4
	card.add_theme_stylebox_override("panel", sbox)
	
	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 3)
	card.add_child(main_vbox)
	
	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_theme_constant_override("separation", 4)
	main_vbox.add_child(top_hbox)
	
	var icon_ctrl: Control = _create_item_icon_control(item_id, item_def, Vector2(20, 20))
	top_hbox.add_child(icon_ctrl)
	
	var name_lbl: Label = Label.new()
	name_lbl.text = item_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 9)
	top_hbox.add_child(name_lbl)
	
	if count > 1:
		var count_badge: Label = Label.new()
		count_badge.text = "x%d" % count
		count_badge.add_theme_font_size_override("font_size", 8)
		count_badge.modulate = Color(0.96, 0.78, 0.25)
		top_hbox.add_child(count_badge)
		
	if not description.is_empty():
		var desc_lbl: Label = Label.new()
		desc_lbl.text = description
		desc_lbl.add_theme_font_size_override("font_size", 7)
		desc_lbl.modulate = Color(0.58, 0.64, 0.72)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		main_vbox.add_child(desc_lbl)
		
	var action_btn: Button = Button.new()
	action_btn.custom_minimum_size = Vector2(0, 22)
	action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_btn.add_theme_font_size_override("font_size", 8)
	
	match item_category:
		"snack", "food", "drink", "consumable":
			var e_boost = float(item_def.get("energy_boost", 0.0))
			var j_boost = float(item_def.get("joy_boost", 0.0))
			var stat_str = ""
			if e_boost > 0: stat_str += "+%d ⚡" % int(e_boost)
			if j_boost > 0: stat_str += " +%d 💖" % int(j_boost)
			
			action_btn.text = "🍴 FEED PET (%s)" % stat_str if not stat_str.is_empty() else "🍴 FEED PET"
			action_btn.add_theme_color_override("font_color", Color(0.30, 0.85, 0.50))
			action_btn.pressed.connect(func(): _on_use_item_pressed(item_id))
			
		"cosmetic", "hat", "accessory", "collar", "glasses":
			var slot: String = item_def.get("slot", "head")
			var wearing_pet_idx: int = GameState.get_pet_wearing_cosmetic(item_id)
			var is_eq: bool = wearing_pet_idx != -1
			if is_eq:
				var wearing_pet: Dictionary = GameState.active_pets[wearing_pet_idx] if wearing_pet_idx < GameState.active_pets.size() else {}
				var pet_n: String = wearing_pet.get("name", "Companion")
				action_btn.text = "✓ UNEQUIP (%s)" % pet_n if GameState.active_pets.size() > 1 else "✓ UNEQUIP"
				action_btn.modulate = Color(0.96, 0.78, 0.25)
				action_btn.pressed.connect(func(): _on_unequip_cosmetic_pressed(slot, item_id, wearing_pet_idx))
			else:
				action_btn.text = "👕 EQUIP"
				action_btn.modulate = Color(0.31, 0.82, 0.91)
				action_btn.pressed.connect(func(): _on_equip_cosmetic_pressed(slot, item_id))
			
		"decor", "furniture":
			var is_placed: bool = GameState.is_decor_placed(item_id)
			action_btn.text = "📦 STORE" if is_placed else "🏡 PLACE IN ROOM"
			action_btn.modulate = Color(0.4, 0.85, 0.5) if is_placed else Color(0.31, 0.82, 0.91)
			action_btn.pressed.connect(func(): _on_decor_toggle_pressed(item_id))
			
		_:
			action_btn.text = "🍴 USE / FEED"
			action_btn.pressed.connect(func(): _on_use_item_pressed(item_id))
			
	main_vbox.add_child(action_btn)
	return card

func _on_use_item_pressed(item_id: String) -> void:
	if not GameState:
		return
	if GameState.active_pets.size() > 1:
		_open_pet_target_modal("feed", item_id)
	else:
		_feed_pet_directly(0, item_id)

func _on_equip_cosmetic_pressed(slot: String, cosmetic_id: String) -> void:
	if not GameState:
		return
	if GameState.active_pets.size() > 1:
		_open_pet_target_modal("equip", cosmetic_id, slot)
	else:
		_equip_pet_directly(0, slot, cosmetic_id)

func _on_unequip_cosmetic_pressed(slot: String, cosmetic_id: String, pet_idx: int) -> void:
	if not GameState:
		return
	var def: Dictionary = GameState.get_item_def(cosmetic_id)
	var c_name: String = def.get("name", cosmetic_id.replace("_", " ").capitalize())
	var p_name: String = "Companion"
	if pet_idx >= 0 and pet_idx < GameState.active_pets.size():
		p_name = GameState.active_pets[pet_idx].get("name", "Companion")
	GameState.unequip_cosmetic(slot, pet_idx)
	if NotificationManager:
		NotificationManager.show_toast("👕 Unequipped %s from %s." % [c_name, p_name], NotificationManager.ToastType.INFO)
	_refresh_bag_tab()
	if DatabaseManager:
		DatabaseManager.save_game()

func _feed_pet_directly(pet_idx: int, item_id: String) -> void:
	var def: Dictionary = GameState.get_item_def(item_id)
	var i_name: String = def.get("name", item_id.replace("_", " ").capitalize())
	var p_name: String = "your companion"
	if pet_idx >= 0 and pet_idx < GameState.active_pets.size():
		p_name = GameState.active_pets[pet_idx].get("name", "your companion")
		
	if GameState.use_item(item_id, pet_idx):
		if AudioManager:
			AudioManager.play_sfx("coin_pop")
		if NotificationManager:
			NotificationManager.show_toast("🍴 Fed %s to %s!" % [i_name, p_name], NotificationManager.ToastType.SUCCESS)
		if EventBus:
			EventBus.pet_interacted.emit("eating")
		_refresh_bag_tab()
		_refresh_vitals_tab()
		if DatabaseManager:
			DatabaseManager.save_game()

func _equip_pet_directly(pet_idx: int, slot: String, cosmetic_id: String) -> void:
	var def: Dictionary = GameState.get_item_def(cosmetic_id)
	var c_name: String = def.get("name", cosmetic_id.replace("_", " ").capitalize())
	var p_name: String = "your companion"
	if pet_idx >= 0 and pet_idx < GameState.active_pets.size():
		p_name = GameState.active_pets[pet_idx].get("name", "your companion")
		
	GameState.equip_cosmetic(slot, cosmetic_id, pet_idx)
	if AudioManager:
		AudioManager.play_sfx("achievement")
	if NotificationManager:
		NotificationManager.show_toast("✨ Equipped %s on %s!" % [c_name, p_name], NotificationManager.ToastType.SUCCESS)
	_refresh_bag_tab()
	if DatabaseManager:
		DatabaseManager.save_game()

# ==============================================================================
# 🐾 PET TARGET SELECTION MODAL
# ==============================================================================
func _close_pet_target_modal() -> void:
	if _pet_target_modal and is_instance_valid(_pet_target_modal):
		_pet_target_modal.queue_free()
		_pet_target_modal = null

func _open_pet_target_modal(action_type: String, item_id: String, slot: String = "") -> void:
	_close_pet_target_modal()
	if not GameState or GameState.active_pets.is_empty():
		return
		
	var def: Dictionary = GameState.get_item_def(item_id)
	var i_name: String = def.get("name", item_id.replace("_", " ").capitalize())
	var i_icon: String = def.get("icon", "📦")
	
	_pet_target_modal = PanelContainer.new()
	_pet_target_modal.name = "PetTargetModal"
	_pet_target_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pet_target_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var bg_style: StyleBoxFlat = StyleBoxFlat.new()
	bg_style.bg_color = Color(0.04, 0.05, 0.09, 0.96)
	bg_style.border_color = Color(0.24, 0.28, 0.42, 1.0)
	bg_style.set_border_width_all(2)
	bg_style.content_margin_left = 10
	bg_style.content_margin_right = 10
	bg_style.content_margin_top = 10
	bg_style.content_margin_bottom = 10
	_pet_target_modal.add_theme_stylebox_override("panel", bg_style)
	
	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 6)
	_pet_target_modal.add_child(main_vbox)
	
	# Header Row
	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(header_hbox)
	
	var title_lbl: Label = Label.new()
	title_lbl.text = "🍴 CHOOSE COMPANION" if action_type == "feed" else "👕 CHOOSE COMPANION"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 9)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.0))
	header_hbox.add_child(title_lbl)
	
	var close_btn_m: Button = Button.new()
	close_btn_m.text = "✕"
	close_btn_m.custom_minimum_size = Vector2(20, 20)
	close_btn_m.focus_mode = Control.FOCUS_NONE
	close_btn_m.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn_m.add_theme_font_size_override("font_size", 8)
	close_btn_m.pressed.connect(_close_pet_target_modal)
	header_hbox.add_child(close_btn_m)
	
	# Item Preview Banner
	var preview_panel: PanelContainer = PanelContainer.new()
	var p_style: StyleBoxFlat = StyleBoxFlat.new()
	p_style.bg_color = Color(0.08, 0.11, 0.18)
	p_style.border_color = Color(0.18, 0.22, 0.32)
	p_style.set_border_width_all(1)
	p_style.content_margin_left = 6
	p_style.content_margin_right = 6
	p_style.content_margin_top = 4
	p_style.content_margin_bottom = 4
	preview_panel.add_theme_stylebox_override("panel", p_style)
	
	var preview_hbox: HBoxContainer = HBoxContainer.new()
	preview_hbox.add_theme_constant_override("separation", 6)
	preview_panel.add_child(preview_hbox)
	
	var p_icon: Control = _create_item_icon_control(item_id, def, Vector2(24, 24))
	preview_hbox.add_child(p_icon)
	
	var p_desc: Label = Label.new()
	if action_type == "feed":
		var e_b = int(def.get("energy_boost", 0))
		var j_b = int(def.get("joy_boost", 0))
		p_desc.text = "%s (+%d⚡ +%d💖)" % [i_name, e_b, j_b]
	else:
		p_desc.text = "%s (%s slot)" % [i_name, slot.capitalize()]
	p_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_desc.add_theme_font_size_override("font_size", 8)
	p_desc.modulate = Color(0.85, 0.90, 1.0)
	preview_hbox.add_child(p_desc)
	main_vbox.add_child(preview_panel)
	
	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Select pet to receive item:"
	sub_lbl.add_theme_font_size_override("font_size", 7)
	sub_lbl.modulate = Color(0.60, 0.68, 0.80)
	main_vbox.add_child(sub_lbl)
	
	# Scrollable Pet List
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)
	
	var pet_vbox: VBoxContainer = VBoxContainer.new()
	pet_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pet_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(pet_vbox)
	
	for p_idx in range(GameState.active_pets.size()):
		var pet_info: Dictionary = GameState.active_pets[p_idx]
		var p_name: String = pet_info.get("name", "Companion")
		var p_species: String = pet_info.get("species", "shiba")
		var p_emoji: String = _get_species_emoji(p_species)
		var p_energy: float = float(pet_info.get("energy", 80.0))
		var p_joy: float = float(pet_info.get("joy", 80.0))
		var p_room_id: String = pet_info.get("room", "room_bedroom")
		var room_name: String = GameState.ITEM_DEFINITIONS.get(p_room_id, {}).get("name", "Bedroom")
		
		var pet_btn: Button = Button.new()
		pet_btn.custom_minimum_size = Vector2(0, 36)
		pet_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pet_btn.focus_mode = Control.FOCUS_NONE
		pet_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
		var row_box: HBoxContainer = HBoxContainer.new()
		row_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_box.add_theme_constant_override("separation", 6)
		pet_btn.add_child(row_box)
		
		var row_icon: Control = _create_pet_icon_control(p_species, Vector2(24, 24))
		row_box.add_child(row_icon)
		
		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vbox.add_theme_constant_override("separation", 1)
		row_box.add_child(info_vbox)
		
		var name_row: Label = Label.new()
		name_row.text = p_name
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_theme_font_size_override("font_size", 8)
		name_row.modulate = Color(1.0, 0.90, 0.50) if p_idx == GameState.selected_pet_index else Color.WHITE
		info_vbox.add_child(name_row)
		
		var detail_row: Label = Label.new()
		detail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_row.add_theme_font_size_override("font_size", 7)
		if action_type == "feed":
			detail_row.text = "⚡ %d%%   💖 %d%%   (%s)" % [int(p_energy), int(p_joy), room_name]
			detail_row.modulate = Color(0.40, 0.85, 0.55) if p_energy >= 80.0 else Color(0.96, 0.70, 0.25)
		else:
			var ec: Dictionary = pet_info.get("equipped_cosmetics", {})
			var cur_worn: String = ec.get(slot, "")
			if cur_worn.is_empty():
				detail_row.text = "%s: [None]" % slot.capitalize()
				detail_row.modulate = Color(0.65, 0.70, 0.80)
			else:
				var worn_def: Dictionary = GameState.get_item_def(cur_worn)
				var worn_name: String = worn_def.get("name", cur_worn)
				detail_row.text = "%s: %s" % [slot.capitalize(), worn_name]
				detail_row.modulate = Color(0.31, 0.82, 0.91)
		info_vbox.add_child(detail_row)
		
		# Connect button click
		var captured_idx: int = p_idx
		pet_btn.pressed.connect(func():
			_close_pet_target_modal()
			if action_type == "feed":
				_feed_pet_directly(captured_idx, item_id)
			elif action_type == "equip":
				_equip_pet_directly(captured_idx, slot, item_id)
		)
		pet_vbox.add_child(pet_btn)
		
	# Cancel Button
	var cancel_btn: Button = Button.new()
	cancel_btn.text = "✕ CANCEL"
	cancel_btn.custom_minimum_size = Vector2(0, 24)
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cancel_btn.add_theme_font_size_override("font_size", 8)
	cancel_btn.pressed.connect(_close_pet_target_modal)
	main_vbox.add_child(cancel_btn)
	
	add_child(_pet_target_modal)

func _on_decor_toggle_pressed(item_id: String) -> void:
	var placed: bool = GameState.toggle_decor(item_id)
	if AudioManager:
		AudioManager.play_sfx("click")
	if NotificationManager:
		if placed:
			NotificationManager.show_toast("🏡 Decor placed in room!", NotificationManager.ToastType.SUCCESS)
		else:
			NotificationManager.show_toast("📦 Decor stored in bag.", NotificationManager.ToastType.INFO)
	_refresh_bag_tab()
	if DatabaseManager:
		DatabaseManager.save_game()

# ==============================================================================
# ⚙️ CONFIG TAB LOGIC
# ==============================================================================
func _refresh_config_ui() -> void:
	_update_scale_buttons_highlight(_current_scale_preset)
	
	if pin_btn:
		var pinned: bool = false
		var wc: WindowController = _find_window_controller()
		if wc:
			pinned = wc.is_pinned
		else:
			pinned = DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, 0)
		pin_btn.text = "📌 PINNED" if pinned else "📌 PIN TO TOP"
		pin_btn.modulate = Color(0.96, 0.62, 0.04) if pinned else Color(1.0, 1.0, 1.0)
		
	if TimerEngine and work_time_input and break_time_input and cycle_input:
		var w_min: float = TimerEngine.work_duration / 60.0
		work_time_input.text = str(w_min) if w_min < 1.0 else str(int(round(w_min)))
		var b_min: float = TimerEngine.short_break_duration / 60.0
		break_time_input.text = str(b_min) if b_min < 1.0 else str(int(round(b_min)))
		cycle_input.text = str(TimerEngine.pomodoro_cycle_goal)
		
	_refresh_audio_ui()
	_refresh_ai_ui()

func _refresh_audio_ui() -> void:
	if not GameState or not GameState.audio_settings:
		return
		
	var s: Dictionary = GameState.audio_settings
	if master_slider:
		master_slider.set_value_no_signal(s.get("master_volume", 0.8))
	if ambience_slider:
		ambience_slider.set_value_no_signal(s.get("ambience_volume", 0.5))
	if sfx_slider:
		sfx_slider.set_value_no_signal(s.get("sfx_volume", 0.7))
		
	var is_muted: bool = s.get("is_muted", false)
	if mute_btn:
		mute_btn.text = "🔇 OFF" if is_muted else "🔊 ON"
		mute_btn.modulate = Color(0.9, 0.4, 0.4) if is_muted else Color(0.3, 0.8, 0.9)
		
	var is_amb: bool = s.get("ambience_enabled", true)
	if ambience_toggle_btn:
		ambience_toggle_btn.text = "✓ ROOM" if is_amb else "✗ OFF"
		ambience_toggle_btn.modulate = Color(0.4, 0.9, 0.5) if is_amb else Color(0.6, 0.6, 0.6)
		
	var is_timer_notif: bool = s.get("timer_notifs_enabled", true)
	if timer_notif_btn:
		timer_notif_btn.text = "🔔 TIMER (ON)" if is_timer_notif else "🔕 TIMER (OFF)"
		timer_notif_btn.modulate = Color(0.96, 0.62, 0.04) if is_timer_notif else Color(0.6, 0.6, 0.6)
		
	var is_pet_nudge: bool = s.get("pet_nudges_enabled", true)
	if pet_nudge_btn:
		pet_nudge_btn.text = "🐾 NUDGES (ON)" if is_pet_nudge else "🐾 NUDGES (OFF)"
		pet_nudge_btn.modulate = Color(0.93, 0.28, 0.60) if is_pet_nudge else Color(0.6, 0.6, 0.6)

func _on_mute_toggled() -> void:
	if GameState:
		var cur: bool = GameState.audio_settings.get("is_muted", false)
		GameState.set_audio_setting("is_muted", not cur)

func _on_ambience_toggled() -> void:
	if GameState:
		var cur: bool = GameState.audio_settings.get("ambience_enabled", true)
		GameState.set_audio_setting("ambience_enabled", not cur)

func _on_timer_notifs_toggled() -> void:
	if GameState:
		var cur: bool = GameState.audio_settings.get("timer_notifs_enabled", true)
		GameState.set_audio_setting("timer_notifs_enabled", not cur)

func _on_pet_nudge_toggled() -> void:
	if GameState:
		var cur: bool = GameState.audio_settings.get("pet_nudges_enabled", true)
		GameState.set_audio_setting("pet_nudges_enabled", not cur)

func _on_pet_nudges_toggled() -> void:
	_on_pet_nudge_toggled()

# ==============================================================================
# 🤖 AI BYOK CONFIGURATION HANDLERS
# ==============================================================================
func _refresh_ai_ui() -> void:
	if not AIService:
		return
	if ai_provider_dropdown:
		ai_provider_dropdown.selected = int(AIService.provider)
	if ai_key_input:
		ai_key_input.text = AIService.api_key
	_update_ai_help_tooltip()

func _update_ai_help_tooltip() -> void:
	if not AIService or not ai_help_btn:
		return
	match AIService.provider:
		AIService.Provider.GEMINI:
			ai_help_btn.text = "ℹ️ Free Gemini Key"
			ai_help_btn.tooltip_text = "Google Gemini offers a 100% free tier. Click to open aistudio.google.com"
		AIService.Provider.OPENAI:
			ai_help_btn.text = "ℹ️ OpenAI Key"
			ai_help_btn.tooltip_text = "OpenAI API Key from platform.openai.com"
		AIService.Provider.OLLAMA:
			ai_help_btn.text = "ℹ️ Setup Ollama"
			ai_help_btn.tooltip_text = "Local Ollama is 100% free & offline. Click to visit ollama.com"

func _on_ai_provider_selected(index: int) -> void:
	if not AIService:
		return
	AIService.save_ai_config(index as AIService.Provider, ai_key_input.text if ai_key_input else "")
	_update_ai_help_tooltip()
	if ai_status_lbl:
		ai_status_lbl.text = "Provider: %s" % AIService.PROVIDER_NAMES[index]
		ai_status_lbl.modulate = Color(0.31, 0.82, 0.91)

func _on_ai_key_changed(new_key: String) -> void:
	if not AIService:
		return
	AIService.save_ai_config(AIService.provider, new_key)
	if ai_status_lbl:
		ai_status_lbl.text = "✓ Key saved. Click 'Test Connection'."
		ai_status_lbl.modulate = Color(0.31, 0.82, 0.91)

func _on_ai_key_toggle_pressed() -> void:
	if ai_key_input:
		ai_key_input.secret = not ai_key_input.secret

func _on_ai_help_pressed() -> void:
	if AIService:
		AIService.open_get_key_url()

func _on_ai_test_pressed() -> void:
	if not AIService or not ai_status_lbl:
		return
	ai_status_lbl.text = "Testing connection..."
	ai_status_lbl.modulate = Color(0.96, 0.62, 0.04)
	if ai_test_btn:
		ai_test_btn.disabled = true
		
	AIService.test_connection(func(success: bool, msg: String):
		if ai_test_btn:
			ai_test_btn.disabled = false
		if success:
			ai_status_lbl.text = "✓ Connected & Ready!"
			ai_status_lbl.modulate = Color(0.24, 0.86, 0.52)
			if AudioManager:
				AudioManager.play_sfx("achievement")
			if NotificationManager:
				NotificationManager.show_toast("🤖 AI connected successfully!", NotificationManager.ToastType.SUCCESS)
		else:
			ai_status_lbl.text = "✗ " + msg.substr(0, 35)
			ai_status_lbl.modulate = Color(1.0, 0.35, 0.35)
			if NotificationManager:
				NotificationManager.show_toast("⚠️ AI Connection failed: " + msg, NotificationManager.ToastType.ERROR)
	)

func _on_scale_dropdown_selected(index: int) -> void:
	var scales: Array[float] = [1.25, 1.5, 2.0]
	if index >= 0 and index < scales.size():
		_apply_scale(scales[index])

func _update_scale_buttons_highlight(active_scale: float) -> void:
	if not scale_dropdown:
		return
	if is_equal_approx(active_scale, 1.25):
		scale_dropdown.selected = 0
	elif is_equal_approx(active_scale, 1.5):
		scale_dropdown.selected = 1
	elif is_equal_approx(active_scale, 2.0):
		scale_dropdown.selected = 2

func _apply_scale(target_scale: float) -> void:
	_current_scale_preset = target_scale
	_update_scale_buttons_highlight(target_scale)
	
	var wc: WindowController = _find_window_controller()
	if wc:
		var scale_idx: int = 0
		if is_equal_approx(target_scale, 1.5):
			scale_idx = 1
		elif is_equal_approx(target_scale, 2.0):
			scale_idx = 2
		wc.current_scale_index = scale_idx
		wc._update_layout()
	else:
		var win_w: int = int(round(240.0 * target_scale))
		var win_h: int = int(round(320.0 * target_scale))
		DisplayServer.window_set_size(Vector2i(win_w, win_h), 0)
		EventBus.window_scale_changed.emit(target_scale, Vector2i(win_w, win_h))

func _on_pin_toggle_pressed() -> void:
	var wc: WindowController = _find_window_controller()
	if wc:
		wc.toggle_always_on_top()
	else:
		var cur_pin: bool = DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, 0)
		var next_pin: bool = not cur_pin
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, next_pin, 0)
		EventBus.window_pin_toggled.emit(next_pin)

func _on_apply_timers_pressed() -> void:
	if not TimerEngine or not work_time_input or not break_time_input or not cycle_input:
		return
		
	var work_mins: float = work_time_input.text.to_float()
	var break_mins: float = break_time_input.text.to_float()
	var cycles: int = cycle_input.text.to_int()
	
	var w_sec: float = (work_mins * 60.0) if work_mins > 0.0 else TimerEngine.DEFAULT_WORK_SECONDS
	var b_sec: float = (break_mins * 60.0) if break_mins > 0.0 else TimerEngine.DEFAULT_SHORT_BREAK_SECONDS
	
	if cycles > 0:
		TimerEngine.pomodoro_cycle_goal = cycles
		
	if mode_toggle_btn:
		TimerEngine.current_mode = mode_toggle_btn.selected as TimerEngine.TimerMode
		
	TimerEngine.set_custom_durations(w_sec, b_sec)
	
	if AudioManager:
		AudioManager.play_sfx("click")
		
	if save_status_label:
		save_status_label.text = "✓ Timer set to %s min" % str(work_mins)
		save_status_label.modulate = Color(0.31, 0.82, 0.91)

func _on_manual_save_pressed() -> void:
	if DatabaseManager:
		var ok: bool = DatabaseManager.save_game()
		DatabaseManager.save_dtr()
		if save_status_label:
			save_status_label.text = "✓ Saved successfully!" if ok else "✗ Save failed!"
			save_status_label.modulate = Color(0.3, 1.0, 0.4) if ok else Color(1.0, 0.3, 0.3)

func _on_window_scale_changed(scale_factor: float, _size: Vector2i) -> void:
	_current_scale_preset = scale_factor
	_update_scale_buttons_highlight(scale_factor)

func _on_window_pin_toggled(pinned: bool) -> void:
	if pin_btn:
		pin_btn.text = "📌 PINNED" if pinned else "📌 PIN TO TOP"
		pin_btn.modulate = Color(0.96, 0.62, 0.04) if pinned else Color(1.0, 1.0, 1.0)

func _on_save_completed(success: bool, timestamp: String) -> void:
	if save_status_label and timestamp != "":
		save_status_label.text = "Saved: %s" % timestamp.split("T")[-1]
		save_status_label.modulate = Color(0.58, 0.64, 0.72)

func _find_window_controller() -> WindowController:
	var cur: Node = get_parent()
	while cur:
		if cur is WindowController:
			return cur as WindowController
		cur = cur.get_parent()
	return null

# ==============================================================================
# 🎮 EVENT LISTENERS
# ==============================================================================
func _on_exp_changed(_cur: int, _req: int, _lvl: int = 1) -> void:
	_refresh_vitals_tab()

func _on_level_up(_new_lvl: int) -> void:
	_refresh_vitals_tab()

func _on_energy_changed(_e: float, _max_e: float = 100.0, _buff: bool = false) -> void:
	_refresh_vitals_tab()

func _on_joy_changed(_j: float, _max_j: float = 100.0) -> void:
	_refresh_vitals_tab()

func _on_coins_changed(_c: int, _delta: int = 0, _reason: String = "") -> void:
	_refresh_vitals_tab()

func _on_kp_changed(_kp: int, _delta: int = 0, _reason: String = "") -> void:
	_refresh_vitals_tab()

func _on_streak_changed(_s: int) -> void:
	_refresh_vitals_tab()

func _on_inventory_changed(_inv: Array) -> void:
	_refresh_bag_tab()

func _on_item_used(_item_id: String, _data: Dictionary) -> void:
	_refresh_bag_tab()
	_refresh_vitals_tab()

func _on_cosmetic_equipped(_pet_idx: int, _slot: String, _cosmetic_id: String) -> void:
	_refresh_bag_tab()

func _on_cosmetic_unequipped(_pet_idx: int, _slot: String) -> void:
	_refresh_bag_tab()

func _on_session_completed(_type: String, _coins: int, _xp: int, _streak: int) -> void:
	_refresh_vitals_tab()

func _on_close_pressed() -> void:
	EventBus.panel_visibility_changed.emit("right", false)

func _on_active_pet_selected(_idx: int, _pet_data: Dictionary) -> void:
	_update_pet_selector_header()
	_refresh_vitals_tab()
	_refresh_bag_tab()

func _on_pet_list_changed(_pets: Array) -> void:
	_update_pet_selector_header()
	_refresh_vitals_tab()
	_refresh_bag_tab()

func _cycle_active_pet(dir: int) -> void:
	if not GameState or GameState.active_pets.is_empty():
		return
	var total: int = GameState.active_pets.size()
	if total <= 1:
		return
	var next_idx: int = (GameState.selected_pet_index + dir + total) % total
	GameState.select_pet(next_idx)
	if AudioManager:
		AudioManager.play_sfx("click")

func _update_pet_selector_header() -> void:
	if not GameState:
		return
	var total: int = GameState.active_pets.size()
	var has_multiple: bool = total > 1
	if pet_prev_btn and is_instance_valid(pet_prev_btn):
		pet_prev_btn.visible = has_multiple
	if pet_next_btn and is_instance_valid(pet_next_btn):
		pet_next_btn.visible = has_multiple
	if pet_name_lbl and is_instance_valid(pet_name_lbl):
		if GameState.selected_pet_index >= 0 and GameState.selected_pet_index < total:
			var p = GameState.active_pets[GameState.selected_pet_index]
			var icon_str = _get_species_emoji(p.get("species", "shiba"))
			var status_suffix: String = ""
			if p.get("is_outside", false):
				var rem = GameState.get_pet_expedition_remaining(GameState.selected_pet_index)
				var mins = int(rem / 60.0)
				var secs = int(rem) % 60
				status_suffix = " 🌿 (%02d:%02d)" % [mins, secs]
			pet_name_lbl.text = "%s %s%s" % [icon_str, p.get("name", "Companion"), status_suffix]

func _get_species_emoji(species: String) -> String:
	match species:
		"shiba": return "🐕"
		"cat": return "🐱"
		"bunny": return "🐰"
		"penguin": return "🐧"
		"fox": return "🦊"
		"redpanda": return "🐼"
		"capybara": return "🦫"
		"owl": return "🦉"
		_: return "🐾"

func _create_item_icon_control(item_id: String, item_def: Dictionary = {}, target_size: Vector2 = Vector2(20, 20)) -> Control:
	if item_def.is_empty() and GameState:
		item_def = GameState.get_item_def(item_id)
		
	var sprite_path: String = item_def.get("sprite_path", "")
	var texture: Texture2D = null
	
	# 1. If explicit sprite_path exists
	if not sprite_path.is_empty():
		var path_32 = sprite_path.replace(".png", "_32.png")
		if target_size.x >= 24 and ResourceLoader.exists(path_32):
			texture = load(path_32)
		elif ResourceLoader.exists(sprite_path):
			texture = load(sprite_path)
			
	# 2. Try clean_id fallback in assets/sprites/items/
	if texture == null and not item_id.is_empty():
		var clean_id = item_id.replace("snack_", "").replace("item_", "").replace("decor_", "").replace("cosmetic_", "")
		var item_path_32 = "res://assets/sprites/items/%s_32.png" % clean_id
		var item_path_16 = "res://assets/sprites/items/%s.png" % clean_id
		if target_size.x >= 24 and ResourceLoader.exists(item_path_32):
			texture = load(item_path_32)
		elif ResourceLoader.exists(item_path_16):
			texture = load(item_path_16)
			
	# 3. If texture found, return crisp TextureRect
	if texture != null:
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.custom_minimum_size = target_size
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tex_rect.texture = texture
		return tex_rect

	# 4. Fallback to emoji Label
	var icon_lbl: Label = Label.new()
	icon_lbl.text = item_def.get("icon", "📦")
	icon_lbl.add_theme_font_size_override("font_size", int(target_size.y * 0.6))
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return icon_lbl

func _create_pet_icon_control(species: String, target_size: Vector2 = Vector2(24, 24)) -> Control:
	var pet_idle_path = "res://assets/sprites/pets/%s/idle_0.png" % species
	if ResourceLoader.exists(pet_idle_path):
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.custom_minimum_size = target_size
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tex_rect.texture = load(pet_idle_path)
		return tex_rect
		
	var row_icon: Label = Label.new()
	row_icon.text = _get_species_emoji(species)
	row_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_icon.add_theme_font_size_override("font_size", int(target_size.y * 0.6))
	row_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row_icon


func _bind_all_tactile_buttons() -> void:
	var btns: Array[Button] = [
		close_btn, pet_prev_btn, pet_next_btn,
		tab_vitals_btn, tab_bag_btn, tab_config_btn,
		call_pet_btn, pin_btn, apply_timer_btn, manual_save_btn
	]
	for b in btns:
		if b:
			_bind_tactile_spring(b)

func _bind_tactile_spring(btn: Button) -> void:
	if not btn or btn.is_connected("button_down", _on_tactile_btn_down.bind(btn)):
		return
	btn.pivot_offset = btn.size * 0.5
	btn.button_down.connect(_on_tactile_btn_down.bind(btn))
	btn.button_up.connect(_on_tactile_btn_up.bind(btn))

func _on_tactile_btn_down(btn: Button) -> void:
	btn.pivot_offset = btn.size * 0.5
	var tw = btn.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "scale", Vector2(0.94, 0.94), 0.05)

func _on_tactile_btn_up(btn: Button) -> void:
	var tw = btn.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.22)
