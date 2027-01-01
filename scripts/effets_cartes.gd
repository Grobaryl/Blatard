class_name EffetsCartes
extends RefCounted
## Dit quand une carte peut être jouée, et pour quoi. Aucun lien avec la scène : que du calcul.
## Couleur, après un lancer : une rouge oblige le lanceur à garder un dé de plus, une noire
## fait relancer les dés. Valeur, à tout moment : l'as échange les scores, le valet, la dame
## et le roi donnent une pièce d'échecs. Les autres cartes n'ont que leur couleur.

enum Usage { COULEUR, VALEUR }
## Lancer sur lequel une carte peut être jouée pour sa couleur, une fois les dés arrêtés.
enum Moment { AUCUN, CHOIX_DES_DES, ATTAQUE }

const RANG_AS := 0
## Les cartes qui peuvent changer ce que donne un total : as, valet et dame.
const RANGS_AVANT_TOTAL: Array[int] = [RANG_AS, 10, 11]

## Cartes rouges jouées sur le lancer en cours.
var rouges := 0
## Nombre de dés du lancer en cours.
var des_lances := 0
## Joueur qui a lancé les dés.
var lanceur := 0
var moment := Moment.AUCUN
## Vrai quand le jeu attend un clic, dés arrêtés : les cartes sont jouables pour leur valeur.
var en_attente := false

var _pieces: PiecesEchecs


func _init(pieces := PiecesEchecs.new()) -> void:
	_pieces = pieces


## À appeler quand les dés s'arrêtent. Les cartes rouges du lancer précédent ne comptent plus.
func commencer_lancer(joueur: int, nombre_des: int, nouveau_moment: Moment) -> void:
	rouges = 0
	lanceur = joueur
	des_lances = nombre_des
	moment = nouveau_moment


## À appeler dès que les dés bougent ou que le choix est fait : plus aucune carte n'est jouable.
func fermer() -> void:
	moment = Moment.AUCUN
	en_attente = false


## Nombre de dés que le joueur doit garder au moins sur ce lancer.
func minimum_a_garder() -> int:
	return mini(1 + rouges, des_lances)


## Ce que la carte permet de faire maintenant. Vide : elle n'est pas jouable.
func usages(carte: int, proprietaire: int) -> Array[Usage]:
	var resultat: Array[Usage] = []
	if moment != Moment.AUCUN:
		var permis := _rouge_permise(proprietaire) if Paquet.est_rouge(carte) else _noire_permise(proprietaire)
		if permis:
			resultat.append(Usage.COULEUR)
	if en_attente and _valeur_permise(carte, proprietaire):
		resultat.append(Usage.VALEUR)
	return resultat


func jouer_rouge() -> void:
	rouges += 1


## En attaque, les dés sont gardés tout seuls : il faut une pause pour laisser jouer une noire,
## mais seulement si un joueur en possède une.
static func pause_en_attaque(mains: Array[Array]) -> bool:
	for main in mains:
		for carte: int in main:
			if not Paquet.est_rouge(carte):
				return true
	return false


## Une fois les six dés gardés, il faut une pause avant de compter le total, mais seulement
## si un joueur peut jouer une carte qui change ce qu'il donne.
func pause_avant_total(mains: Array[Array]) -> bool:
	for joueur in mains.size():
		for carte: int in mains[joueur]:
			if Paquet.rang(carte) in RANGS_AVANT_TOTAL and _valeur_permise(carte, joueur):
				return true
	return false


# Chacun joue ses propres cartes, à son tour ou non, sauf pour une pièce qu'il a déjà.
func _valeur_permise(carte: int, proprietaire: int) -> bool:
	var rang := Paquet.rang(carte)
	if rang == RANG_AS:
		return true
	var piece: int = PiecesEchecs.PIECES_DES_RANGS.get(rang, PiecesEchecs.AUCUN)
	return piece != PiecesEchecs.AUCUN and not _pieces.possede(proprietaire, piece)


# Seul l'adversaire du lanceur joue une rouge, et jamais en attaque.
func _rouge_permise(proprietaire: int) -> bool:
	return (proprietaire != lanceur
			and moment == Moment.CHOIX_DES_DES
			and minimum_a_garder() < des_lances)


# Les deux joueurs peuvent jouer une noire, sur n'importe quel lancer, attaque comprise.
func _noire_permise(_proprietaire: int) -> bool:
	return true
