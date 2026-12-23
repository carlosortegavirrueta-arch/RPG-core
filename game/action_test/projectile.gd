class_name ActionTestProjectile
extends Area2D
## Carries an [Action] in a straight line and applies it to the first actor it touches.

@export var speed := 350.0
@export var lifetime := 4.0

var _action: Action
var _direction := Vector2.ZERO
# A plain number instead of a timer, because timers can't be saved.
var _time_left := 0.0


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## Add the projectile to the scene and place it before calling this.
func launch(action: Action) -> void:
	_action = action
	_direction = global_position.direction_to(action.aim)
	_time_left = lifetime


func save_state() -> Dictionary:
	return {"action": _action.to_save_data(), "direction": _direction, "time_left": _time_left}


func load_state(state: Dictionary) -> void:
	_action = Action.from_save_data(state.action)
	_direction = state.direction
	_time_left = state.time_left
	if _action == null:
		queue_free()


func _physics_process(delta: float) -> void:
	position += _direction * speed * delta
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if is_queued_for_deletion() or area == _action.source:
		return
	if _action.impact(area):
		queue_free()
