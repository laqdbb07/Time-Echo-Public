extends RefCounted
## 小字固定用 8×16 英數和 16×16 繁中。按鍵、按鈕及標題使用俐方體的整數倍。

const BODY := preload("res://fonts/small.tres")
const DISPLAY := preload("res://fonts/Cubic.ttf")


static func apply(item: Control, size: int) -> void:
	item.add_theme_font_override("font", BODY if size == 16 else DISPLAY)
	item.add_theme_font_size_override("font_size", size)
