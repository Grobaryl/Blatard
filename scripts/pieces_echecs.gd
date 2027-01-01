class_name PiecesEchecs
extends RefCounted
## Règles des pièces d'échecs gagnées avec un roi, une dame ou un valet. Que du calcul.
## Il n'existe qu'une pièce de chaque : la gagner quand l'autre joueur l'a, c'est la voler.

enum Piece { ROI, DAME, FOU }
enum Action { ATTAQUER, PIOCHER, DIVISER, BLESSER, SOIGNER }

const AUCUN := -1
## Pièce donnée par chaque rang de carte (voir Paquet) : valet, dame, roi.
const PIECES_DES_RANGS := { 10: Piece.FOU, 11: Piece.DAME, 12: Piece.ROI }


## Ce qu'un total entraîne pour le joueur.
class Issue:
	## Ce que le joueur peut faire. Vide en cas d'échec.
	var actions: Array[Action] = []
	## Vrai s'il faut d'abord lancer le septième dé.
	var septieme_de := false
	var perdues: Array[Piece] = []


## Joueur qui possède chaque pièce, ou AUCUN.
var proprietaires: Array[int] = [AUCUN, AUCUN, AUCUN]


func possede(joueur: int, piece: Piece) -> bool:
	return proprietaires[piece] == joueur


func donner(piece: Piece, joueur: int) -> void:
	proprietaires[piece] = joueur


## Avec le roi, chaque gain donne deux dés de lumière au lieu d'un.
## Le roi n'est jamais perdu, seulement volé.
func des_par_gain(joueur: int) -> int:
	return 2 if possede(joueur, Piece.ROI) else 1


static func moitie(points: int) -> int:
	return floori(points / 2.0)


## Calcule l'issue d'un total, sans rien changer.
## La dame demande 30 ou plus, le fou 12 ou moins. Sinon, la pièce est perdue.
func prevoir(joueur: int, total: int) -> Issue:
	var dame := possede(joueur, Piece.DAME)
	var fou := possede(joueur, Piece.FOU)
	var divise := (dame and total >= Regles.SEUIL_HAUT) or (fou and total <= Regles.SEUIL_BAS)
	var issue := Issue.new()
	if dame and total < Regles.SEUIL_HAUT:
		issue.perdues.append(Piece.DAME)
	if fou and total > Regles.SEUIL_BAS:
		issue.perdues.append(Piece.FOU)
	var cas := Regles.cas(total)
	if cas == Regles.Cas.ECHEC:
		return issue
	var exacte := cas == Regles.Cas.REUSSITE_EXACTE
	if divise:
		issue.actions = _actions_division(exacte)
	else:
		issue.septieme_de = exacte
		issue.actions = _actions_sans_attaque(exacte) if dame or fou else _actions_normales(exacte)
	return issue


func appliquer(issue: Issue) -> void:
	for piece in issue.perdues:
		proprietaires[piece] = AUCUN


func _actions_normales(exacte: bool) -> Array[Action]:
	if exacte:
		return [Action.BLESSER, Action.SOIGNER]
	return [Action.ATTAQUER, Action.PIOCHER]


# À 12 ou 30 exactement, la division remplace le septième dé et ses deux choix.
func _actions_division(exacte: bool) -> Array[Action]:
	if exacte:
		return [Action.DIVISER]
	return [Action.DIVISER, Action.PIOCHER]


# Blesser avec le septième dé compte comme une attaque.
func _actions_sans_attaque(exacte: bool) -> Array[Action]:
	if exacte:
		return [Action.SOIGNER]
	return [Action.PIOCHER]
