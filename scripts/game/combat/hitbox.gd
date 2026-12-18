class_name Hitbox
extends RefCounted
## Eine aktive Trefferzone in Weltkoordinaten (eine Angriffs-Instanz).
##
## `hit_ids` merkt sich, wen diese Instanz schon getroffen hat – so trifft ein
## Schwung jedes Ziel genau einmal, egal wie viele Frames er aktiv ist.

var source: Node2D = null     ## Angreifer (Actor) oder Projektil
var attack: Attack
var team := 0
var rect := Rect2()
var source_pos := Vector2.ZERO  ## Ursprung für die Blockrichtung
var damage := 0.0
var knockback := Vector2.ZERO   ## bereits in Weltrichtung
var hit_ids := {}
var enemy_kind := ""          ## Gegnertyp (für das Immungedächtnis)
var crit := false


func _init(p_source: Node2D, p_attack: Attack, p_team: int) -> void:
	source = p_source
	attack = p_attack
	team = p_team
	damage = p_attack.damage


func has_hit(target: Object) -> bool:
	return hit_ids.has(target.get_instance_id())


func mark_hit(target: Object) -> void:
	hit_ids[target.get_instance_id()] = true
