extends Node2D


# 引用你的积木
@export var tile_scene: PackedScene  # 以后把 Tile.tscn 拖进来

# 引用你的图层
@onready var tile_layer = $PanelContainer/MarginContainer/TileLayer
@onready var grid_container = $PanelContainer/MarginContainer/GridContainer # 如果你改名了记得对应

@onready var score_label = $ScoreLabel # 或者是 $HUD/ScoreLabel

@onready var game_over_layer = $GameOverLayer
var score = 0

# 棋盘参数 (根据你之前的设置修改)
var grid_size = 4
var tile_width = 100
var tile_gap = 10 
var start_pos = Vector2.ZERO # TileLayer 的左上角坐标

var touch_start_pos = Vector2.ZERO
var swipe_threshold = 50 # 滑动超过 50 像素才触发

# 核心数据：4x4 二维数组
# null 代表空，否则存 Tile 节点的引用
var board = []

func _ready():
	var screen_size = DisplayServer.screen_get_size()
	
	var design_width = ProjectSettings.get_setting("display/window/size/viewport_width")
	var design_height = ProjectSettings.get_setting("display/window/size/viewport_height")
	
	var aspect = float(design_width) / float(design_height)
	var target_width = screen_size.x * 0.8
	var target_height = target_width / aspect
	# 5. 安全检查：如果高度超出了屏幕，就按高度反算宽度
	if target_height > screen_size.y * 0.9:
		target_height = screen_size.y * 0.9
		target_width = target_height * aspect
	
	#var target_width = screen_size.x / 1.5
	#var target_height = screen_size.y / 1.4
	var target_size = Vector2i(target_width, target_height)
	DisplayServer.window_set_size(target_size)
	var center_pos = (screen_size - target_size) / 2
	DisplayServer.window_set_position(center_pos)
	
	# 1. 自动获取起始坐标 (对齐底层网格)
	start_pos = tile_layer.position
	
	# 2. 初始化空数组
	for i in range(grid_size):
		board.append([null, null, null, null])
	
	# 3. 开局生成两个数字
	spawn_random_tile()
	spawn_random_tile()

# 辅助函数：把 (行, 列) 变成 (像素X, 像素Y)
func grid_to_pixel(row, col):
	var x = col * (tile_width + tile_gap)
	var y = row * (tile_width + tile_gap)
	return Vector2(x, y)

# 核心功能：在指定位置生成一个 Tile
func spawn_tile(row, col, value):
	# 1. 实例化
	var new_tile = tile_scene.instantiate()
	
	# 2. 设置位置
	new_tile.position = grid_to_pixel(row, col)
	
	# 3. 设置数值 (这需要去 Tile.gd 里写个函数，现在先假装有)
	new_tile.set_value(value)
	# new_tile.get_node("Label").text = str(value) # 临时写法
	
	# 4. 加到场景里
	tile_layer.add_child(new_tile)
	
	# 5. 记在账本上
	board[row][col] = new_tile
	
	# 6. 播放一个出生动画 (可选)
	# new_tile.appear_anim()

# 随机找个空位生成
func spawn_random_tile():
	var empty_cells = []
	for r in range(grid_size):
		for c in range(grid_size):
			if board[r][c] == null:
				empty_cells.append(Vector2(r, c))
	
	if empty_cells.size() > 0:
		var target = empty_cells.pick_random()
		var val = 2 if randf() < 0.9 else 4 # 90%概率出2
		spawn_tile(target.x, target.y, val)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
# 锁：防止动画还没播完，用户疯狂按键
var is_moving = false

func _unhandled_input(event):
	if is_moving:
		return
		
	if is_moving: return
	if event.is_action_pressed("ui_right"): move_right()
	elif event.is_action_pressed("ui_left"): move_left()
	elif event.is_action_pressed("ui_down"): move_down()
	elif event.is_action_pressed("ui_up"): move_up()


