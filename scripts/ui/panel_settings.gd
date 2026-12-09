extends "res://scripts/ui/panel_base.gd"
## 设置（右下「设置」）：画面大小、窗口置顶（默认关）、置顶时鼠标移开后变淡、开机自启；重置存档、退出游戏。
## 窗口相关的状态都在 desk_window.gd（hud.desk），这里只是开关。

const DeskWindow := preload("res://scripts/desk_window.gd")

var size_btns: Array = []        # 自测真点击用
var top_btns: Array = []         # [开, 关]
var fade_btns: Array = []        # [一直显示, 移开变淡]
var auto_btns: Array = []        # [开, 关]
var reset_btn: Button
var quit_btn: Button
var _reset_armed := false
var _rows: VBoxContainer


func _init() -> void:
	panel_size = Vector2(300, 200)


func _title() -> String:
	return "设置"


func _icon() -> String:
	return "gear"


func _build_body(v: VBoxContainer) -> void:
	var box := Kit.chip_panel()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(box)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	box.add_child(_rows)
	hud.desk.changed.connect(_mark_dirty)
	visibility_changed.connect(func():
		if not visible:
			_reset_armed = false)


func _fill() -> void:
	clear(_rows)
	var d = hud.desk
	var lo: int = d.min_scale()
	size_btns = _choice("画面大小", ["小", "中", "大"].slice(0, d.max_scale() - lo + 1), d.scale - lo, func(i): d.set_scale(lo + i))
	line("在画面上滚鼠标滚轮：以鼠标位置为中心放大缩小", Kit.MUTED, _rows)
	top_btns = _choice("窗口置顶", ["开", "关"], 0 if d.on_top else 1, func(i): d.set_on_top(i == 0))
	fade_btns = _choice("鼠标移开后", ["一直显示", "变淡"], 1 if d.fade else 0, func(i): d.set_fade(i == 1))
	for b in fade_btns:
		b.disabled = not d.on_top       # 变淡是给置顶用的：不置顶时别的窗口本来就能盖住它
	var can_auto := DeskWindow.autostart_supported()
	auto_btns = _choice("开机自启", ["开", "关"], 0 if DeskWindow.autostart_on() else 1, _on_autostart)
	for b in auto_btns:
		b.disabled = not can_auto
	if not can_auto:
		line("正式版才能设置（编辑器里运行时不可用）", Kit.MUTED, _rows)
	var r := row(_rows)
	reset_btn = button("再点一次确认重置" if _reset_armed else "重置存档", _on_reset, r, false, "")
	quit_btn = button("退出游戏", _on_quit, r, false, "door")


## 一行：左边名字，右边一组互斥按钮；返回按钮数组
func _choice(title: String, opts: Array, cur: int, cb: Callable) -> Array:
	var r := row(_rows)
	var l := Kit.label(title)
	l.custom_minimum_size.x = 64
	r.add_child(l)
	var g := ButtonGroup.new()
	var out: Array = []
	for i in opts.size():
		var b := Kit.btn(opts[i], "", 0, 18)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = i == cur
		b.pressed.connect(func(): cb.call(i))
		r.add_child(b)
		out.append(b)
	return out


func _on_autostart(i: int) -> void:
	if DeskWindow.set_autostart(i == 0):
		toast("已开启开机自启" if i == 0 else "已关闭开机自启")
	else:
		toast("开机自启设置失败")
	refresh()


## 重置存档要连点两下，第一下只把按钮变成「再点一次确认重置」，关掉面板就撤销
func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		refresh()
		return
	_reset_armed = false
	Game.new_game()
	Game.save()
	get_tree().reload_current_scene()


func _on_quit() -> void:
	Game.save()
	get_tree().quit()

