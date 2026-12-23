@tool
@abstract
class_name CalculatedStat
extends StatDefinition
## A stat that is only a formula, such as attack damage. It is never set or saved.
##
## Extend it in [code]game/[/code] and write the formula in [method get_base]. The result
## is updated by itself whenever a stat it reads changes.
