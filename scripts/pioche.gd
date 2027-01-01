class_name Pioche
extends StaticBody3D
## La pile de cartes face cachée, les cartes posées devant chaque joueur et la défausse.
## Ne fait qu'afficher : les cartes sont tirées par Paquet.

## Émis quand la carte piochée est arrivée à sa place.
signal carte_posee

const SCENE_CARTE := preload("res://scenes/carte.tscn")
const EPAISSEUR := 0.0008

## Centre de la première carte d'un joueur, vu de sa place : en bas à gauche.
@export var premiere_place := Vector3(-0.77, 0.7556, 0.565)
## Décalage d'une carte à la suivante. L'indice d'une carte mesure 3 cm de large.
@export var ecart := 0.03
## Après ce nombre de cartes, une nouvelle rangée commence derrière la précédente.
@export var cartes_par_rangee := 16
@export var ecart_rangees := 0.058
## Durée du trajet d'une carte, en secondes.
@export var duree_trajet := 0.9
## Centre de la défausse : à côté de la pile, du côté opposé au dé des ténèbres.
@export var place_defausse := Vector3(-0.82, 0.7556, -0.2)
## Durée du trajet vers la défausse, en secondes.
@export var duree_defausse := 0.6

var cartes: Array[Array] = [[], []]
var defausse: Array[Carte] = []

@onready var _pile: MeshInstance3D = $Pile
@onready var _dos: MeshInstance3D = $Dos
@onready var _collision: CollisionShape3D = $Collision


## Ajuste l'épaisseur de la pile au nombre de cartes restantes.
func afficher_reste(nombre: int) -> void:
	visible = nombre > 0
	_collision.disabled = nombre == 0
	var hauteur := maxi(nombre, 1) * EPAISSEUR
	for element: Node3D in [_pile, _collision]:
		element.scale.y = hauteur
		element.position.y = hauteur / 2
	_dos.position.y = hauteur + 0.0003


## Fait glisser une carte de la pile jusque devant un joueur (0 ou 1).
func donner(numero: int, joueur: int) -> void:
	var carte: Carte = SCENE_CARTE.instantiate()
	carte.numero = numero
	add_sibling(carte)
	var main: Array = cartes[joueur]
	main.append(carte)
	# Une rangée de plus passe sous les autres, qui se soulèvent un peu.
	for i in main.size() - 1:
		main[i].poser(_place(i, main.size(), joueur))
	carte.glisser(_dos.global_position, _place(main.size() - 1, main.size(), joueur), duree_trajet)
	var attente := create_tween()
	attente.tween_interval(duree_trajet)
	attente.tween_callback(carte_posee.emit)


## Envoie une carte d'un joueur sur la défausse, face visible, et resserre les autres.
func defausser(joueur: int, place: int) -> void:
	var main: Array = cartes[joueur]
	var carte: Carte = main.pop_at(place)
	var hauteur := Vector3.UP * 0.0005 * defausse.size()
	defausse.append(carte)
	carte.deplacer(Transform3D(Basis.IDENTITY, place_defausse + hauteur), duree_defausse, 0.12)
	for i in main.size():
		main[i].deplacer(_place(i, main.size(), joueur), duree_defausse)


## Joueur qui possède la carte, ou -1.
func proprietaire(carte: Carte) -> int:
	for joueur in cartes.size():
		if carte in cartes[joueur]:
			return joueur
	return -1


func _place(i: int, nombre: int, joueur: int) -> Transform3D:
	var rangee := floori(i / float(cartes_par_rangee))
	var colonne := i % cartes_par_rangee
	var rangees_dessous := floori((nombre - 1) / float(cartes_par_rangee)) - rangee
	var decalage := Vector3(
			colonne * ecart,
			rangees_dessous * cartes_par_rangee * 0.0005 + colonne * 0.0005,
			-rangee * ecart_rangees)
	# Le joueur 1 est assis en face : tout est tourné d'un demi-tour.
	var cote := Basis(Vector3.UP, PI * joueur)
	return Transform3D(cote, cote * (premiere_place + decalage))
