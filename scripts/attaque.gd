class_name Attaque
extends RefCounted
## Règles d'une attaque. Aucun lien avec la scène : les dés sont désignés par leur numéro.
## À chaque lancer, les dés qui montrent la valeur visée sont gardés.
## L'attaque s'arrête après un lancer sans aucune touche, ou quand tous les dés sont gardés.

const NOMBRE_DES := 6

var valeur_visee: int
var terminee := false

var _gardes: Array[int] = []


func _init(valeur: int) -> void:
	valeur_visee = valeur


## Numéros des dés en jeu qui montrent la valeur visée.
func touches_de(valeurs: Array[int]) -> Array[int]:
	var resultat: Array[int] = []
	for de in en_jeu():
		if valeurs[de] == valeur_visee:
			resultat.append(de)
	return resultat


## Garde les dés en jeu qui montrent la valeur visée, et renvoie leurs numéros.
func noter_lancer(valeurs: Array[int]) -> Array[int]:
	var touches := touches_de(valeurs)
	_gardes.append_array(touches)
	terminee = touches.is_empty() or tous_gardes()
	return touches


func en_jeu() -> Array[int]:
	var resultat: Array[int] = []
	for de in NOMBRE_DES:
		if de not in _gardes:
			resultat.append(de)
	return resultat


func nombre_gardes() -> int:
	return _gardes.size()


func tous_gardes() -> bool:
	return _gardes.size() == NOMBRE_DES


## Somme des dés gardés : ce que perd l'adversaire.
func degats() -> int:
	return _gardes.size() * valeur_visee
