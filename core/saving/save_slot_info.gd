class_name SaveSlotInfo
extends RefCounted
## What a menu needs to show about one save, read without loading the game in it.

var slot: int
## The name of the saved scene.
var title: String
## The date in the player's time zone, such as [code]2026-12-23 18:30[/code].
var date: String
## The screen when the game was saved, or null.
var picture: Texture2D
