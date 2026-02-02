extends Panel


var value = 0
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# 1. 初始设为很小
	scale = Vector2(0.1, 0.1)
	# 2. 居中锚点 (Pivot Center) 很重要！不然缩放会偏
	pivot_offset = size / 2 
	
	# 3. 弹出来！
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

var colors = {
	2: Color("#eee4da"),
	4: Color("#ede0c8"),
	8: Color("#f2b179"),
	16: Color("#f59563"),
	32: Color("#f67c5f"),
	64: Color("#f65e3b"),
	128: Color("#edcf72"),
	256: Color("#edcc61"),
	512: Color("#edc850"),
	1024: Color("#edc53f"),
	2048: Color("#edc22e")
}

func set_value(new_val):
	value = new_val
	# 更新文字
	$Label.text = str(value)
	
	var style = get_theme_stylebox("panel").duplicate() # 复制一份，防止改一个全都变了
	style.bg_color = colors.get(new_val, Color.PURPLE) # 找不到就黑
	add_theme_stylebox_override("panel", style)
	if new_val <= 4:
		$Label.modulate = Color("#776e65")
	else:
		$Label.modulate = Color.WHITE

# 平滑移动到目标位置
func move_to_position(target_pos: Vector2):
	var tween = create_tween()
	# 0.1秒内移动到目标位置，使用 Ease Out (刹车感)
	tween.tween_property(self, "position", target_pos, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 动画播完后，销毁自己（如果是被合并的情况）
	# tween.finished.connect(queue_free) # 暂时不用
