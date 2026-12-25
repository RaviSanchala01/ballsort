extends Control
## Bead collection and shop, with three tabs like the reference: Cords & Caps (bead skins),
## Boosters (with the test store offers), and Themes (background colours).

signal closed

var _root_box: VBoxContainer

const BeadScript = preload("res://scripts/Bead.gd")
const UI = preload("res://scripts/UI.gd")
const Catalog = preload("res://scripts/Catalog.gd")

var _coins_label: Label
var _gems_label: Label
var _tab := "cords"
var _tab_buttons := {}
var _content: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color("#f3e3c9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 28.0
	root.offset_right = -28.0
	root.offset_top = 36.0
	root.offset_bottom = -36.0
	_root_box = root
	root.add_theme_constant_override("separation", 18)
	add_child(root)

	root.add_child(UI.label("BEAD COLLECTION & SHOP", 40, UI.INK))

	var wallet := HBoxContainer.new()
	root.add_child(wallet)
	_coins_label = UI.label("", 30, UI.BROWN, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.add_child(_coins_label)
	_gems_label = UI.label("", 30, UI.PURPLE, HORIZONTAL_ALIGNMENT_RIGHT)
	_gems_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.add_child(_gems_label)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root.add_child(tabs)
	for pair in [["cords", "Cords & Caps"], ["boosters", "Boosters"], ["themes", "Themes"]]:
		var btn := UI.button(pair[1], UI.BROWN, 24, Vector2(200, 76))
		btn.pressed.connect(func(): _select_tab(pair[0]))
		tabs.add_child(btn)
		_tab_buttons[pair[0]] = btn

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	scroll.add_child(_content)

	var back := UI.button("BACK", UI.BROWN, 30, Vector2(600, 90))
	back.pressed.connect(func():
		close()
		closed.emit())
	root.add_child(back)

	GameManager.wallet_changed.connect(refresh)


func open() -> void:
	visible = true
	if _root_box:
		_root_box.offset_bottom = -36.0 - Ads.banner_space("menu")   # clear of the banner
	refresh()


func close() -> void:
	visible = false


func _select_tab(tab: String) -> void:
	_tab = tab
	refresh()


func refresh() -> void:
	if _coins_label == null:
		return
	_coins_label.text = "%s coins" % GameManager.coins
	_gems_label.text = "%s gems" % GameManager.gems
	for id in _tab_buttons:
		_tab_buttons[id].add_theme_stylebox_override("normal", UI.glossy(UI.GOLD if id == _tab else UI.BROWN, false))
	for child in _content.get_children():
		child.queue_free()
	match _tab:
		"cords":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 16)
			grid.add_theme_constant_override("v_separation", 16)
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_content.add_child(grid)
			for id in Catalog.SKINS:
				grid.add_child(_skin_card(id))
		"boosters":
			_content.add_child(_free_coins_row())
			for id in Catalog.BOOSTERS:
				_content.add_child(_booster_row(id))
			# Real-money offers only appear once Play Billing is connected (1.0.1).
			# Debug builds keep the simulated ones so the flow stays testable.
			if OS.is_debug_build():
				_content.add_child(UI.label("Offers (test purchases)", 26, UI.BROWN))
				for id in Catalog.PRODUCTS:
					_content.add_child(_product_row(id))
		"themes":
			for id in Catalog.THEMES:
				_content.add_child(_theme_row(id))


func _row(title: String, subtitle: String, swatch: Control, button: Button) -> PanelContainer:
	var card := UI.panel(UI.CREAM, 22, 16)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	card.add_child(line)
	if swatch:
		line.add_child(swatch)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_label := UI.label(title, 26, UI.INK, HORIZONTAL_ALIGNMENT_LEFT)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title_label)
	var sub_label := UI.label(subtitle, 20, UI.BROWN, HORIZONTAL_ALIGNMENT_LEFT)
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(sub_label)
	line.add_child(text)
	button.custom_minimum_size = Vector2(200, 72)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(button)
	return card


func _skin_row(id: String) -> PanelContainer:
	var item: Dictionary = Catalog.SKINS[id]
	var palette: Array = Catalog.palette(id)
	var swatch := Control.new()
	swatch.custom_minimum_size = Vector2(120, 56)
	swatch.draw.connect(func():
		for i in 5:
			swatch.draw_circle(Vector2(14 + i * 24, 28), 11.0, palette[i * 2 % palette.size()]))
	var owned := GameManager.owns_skin(id)
	var text := "EQUIPPED" if id == GameManager.equipped_skin else ("EQUIP" if owned else _price_text(item))
	var button := UI.button(text, UI.GREEN if owned else UI.GOLD, 22, Vector2(200, 72))
	button.disabled = id == GameManager.equipped_skin
	button.pressed.connect(func(): _on_skin(id))
	return _row(item.name, "Bead colours", swatch, button)


