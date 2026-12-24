class_name OathData
extends Resource
## Un giuramento (docs/progression.md → «I giuramenti»): una regola più dura per il prossimo viaggio e quanto rende mantenerla.
## Un .tres in data/oaths/. Qui stanno solo i numeri: li fa valere Oaths.

@export var id: StringName
@export var order := 0
@export var title := ""                       ## «Digiuno»
@export var rule := ""                        ## cosa cambia, come si legge sulla scheda
@export var words := ""                       ## la promessa, come si dice al fuoco
@export var icon: Texture2D
@export_range(0.0, 1.0, 0.05) var fame := 0.25   ## parte in più della Fama presa nelle terre
@export var forbids: StringName               ## quello che il PG non ha più: &"heal", &"shout", &"armor" (vuoto = niente)
@export var enemy_might := 1.0                ## vita e danni dei nemici
@export var enemy_count := 1.0                ## quanti sono
@export var hunt_time := 1.0                  ## dopo quanto arriva il branco (Hunt)
@export var sky: StringName                   ## tempo in data/world/light/ (vuoto = quello della giornata)
