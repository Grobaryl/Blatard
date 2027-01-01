class_name Paquet
extends RefCounted
## Un jeu de 52 cartes et la main de chaque joueur. Aucun lien avec la scène.
## Une carte est un nombre de 0 à 51 : couleur = carte / 13, rang = carte % 13.

const NOMBRE_CARTES := 52
const COULEURS: Array[String] = ["pique", "cœur", "carreau", "trèfle"]
const RANGS: Array[String] = [
	"As", "2", "3", "4", "5", "6", "7", "8", "9", "10", "Valet", "Dame", "Roi"]

## Cartes piochées par chaque joueur, dans l'ordre. Leur effet est dans EffetsCartes.
var mains: Array[Array] = [[], []]
## Cartes utilisées. Elles ne reviennent pas dans la pioche.
var defausse: Array[int] = []

var _pile: Array[int] = []


func _init() -> void:
	_pile.assign(range(NOMBRE_CARTES))
	_pile.shuffle()


func reste() -> int:
	return _pile.size()


## Donne la carte du dessus à un joueur (0 ou 1). Renvoie -1 si la pioche est vide.
func piocher(joueur: int) -> int:
	if _pile.is_empty():
		return -1
	var carte: int = _pile.pop_back()
	mains[joueur].append(carte)
	return carte


## Passe une carte de la main d'un joueur à la défausse.
func defausser(joueur: int, place: int) -> void:
	defausse.append(mains[joueur].pop_at(place))


## Rouge : cœur ou carreau. Les autres cartes, pique et trèfle, sont noires.
static func est_rouge(carte: int) -> bool:
	return floori(carte / 13.0) in [1, 2]


static func rang(carte: int) -> int:
	return carte % 13


static func nom(carte: int) -> String:
	return "%s de %s" % [RANGS[carte % 13], COULEURS[floori(carte / 13.0)]]