## One illustrated card per bead set: three real beads on a little cord, the name,
## then a price chip or Equip button. Equipped card gets a gold frame.
func _skin_card(id: String) -> PanelContainer:
	var item: Dictionary = Catalog.SKINS[id]
	var palette: Array = Catalog.palette(id)
	var equipped: bool = id == GameManager.equipped_skin
	var owned := GameManager.owns_skin(id)
	var card := PanelContainer.new()
	var style := UI.glossy_panel(UI.GOLD if equipped else UI.CREAM, 18)
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 150)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(art)
	var classic := id == "classic"
	for i in 3:
		var colour_id: int = [4, 1, 5][i]
		var path := "res://art/%s%s.png" % ["bead_" if classic else "beadgrey_", BeadScript.SPRITE_NAMES[colour_id]]
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(path):
			tr.texture = load(path)
		if not classic:
			tr.modulate = palette[colour_id % palette.size()]
		tr.size = Vector2(78, 78)
		tr.set_meta("slot", i)
		art.add_child(tr)
	art.draw.connect(func():
		var mid := art.size.x / 2.0
		art.draw_line(Vector2(mid, 4), Vector2(mid, art.size.y - 4), Color("#8a5a2b"), 6.0, true))
	art.resized.connect(func():
		for child in art.get_children():
			var slot: int = child.get_meta("slot")
			child.position = Vector2(art.size.x / 2.0 - 39 + (slot - 1) * 10, 2 + slot * 48 - 2)
		art.queue_redraw())

	var name_label := UI.label(item.name, 24, UI.INK)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)
	var text := "EQUIPPED" if equipped else ("EQUIP" if owned else _price_text(item))
	var colour := UI.GREEN if owned else (UI.PURPLE if str(item.currency) == "gems" else UI.GOLD)
	var button := UI.button(text, colour, 22, Vector2(0, 64))
	button.disabled = equipped
	button.pressed.connect(func(): _on_skin(id))
	box.add_child(button)
	return card


## Watch a short video for coins, a few times a day.
func _free_coins_row() -> PanelContainer:
	var left := GameManager.free_coins_left()
	var amount := LiveOps.int_value("economy.videoCoins", 50)
	var button := UI.button("WATCH" if left > 0 else "BACK TOMORROW", UI.GREEN if left > 0 else UI.GREY, 20, Vector2(200, 72))
	button.disabled = left <= 0
	button.pressed.connect(func():
		Ads.show_rewarded("free coins", func():
			GameManager.claim_free_coins()
			refresh()))
	return _row("FREE COINS  +%d" % amount, "%d video%s left today" % [left, "" if left == 1 else "s"], null, button)


func _booster_row(id: String) -> PanelContainer:
	var item: Dictionary = Catalog.BOOSTERS[id]
	var count := int(GameManager.inventory.get(id, 0))
	var button := UI.button("BUY %d coins" % int(item.price), UI.GOLD, 22, Vector2(200, 72))
	button.pressed.connect(func(): GameManager.buy_booster(id))
	return _row(item.name, "You have %d" % count, null, button)


func _product_row(id: String) -> PanelContainer:
	var item: Dictionary = Catalog.PRODUCTS[id]
	var done: bool = item.removes_ads and GameManager.removes_ads
	var button := UI.button("OWNED" if done else "BUY %s" % item.label, UI.GREEN if done else UI.PURPLE, 22, Vector2(200, 72))
	button.disabled = done
	button.pressed.connect(func(): GameManager.purchase(id))
	return _row(item.name, "Test purchase: no money is charged", null, button)


func _theme_row(id: String) -> PanelContainer:
	var item: Dictionary = Catalog.THEMES[id]
	var swatch := ColorRect.new()
	swatch.color = Catalog.theme_colour(id)
	swatch.custom_minimum_size = Vector2(120, 56)
	var owned := GameManager.owns_theme(id)
	var text := "EQUIPPED" if id == GameManager.equipped_theme else ("EQUIP" if owned else "BUY %d coins" % int(item.price))
	var button := UI.button(text, UI.GREEN if owned else UI.GOLD, 22, Vector2(200, 72))
	button.disabled = id == GameManager.equipped_theme
	button.pressed.connect(func(): _on_theme(id))
	return _row(item.name, "Background colour", swatch, button)


func _price_text(item: Dictionary) -> String:
	if int(item.price) == 0:
		return "FREE"
	return "%d %s" % [int(item.price), item.currency]


func _on_skin(id: String) -> void:
	if GameManager.owns_skin(id):
		GameManager.equip_skin(id)
	else:
		GameManager.buy_skin(id)
	refresh()


func _on_theme(id: String) -> void:
	if not GameManager.owns_theme(id):
		GameManager.buy_theme(id)
	GameManager.equip_theme(id)
	refresh()
