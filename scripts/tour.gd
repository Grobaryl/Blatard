class_name Tour
extends Node
## Logique d'un tour : quels dés sont en jeu, choisis ou gardés.
## Ne connaît ni l'affichage ni la physique ; les dés sont désignés par leur numéro (0 à 5).

## Émis quand les six dés sont gardés, avec la valeur de chacun.
signal six_des_gardes(valeurs: Array[int])

enum Etat { EN_JEU, CHOISI, GARDE }

const NOMBRE_DES := 6

var _etats: Array[Etat] = []
var _valeurs: Array[int] = []


func _init() -> void:
	commencer()


## Remet les six dés en jeu.
func commencer() -> void:
	_etats.resize(NOMBRE_DES)
	_etats.fill(Etat.EN_JEU)
	_valeurs.resize(NOMBRE_DES)
	_valeurs.fill(0)


## Enregistre le résultat d'un lancer. Les dés déjà gardés ne changent pas.
func noter_lancer(valeurs: Array[int]) -> void:
	for de in _des_dans_etat(Etat.EN_JEU):
		_valeurs[de] = valeurs[de]


## Choisit un dé, ou annule ce choix. Sans effet sur un dé gardé.
func basculer(de: int) -> void:
	match _etats[de]:
		Etat.EN_JEU:
			_etats[de] = Etat.CHOISI
		Etat.CHOISI:
			_etats[de] = Etat.EN_JEU


## Annule le choix en cours : ces dés peuvent être relancés.
func annuler_choix() -> void:
	for de in choisis():
		_etats[de] = Etat.EN_JEU


## Garde les dés choisis jusqu'à la fin du tour.
func garder_les_choisis() -> void:
	for de in choisis():
		_etats[de] = Etat.GARDE
	if gardes().size() == NOMBRE_DES:
		six_des_gardes.emit(_valeurs.duplicate())


func en_jeu() -> Array[int]:
	return _des_dans_etat(Etat.EN_JEU)


func choisis() -> Array[int]:
	return _des_dans_etat(Etat.CHOISI)


func gardes() -> Array[int]:
	return _des_dans_etat(Etat.GARDE)


func _des_dans_etat(etat: Etat) -> Array[int]:
	var resultat: Array[int] = []
	for de in NOMBRE_DES:
		if _etats[de] == etat:
			resultat.append(de)
	return resultat