# 翻转数组 (因为 GDScript 的 reverse() 是原地修改，我们封装一个返回新数组的)
func get_reversed(arr):
	var new_arr = arr.duplicate()
	new_arr.reverse()
	return new_arr

# 获取某一列的数据 (转成行)
func get_column_values(col_idx):
	var values = []
	for r in range(grid_size):
		if board[r][col_idx] != null:
			values.append(board[r][col_idx].value)
		else:
			values.append(0)
	return values

func update_column_ui(col_index, new_values):
	# 1. 清理这一列
	for r in range(grid_size):
		if board[r][col_index] != null:
			board[r][col_index].queue_free()
			board[r][col_index] = null
			
	# 2. 重建这一列
	for r in range(grid_size):
		var val = new_values[r]
		if val != 0:
			spawn_tile(r, col_index, val)

func move_left():
	is_moving = true
	var has_moved = false
	
	for r in range(grid_size):
		# 1. 获取行数据
		var row_values = []
		for c in range(grid_size):
			if board[r][c] != null: row_values.append(board[r][c].value)
			else: row_values.append(0)
			
		# 2. 【关键】先翻转： [2, 0, 0, 0] (左) -> [0, 0, 0, 2]
		var reversed_input = get_reversed(row_values)
		
		# 3. 用“向右”的逻辑处理
		var result = process_line_right(reversed_input)
		
		var processed = result[0]
		var gain = result[1]
		if gain > 0:
			update_score(gain)
			
		# 4. 【关键】再翻转回来，这就变成了“向左”的结果
		var final_values = get_reversed(processed)
		
		if row_values != final_values:
			has_moved = true
			update_row_ui(r, final_values)
			
	if has_moved:
		spawn_random_tile()
		check_game_over()
	is_moving = false


func move_down():
	is_moving = true
	var has_moved = false
	
	# 注意：这里是遍历列 (Column)
	for c in range(grid_size):
		# 1. 把这一列提取出来，当成一行处理
		var col_values = get_column_values(c)
		
		# 2. 直接套用“向右”逻辑 (因为向右=向末尾挤，向下=向底部挤，逻辑是一样的)
		var result = process_line_right(col_values)
		var new_col_values = result[0]
		var gain = result[1]
		if gain > 0:
			update_score(gain)
		
		if col_values != new_col_values:
			has_moved = true
			# 3. 这里需要一个专门更新列 UI 的函数
			update_column_ui(c, new_col_values)
			
	if has_moved:
		spawn_random_tile()
		check_game_over()
	is_moving = false


func move_up():
	is_moving = true
	var has_moved = false
	
	for c in range(grid_size):
		var col_values = get_column_values(c)
		
		# 翻转 -> 向右(相当于向上) -> 翻转回来
		var reversed = get_reversed(col_values)
		var result = process_line_right(reversed)
		var processed = result[0]
		var gain = result[1]

		if gain > 0:
			update_score(gain)
		
		var final_values = get_reversed(processed)
		
		if col_values != final_values:
			has_moved = true
			update_column_ui(c, final_values)
			
	if has_moved:
		spawn_random_tile()
		check_game_over()
	is_moving = false
	
func move_right():
	var has_moved = false
	
	# 对每一行
	for r in range(grid_size):
		# 1. 拿到这一行的数字 [0, 2, 0, 2]
		var old_values = []
		for c in range(grid_size):
			if board[r][c] != null:
				old_values.append(board[r][c].value) # 假设 Tile 有 value 属性
			else:
				old_values.append(0)
		
		# 2. 算出目标数组 [0, 0, 0, 4]
		var result = process_line_right(old_values)
		var new_values = result[0]
		var gain = result[1]
		if gain > 0:
			update_score(gain)
		
		# 3. 比较变没变
		if old_values != new_values:
			has_moved = true
			# 4. 更新 UI (这是最暴力的写法，先把旧的全删了，生成新的)
			# 真正的动画版需要计算位移，为了 MVP，我们先做暴力版
			update_row_ui(r, new_values)
			
	if has_moved:
		spawn_random_tile()
		check_game_over()
