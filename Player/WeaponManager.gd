extends Node

@onready var weapons = [$HeavyWeapon, $LightWeapon, $RangedWeapon]
@onready var player = get_tree().get_first_node_in_group("player")
@export var chain_damage_bonus: Array[float] = [1.0, 1.25, 1.5]
var debug_label: Label
var current_index = 0
var chain : Array[BaseWeapon] = []
var pending_swap : int = 0

func _ready():
	for i in weapons.size():
		var w = weapons[i]
		w.visible = (i == current_index)
		w.attack_started.connect(_on_weapon_attack_started.bind(w))
		w.attack_finished.connect(_on_weapon_attack_finished.bind(w))
		w.recovery_started.connect(_on_recovery_started.bind(w))
	
	# TEMP debug overlay
	var layer = CanvasLayer.new()
	debug_label = Label.new()
	debug_label.position = Vector2(16, 16)
	layer.add_child(debug_label)
	add_child(layer)



func _process(_delta):
	if debug_label == null:
		return
	var w = weapons[current_index]
	var phase = "NEUTRAL"
	if w.in_recovery:
		phase = "RECOVERY"
	elif w.is_attacking:
		phase = "SWINGING"
	
	var hb = "on" if w.hitbox and w.hitbox.monitoring else "off"
	debug_label.text = "%s: %s | hitbox: %s | mult: %.2f\nchain: %s\npending: %d" % [w.name, phase, hb, w.chain_multiplier, " > ".join(chain.map(func(c): return c.name)), pending_swap]

func _input(event):
	# in _input, TEMP
	if event is InputEventKey and event.pressed and event.keycode == KEY_X:
		weapons[current_index].cancel_attack()
		return
	
	if not player.can_act:
		return
	
	if event.is_action_pressed("attack"):
		weapons[current_index].request_attack()
		pending_swap = 0
		return
	
	var dir = 0
	if event.is_action_pressed("cycle_next"):
		dir = 1
	elif event.is_action_pressed("cycle_previous"):
		dir = -1
	
	handle_swap_input(dir)
	

func _can_swap_to(index) -> bool:
	return not (weapons[index] in chain)

func _target_index(dir) -> int:
	return (current_index + dir + weapons.size()) % weapons.size()

func handle_swap_input(dir):
	
	if dir == 0:
		return
	if weapons[current_index].in_recovery:
		try_swap(dir)
	elif not weapons[current_index].is_attacking:
		switch_weapon(_target_index(dir))
		weapons[current_index].request_attack()
		pending_swap = 0
	else:
		pending_swap = dir

func try_swap(dir):
	pending_swap = 0
	
	var next_index = _target_index(dir)
	if not _can_swap_to(next_index):
		return
	else:
		perform_swap(next_index)

func perform_swap(index):
	var from_weapon = weapons[current_index]
	
	switch_weapon(index)
	from_weapon.cancel_attack()
	var chain_position = chain.size()
	chain.append(weapons[current_index])
	var bonus = chain_damage_bonus[min(chain_position, chain_damage_bonus.size() - 1)]
	weapons[current_index].swap_in_attack(chain_position, from_weapon, bonus)

func _on_weapon_attack_started(push_direction: Vector2, push_speed: float, move_multiplier: float, weapon: BaseWeapon):
	if weapon != weapons[current_index]:
		return
	player.on_attack_started(push_direction, push_speed, move_multiplier)
	
	if chain.is_empty():
		chain.append(weapon)


func _on_weapon_attack_finished(weapon: BaseWeapon):
	if weapon != weapons[current_index]:
		return
	player.on_attack_finished()
	
	chain.clear()
	pending_swap = 0

func _on_recovery_started(w):
	if w != weapons[current_index]:
		return
	
	if pending_swap != 0:
		try_swap(pending_swap)

func switch_weapon(new_index):
	weapons[current_index].visible = false
	current_index = new_index
	weapons[current_index].visible = true
