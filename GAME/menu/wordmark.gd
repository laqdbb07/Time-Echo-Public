extends Control
## 試片的像素字標。雙環以不同方向的缺口呼應觀察窗。

const GLYPHS := {
	"T": [31, 4, 4, 4, 4, 4, 4], "I": [14, 4, 4, 4, 4, 4, 14],
	"M": [17, 27, 21, 21, 17, 17, 17], "E": [31, 16, 16, 30, 16, 16, 31],
	"C": [15, 16, 16, 16, 16, 16, 15], "H": [17, 17, 17, 31, 17, 17, 17],
}
const CYAN := Color("#66f4ff")
const VIOLET := Color("#bc97ff")


func _init() -> void:
	custom_minimum_size = Vector2(472, 104)
	accessibility_name = "TIME ECHO"


func _draw() -> void:
	var x := 0
	for letter in "TIME ECH":
		if letter == " ":
			x += 22
			continue
		for y in 7:
			for bit in 5:
				if GLYPHS[letter][y] & (16 >> bit):
					draw_rect(Rect2(x + bit * 9, y * 9, 9, 9), Color("#eefaff").lerp(Color("#94e6ff"), y / 10.0))
		x += 54
	for i in 2:
		var p := Vector2(x + 31 + i * 13, 31.5)
		var color := VIOLET if i else CYAN
		var start := -0.63 + i * PI
		draw_arc(p, 28, start, start + 5.97, 64, Color(color, 0.13), 14, true)
		draw_arc(p, 28, start, start + 5.97, 64, color, 6, true)
	draw_rect(Rect2(0, 90, 472, 1), Color("#41637a"))
	draw_rect(Rect2(0, 89, 73, 3), CYAN)
	draw_rect(Rect2(73, 89, 73, 3), VIOLET)