# 暴力更新一行 UI
func update_row_ui(row_index, new_values):
	# 1. 清理战场：把这一行旧的 Tile 节点全部删掉
	for c in range(grid_size):
		if board[row_index][c] != null:
			board[row_index][c].queue_free() # 销毁节点
			board[row_index][c] = null       # 数据置空

	# 2. 重建家园：根据新数值生成新 Tile
	for c in range(grid_size):
		var val = new_values[c]
		if val != 0:
			spawn_tile(row_index, c, val)
		
# 纯数学逻辑：处理一行数字向右
func process_line_right(arr):
	
	var score_gain = 0 # 本行得分
	# arr = [2, 0, 2, 0]
	
	# 1. 去零 -> [2, 2]
	var temp = []
	for x in arr:
		if x != 0: temp.append(x)
		
	# 2. 合并 -> [4] (从右向左合)
	var merged = []
	var i = temp.size() - 1
	while i >= 0:
		if i > 0 and temp[i] == temp[i-1]:
			var new_val = temp[i] * 2
			merged.push_front(new_val) # 变大
			score_gain += new_val
			i -= 2
		else:
			merged.push_front(temp[i])
			i -= 1
			
	# 3. 补零 -> [0, 0, 0, 4] (长度补齐到 4)
	while merged.size() < 4:
		merged.push_front(0) # 向右滑，零补在左边
		
	return [merged, score_gain]

func update_score(gain):
	score += gain
	score_label.text = "Score " + str(score)

func check_game_over():
	# 1. 还有空位吗？
	for r in range(grid_size):
		for c in range(grid_size):
			if board[r][c] == null: return false # 没死
			
	# 2. 还能合并吗？(检查横竖相邻有没有相同的)
	# 横向检查
	for r in range(grid_size):
		for c in range(grid_size - 1):
			if board[r][c].value == board[r][c+1].value: return false
	# 纵向检查
	for c in range(grid_size):
		for r in range(grid_size - 1):
			if board[r][c].value == board[r+1][c].value: return false
			
	# 3. 真的死了
	print("Game Over!")
	# show_game_over_ui() # 弹个窗
	game_over_layer.show()
	is_moving = true
	return true
	


func _on_try_again_button_pressed() -> void:
	game_over_layer.hide()
	
	# 2. 解锁
	is_moving = false
	# 3. 清空棋盘 (核心)
	for r in range(grid_size):
		for c in range(grid_size):
			if board[r][c] != null:
				board[r][c].queue_free() # 销毁节点
				board[r][c] = null       # 数据置空
	
	# 4. 重置分数
	score = 0
	score_label.text = "Score 0"
	
	# 5. 重新发牌
	spawn_random_tile()
	spawn_random_tile()


func _on_reset_button_pressed() -> void:
	_on_try_again_button_pressed()
	
func _input(event):
	if is_moving: return

	# 兼容鼠标点击模拟触屏 (在项目设置里开启 Emulate Touch From Mouse)
	if event is InputEventScreenTouch:
		if event.pressed:
			# 手指点下
			touch_start_pos = event.position
		else:
			# 手指抬起
			var touch_end_pos = event.position
			_calculate_swipe(touch_start_pos, touch_end_pos)

func _calculate_swipe(start, end):
	var swipe_vec = end - start
	
	# 如果滑动的距离太短，忽略它
	if swipe_vec.length() < swipe_threshold:
		return
		
	# 判断是横向滑动还是纵向滑动
	if abs(swipe_vec.x) > abs(swipe_vec.y):
		# 横向滑动
		if swipe_vec.x > 0:
			move_right()
		else:
			move_left()
	else:
		# 纵向滑动
		if swipe_vec.y > 0:
			move_down()
		else:
			move_up()
