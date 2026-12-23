class_name StatModifier
extends RefCounted
## A bonus or penalty applied to one stat of one character.
##
## The final value is (base + everything added) x every multiplier.

enum Operation { ADD, MULTIPLY }

var operation: Operation
var value: float
## Who added it, such as [code]&"war_cry"[/code]. Used to remove it later.
var source: StringName


func _init(p_operation: Operation, p_value: float, p_source: StringName) -> void:
	operation = p_operation
	value = p_value
	source = p_source
