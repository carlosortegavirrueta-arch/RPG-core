class_name ActionTestProjectile
extends Area2D
## Carries an [Action] in a straight line and applies it to the first actor it touches.

@export var speed := 350.0
@export var lifetime := 4.0

var _action: Action
var _direction := Vector2.ZERO


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## Add the projectile to the scene and place it before calling this.
func launch(action: Action) -> void:
	_action = action
	_direction = global_position.direction_to(action.aim)
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += _direction * speed * delta


func _on_area_entered(area: Area2D) -> void:
	if area == _action.source or is_queued_for_deletion():
		return
	if _action.impact(area):
		queue_free()
