class_name Lanceur
extends Node3D
## Lance les dés enfants de ce nœud, signale quand ils sont immobiles et range ceux qui sont gardés.
## La position du nœud « Main » est l'endroit d'où partent les dés.

signal lancer_commence
## Émis une fois tous les dés arrêtés, avec la valeur de chacun.
signal lancer_termine(valeurs: Array[int])
## Émis quand les dés gardés sont arrivés dans la rangée.
signal rangement_termine

@export var vitesse_min := 1.1
@export var vitesse_max := 1.5
## Vitesse latérale maximale, à gauche ou à droite : plus elle est faible, plus les dés restent groupés.
@export var dispersion := 0.25
@export var rotation_max := 16.0
## Écart entre les dés dans la main, supérieur à leur diagonale (8,7 cm).
@export var ecart := 0.095
## Temps d'immobilité exigé avant de valider le lancer, en secondes.
@export var delai_arret := 0.3
## Force de la petite impulsion donnée à un dé coincé de travers, en m/s.
## Elle augmente à chaque essai, jusqu'à deux fois cette valeur.
@export var force_impulsion := 0.7
## Écart entre les dés gardés, dans la rangée du joueur.
@export var ecart_rangee := 0.08
## Durée du glissement d'un dé vers la rangée, en secondes.
@export var duree_rangement := 0.45

var en_cours := false
## Joueur qui lance : 0 du côté du nœud « Main », 1 du côté opposé de la table.
var joueur := 0
## Les dés, dans l'ordre de la scène : leur place dans ce tableau est leur numéro.
var des: Array[De] = []

var _en_vol: Array[int] = []
var _temps_immobile := 0.0
var _impulsions := 0

@onready var _main: Marker3D = $Main
# Absente pour le dé supplémentaire, qui n'est jamais rangé.
@onready var _rangee: Marker3D = get_node_or_null("Rangee")


func _ready() -> void:
	for enfant in get_children():
		if enfant is De:
			des.append(enfant)


## Lance les dés dont les numéros sont donnés. Les autres ne bougent pas.
func lancer(numeros: Array[int]) -> void:
	if en_cours or numeros.is_empty():
		return
	en_cours = true
	_en_vol = numeros.duplicate()
	_temps_immobile = 0.0
	_impulsions = 0
	lancer_commence.emit()
	_jeter(_en_vol)


## Fait glisser des dés vers la rangée du joueur, à partir de la place donnée (0 à 5).
func ranger(numeros: Array[int], premiere_place: int) -> void:
	var cote := _cote()
	for i in numeros.size():
		var x := (premiere_place + i - (des.size() - 1) / 2.0) * ecart_rangee
		des[numeros[i]].ranger(to_global(cote * (_rangee.position + Vector3(x, 0, 0))), duree_rangement)
	var attente := create_tween()
	attente.tween_interval(duree_rangement)
	attente.tween_callback(rangement_termine.emit)


# Le joueur 1 joue de l'autre côté : tout est tourné d'un demi-tour.
func _cote() -> Basis:
	return Basis(Vector3.UP, PI * joueur)


func _jeter(numeros: Array[int]) -> void:
	var cote := _cote()
	for i in numeros.size():
		# Jusqu'à trois dés de front, sur deux étages.
		var etage := floori(i / 3.0)
		var de_front := mini(numeros.size() - etage * 3, 3)
		var decalage := Vector3((i % 3 - (de_front - 1) / 2.0) * ecart, etage * ecart, 0)
		var vitesse := Vector3(
			randf_range(-dispersion, dispersion),
			randf_range(-0.4, 0.4),
			-randf_range(vitesse_min, vitesse_max))
		des[numeros[i]].lancer(
				to_global(cote * (_main.position + decalage)), global_basis * cote * vitesse, rotation_max)


func _physics_process(delta: float) -> void:
	if not en_cours:
		return
	if not _en_vol.all(func(i: int) -> bool: return des[i].est_arrete()):
		_temps_immobile = 0.0
		return
	_temps_immobile += delta
	if _temps_immobile < delai_arret:
		return

	# Un dé appuyé de travers n'a pas de valeur nette : on le pousse un peu, sur place.
	# Les valeurs ne sont lues qu'une fois tous les dés de nouveau immobiles.
	var casses := _en_vol.filter(func(i: int) -> bool: return not des[i].est_a_plat())
	if not casses.is_empty():
		var force := force_impulsion * minf(1.0 + 0.2 * _impulsions, 2.0)
		for i: int in casses:
			des[i].pousser(force)
		_impulsions += 1
		_temps_immobile = 0.0
		return

	en_cours = false
	var valeurs: Array[int] = []
	for de in des:
		valeurs.append(de.valeur())
	lancer_termine.emit(valeurs)
