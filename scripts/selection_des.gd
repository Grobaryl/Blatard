class_name SelectionDes
extends Node
## Détecte le dé survolé ou cliqué à la souris. Ne décide pas de ce que le clic provoque.

signal de_clique(de: De)

## Rayon de la zone de clic autour du centre d'un dé, en mètres (un dé mesure 5 cm).
@export var rayon := 0.045
## Rayon minimal à l'écran, en pixels, pour les dés lointains.
@export var rayon_ecran_min := 34.0

## Dés que le joueur peut désigner. Vide : la sélection est inactive.
var candidats: Array[De] = []
## Faux quand c'est à l'autre PC de choisir.
var active := true
var survole: De = null

var _souris := Vector2.ZERO


func _process(_delta: float) -> void:
	var vise: De = null
	if active and get_viewport().gui_get_hovered_control() == null:
		vise = de_sous(_souris)
	if vise == survole:
		return
	if survole:
		survole.survole = false
	survole = vise
	if survole:
		survole.survole = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_souris = event.position


# Les clics sur l'interface n'arrivent jamais ici.
func _unhandled_input(event: InputEvent) -> void:
	var clic := event as InputEventMouseButton
	if active and clic and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		var de := de_sous(clic.position)
		if de:
			de_clique.emit(de)


# Le dé dont le centre est le plus proche du curseur, pour bien séparer deux dés voisins.
func de_sous(souris: Vector2) -> De:
	var camera := get_viewport().get_camera_3d()
	var meilleur: De = null
	var meilleure_distance := INF
	for de in candidats:
		var centre := camera.unproject_position(de.global_position)
		var bord := camera.unproject_position(
				de.global_position + camera.global_basis.x.normalized() * rayon)
		var distance := centre.distance_to(souris)
		if distance < maxf(centre.distance_to(bord), rayon_ecran_min) and distance < meilleure_distance:
			meilleur = de
			meilleure_distance = distance
	return meilleur
