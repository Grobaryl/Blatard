class_name SelectionCartes
extends Node
## Détecte la carte survolée ou cliquée à la souris. Ne décide pas de ce que le clic provoque.

signal carte_cliquee(carte: Carte)

## Un dé posé sur une carte passe avant elle.
@export var selection_des: SelectionDes

## Toutes les cartes posées devant les joueurs : une carte peut en cacher une autre.
var posees: Array[Carte] = []
## Celles qui réagissent. Vide : la sélection est inactive.
var jouables: Array[Carte] = []
var survolee: Carte = null

var _souris := Vector2.ZERO


func _process(_delta: float) -> void:
	var visee: Carte = null
	if get_viewport().gui_get_hovered_control() == null:
		visee = _carte_sous(_souris)
	if visee == survolee:
		return
	if survolee:
		survolee.survolee = false
	survolee = visee
	if survolee:
		survolee.survolee = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_souris = event.position


# Les clics sur l'interface n'arrivent jamais ici.
func _unhandled_input(event: InputEvent) -> void:
	var clic := event as InputEventMouseButton
	if clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		var carte := _carte_sous(clic.position)
		if carte:
			carte_cliquee.emit(carte)


# La carte du dessus à cet endroit, si elle est jouable.
func _carte_sous(souris: Vector2) -> Carte:
	if jouables.is_empty() or selection_des.de_sous(souris):
		return null
	var camera := get_viewport().get_camera_3d()
	var origine := camera.project_ray_origin(souris)
	var direction := camera.project_ray_normal(souris)
	var dessus: Carte = null
	var meilleure_distance := INF
	for carte in posees:
		var vers_carte := carte.global_transform.affine_inverse()
		var depart := vers_carte * origine
		var pente := vers_carte.basis * direction
		var distance := -depart.y / pente.y
		var point := depart + pente * distance
		if (absf(point.x) < Carte.TAILLE.x / 2 and absf(point.z) < Carte.TAILLE.y / 2
				and distance < meilleure_distance):
			dessus = carte
			meilleure_distance = distance
	return dessus if dessus in jouables else null
