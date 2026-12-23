class_name TransitionData
extends Resource
## Describes how the screen is covered and revealed during a scene change.
##
## Create new transitions in the inspector: no code is needed.

## Seconds taken to hide the old scene.
@export_range(0.0, 5.0, 0.05, "or_greater", "suffix:s") var cover_duration := 0.4
## Seconds taken to show the new scene.
@export_range(0.0, 5.0, 0.05, "or_greater", "suffix:s") var reveal_duration := 0.4
@export var color := Color.BLACK

@export_group("Pattern")
## Grayscale image that sets the order in which the screen is covered: black areas
## first, white areas last. Leave it empty for a plain fade.
@export var pattern: Texture2D
## Width of the blurred edge of the pattern.
@export_range(0.001, 1.0, 0.001) var softness := 0.1
## If true, the areas covered first are also revealed first, so a wipe keeps moving
## in the same direction. If false, the reveal plays the cover backwards.
@export var keep_direction := true
