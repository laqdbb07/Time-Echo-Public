extends HBoxContainer

const UI := preload("res://lab_ui.gd")
const SHEETS := [
	preload("res://characters/Player.png"),
	preload("res://characters/Echo-1.png"),
	preload("res://characters/Echo-2.png"),
]
const KEYS := [
	["A / D", "Move and push boxes"], ["Space", "Jump"], ["E", "Press a nearby button"],
	["1 / 2", "Select an Echo slot"], ["Q", "Start or stop recording (10 s max)"],
	["F", "Play the selected Echo"], ["R", "Restart the level"], ["V", "Switch view"],
	["M", "Pause for overview"], ["Esc", "Pause or resume"],
	["H", "Reveal the next hint in levels 1-4"], ["K", "Skip Calibration"],
]


func _init() -> void:
	add_theme_constant_override("separation", 44)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 22)
	list.add_theme_constant_override("v_separation", 7)
	add_child(list)
	for pair in KEYS:
		var key := UI.label(pair[0], 16, UI.CYAN, 25)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.custom_minimum_size.x = 84
		key.add_theme_stylebox_override("normal", UI.surface(Color("#153247"), UI.LINE, 1))
		list.add_child(key)
		list.add_child(UI.label(pair[1], 16, UI.TEXT, 25))
	add_child(VSeparator.new())
	var examples := UI.column(412, 20)
	add_child(examples)
	add_example(examples, 1, "Record", "Move away from the start. Press Q on solid ground, perform your actions, then press Q again.", UI.CYAN)
	add_example(examples, 2, "Replay", "Calibration uses one slot. Record all the Echoes you need before F locks recording. Each stays for 3 s after replay.", UI.VIOLET)
	add_example(examples, 0, "Escape", "Your Echoes can hold plates and press buttons. Work together to open doors, then reach the exit yourself.", UI.TEXT)


func add_example(list: VBoxContainer, index: int, title: String, detail: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	list.add_child(row)
	var avatar := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEETS[index]
	atlas.region = Rect2(0, 0, 80, 80)
	avatar.texture = atlas
	avatar.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(avatar)
	var lines := UI.column(332, 2)
	row.add_child(lines)
	lines.add_child(UI.label(title, 24, color))
	var body := UI.label(detail, 16, UI.MUTED)
	body.add_theme_constant_override("line_spacing", 4)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(body)
