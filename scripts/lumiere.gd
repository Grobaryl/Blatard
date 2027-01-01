class_name Lumiere
extends RefCounted
## Règles du dé des ténèbres et des dés de lumière. Aucun lien avec la scène : que du calcul.
## Un dé de lumière est désigné par sa place dans la réserve du joueur.

## Les dés de lumière ne font jamais sortir le total de ces limites.
const TOTAL_MIN := 6
const TOTAL_MAX := 36
## Nombre de dés gardés à la valeur des ténèbres pour gagner un dé de lumière.
const DES_REQUIS := 3
## Vrai : le dé gagné peut servir dès le tour où il est gagné.
const GAIN_UTILISABLE_DE_SUITE := true

## Valeur du dé des ténèbres, la même pour les deux joueurs. 0 : pas encore lancé.
var tenebres := 0
## Pour chaque joueur, les valeurs de ses dés de lumière.
var reserves: Array[Array] = [[], []]

# Usage de chaque dé pour l'action en cours : 1 ajouté, -1 retiré, 0 inutilisé.
var _usages: Array[int] = []
var _joueur := 0


## Nombre de gains obtenus avec les six dés gardés : un seul par tour au plus.
static func des_gagnes(valeurs: Array[int], valeur_tenebres: int) -> int:
	return 1 if valeurs.count(valeur_tenebres) >= DES_REQUIS else 0


## Ramène dans les limites un total déjà modifié par tous les dés choisis.
static func borner(total: int) -> int:
	return clampi(total, TOTAL_MIN, TOTAL_MAX)


## Points de lumière perdus parce que le total dépasse une limite.
static func points_gaspilles(total: int) -> int:
	return absi(total - borner(total))


## Vrai si des dés de lumière peuvent s'ajouter à une attaque qui a fait ces dégâts.
## Une attaque ratée compte aussi. Pour l'interdire : « return degats > 0 ».
static func peut_renforcer(_degats: int) -> bool:
	return true


## Donne au joueur les dés gagnés avec les six dés gardés, et renvoie leur nombre.
## « par_gain » est le nombre de dés que rapporte un gain.
func gagner(joueur: int, valeurs: Array[int], par_gain := 1) -> int:
	var nombre := des_gagnes(valeurs, tenebres) * par_gain
	for i in nombre:
		reserves[joueur].append(tenebres)
	return nombre


## Commence un choix. Renvoie les places des dés que le joueur peut utiliser.
func commencer_choix(joueur: int, gagnes_a_l_instant := 0) -> Array[int]:
	_joueur = joueur
	_usages.resize(reserves[joueur].size())
	_usages.fill(0)
	var nombre := _usages.size()
	if not GAIN_UTILISABLE_DE_SUITE:
		nombre -= gagnes_a_l_instant
	var places: Array[int] = []
	places.assign(range(nombre))
	return places


## Passe un dé à l'usage suivant : ajouté, puis retiré si c'est permis, puis inutilisé.
func changer_usage(place: int, retrait_permis: bool) -> int:
	match _usages[place]:
		0:
			_usages[place] = 1
		1:
			_usages[place] = -1 if retrait_permis else 0
		_:
			_usages[place] = 0
	return _usages[place]


## Somme des dés choisis, ajoutés ou retirés.
func modification() -> int:
	var somme := 0
	for place in _usages.size():
		somme += _usages[place] * (reserves[_joueur][place] as int)
	return somme


func places_choisies() -> Array[int]:
	var places: Array[int] = []
	for place in _usages.size():
		if _usages[place] != 0:
			places.append(place)
	return places


## Termine le choix : les dés utilisés sont perdus. Renvoie leurs anciennes places.
func consommer() -> Array[int]:
	var places := places_choisies()
	for i in range(places.size() - 1, -1, -1):
		reserves[_joueur].remove_at(places[i])
	_usages.clear()
	return places
