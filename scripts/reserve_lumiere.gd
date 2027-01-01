class_name ReserveLumiere
extends Node3D
## Les dés de lumière posés à la droite de chaque joueur, dans l'ordre de Lumiere.reserves.
## Ne fait qu'afficher : les gains et les usages sont décidés par Lumiere.

const SCENE_DE := preload("res://scenes/de_lumiere.tscn")

## Place du premier dé, vue du joueur : au bord, à droite. Les suivants vont vers la gauche.
@export var premiere_place := Vector3(0.82, 0.78, 0.575)
@export var ecart := 0.08
@export var des_par_rangee := 6
## Les rangées suivantes se placent derrière la première.
@export var ecart_rangees := 0.1
## Durée du trajet d'un dé, en secondes.
@export var duree_trajet := 0.6

var des: Array[Array] = [[], []]


## Pose un nouveau dé, qui arrive du point donné.
func ajouter(valeur: int, joueur: int, depart: Vector3) -> void:
	var de: DeLumiere = SCENE_DE.instantiate()
	add_child(de)
	de.global_position = depart
	de.montrer(valeur, _cote(joueur))
	des[joueur].append(de)
	de.ranger(_place(des[joueur].size() - 1, joueur), duree_trajet)


## Enlève les dés aux places données, puis resserre les autres.
func retirer(places: Array[int], joueur: int) -> void:
	if places.is_empty():
		return
	var restants: Array = []
	for i in des[joueur].size():
		var de: DeLumiere = des[joueur][i]
		if i in places:
			de.queue_free()
			continue
		if restants.size() != i:
			de.ranger(_place(restants.size(), joueur), duree_trajet)
		restants.append(de)
	des[joueur] = restants


func _place(i: int, joueur: int) -> Vector3:
	var rangee := floori(i / float(des_par_rangee))
	var decalage := Vector3(-(i % des_par_rangee) * ecart, 0, -rangee * ecart_rangees)
	return to_global(_cote(joueur) * (premiere_place + decalage))


# Le joueur 1 est assis en face : tout est tourné d'un demi-tour.
func _cote(joueur: int) -> Basis:
	return Basis(Vector3.UP, PI * joueur)
