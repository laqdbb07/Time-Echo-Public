extends RefCounted
## Ordered list of playable scenes shared by the menu and the completion screen.

const LEVELS := [
	{"title": "First Echo", "scene": "res://first_echo.tscn"},
	{"title": "Double Echo", "scene": "res://double_echo.tscn"},
	{"title": "Shoulder Switch", "scene": "res://shoulder_switch.tscn"},
	{"title": "Final Echo", "scene": "res://final_echo.tscn"},
]


static func next_scene(current_path: String) -> String:
	for index in range(LEVELS.size() - 1):
		if LEVELS[index].scene == current_path:
			return LEVELS[index + 1].scene
	return ""
