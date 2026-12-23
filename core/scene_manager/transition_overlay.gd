class_name TransitionOverlay
extends ColorRect
## Draws a [TransitionData] over the whole screen and blocks input while visible.

var _progress := 0.0:
	set(value):
		_progress = value
		visible = value > 0.0
		_shader_material.set_shader_parameter(&"progress", value)

@onready var _shader_material: ShaderMaterial = material


func _ready() -> void:
	_progress = 0.0
	set_process_input(false)


# The overlay comes after the scene container in the tree, so it receives input first.
# This also stops the keyboard and gamepad, which a ColorRect alone would let through.
func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func cover_instantly(transition: TransitionData) -> void:
	_apply(transition, false)
	set_process_input(true)
	_progress = 1.0


func cover(transition: TransitionData) -> void:
	set_process_input(true)
	if _progress < 1.0:
		_apply(transition, false)
		await _animate_progress(1.0, transition.cover_duration)


func reveal(transition: TransitionData) -> void:
	_apply(transition, transition.keep_direction)
	await _animate_progress(0.0, transition.reveal_duration)
	set_process_input(false)


func _apply(transition: TransitionData, invert_pattern: bool) -> void:
	color = transition.color
	_shader_material.set_shader_parameter(&"use_pattern", transition.pattern != null)
	_shader_material.set_shader_parameter(&"pattern", transition.pattern)
	_shader_material.set_shader_parameter(&"invert_pattern", invert_pattern)
	_shader_material.set_shader_parameter(&"softness", transition.softness)


func _animate_progress(target: float, duration: float) -> void:
	if duration <= 0.0:
		_progress = target
		return
	var tween := create_tween()
	tween.tween_property(self, ^"_progress", target, duration)
	await tween.finished
