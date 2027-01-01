class_name JeuCartes
extends Node
## Ouvre et ferme le jeu des cartes, applique celle qui est jouée et en donne de nouvelles.
## Chaque fois que le jeu attend un clic, les deux joueurs peuvent jouer une carte pour sa valeur.
## Après chaque lancer, les cartes peuvent aussi gêner le lanceur ou faire relancer les dés.
## Les règles sont dans EffetsCartes et Paquet.

## Les dés viennent de s'arrêter : l'adversaire peut vouloir jouer une carte.
signal lancer_ouvert
## Le lanceur doit garder un dé de plus.
signal rouge_jouee
## Les dés qui viennent d'être lancés repartent.
signal noire_jouee(joueur: int)
## Le roi, la dame ou le fou a changé de propriétaire.
signal piece_donnee

var _etat: EtatPartie
var _affichage: Affichage

@onready var _pioche: Pioche = $"../Pioche"
@onready var _pieces_table: PiecesTable = $"../Pieces"
@onready var _compteur: Compteur = $"../Compteur"
@onready var _selection_cartes: SelectionCartes = $"../SelectionCartes"
@onready var _panneau_carte: PanneauCarte = get_parent().get_node("%PanneauCarte")
@onready var _synchro: Synchro = $"../Synchro"


func _init(etat: EtatPartie, affichage: Affichage) -> void:
	_etat = etat
	_affichage = affichage


# --- Cartes jouables ---

## Après un lancer : les cartes deviennent jouables pour leur couleur et leur valeur.
func ouvrir(des_lances: int, moment: EffetsCartes.Moment) -> void:
	_etat.effets.commencer_lancer(_etat.joueur, des_lances, moment)
	attendre_clic()
	lancer_ouvert.emit()


## Le jeu attend un clic : les cartes deviennent jouables pour leur valeur.
func attendre_clic() -> void:
	_etat.effets.en_attente = true
	_actualiser()


func fermer() -> void:
	_etat.effets.fermer()
	_actualiser()


func _actualiser() -> void:
	var posees: Array[Carte] = []
	var jouables: Array[Carte] = []
	for joueur in 2:
		for carte: Carte in _pioche.cartes[joueur]:
			posees.append(carte)
			if not _etat.effets.usages(carte.numero, joueur).is_empty():
				jouables.append(carte)
	_selection_cartes.posees = posees
	_selection_cartes.jouables = jouables


# --- Textes ---

## Montre une carte en grand, avec ce qu'elle permet.
func montrer(carte: Carte) -> void:
	var joueur := _pioche.proprietaire(carte)
	_panneau_carte.ouvrir(carte, joueur, _textes_usages(carte.numero, joueur))


## Pour chaque carte jouable du joueur, le texte de chaque usage permis.
func textes_jouables(joueur: int) -> Dictionary:
	var textes := {}
	for carte: int in _etat.paquet.mains[joueur]:
		var effets := _textes_usages(carte, joueur)
		if not effets.is_empty():
			textes[carte] = effets
	return textes


func _textes_usages(carte: int, joueur: int) -> Dictionary[EffetsCartes.Usage, String]:
	var effets: Dictionary[EffetsCartes.Usage, String] = {}
	for usage in _etat.effets.usages(carte, joueur):
		effets[usage] = _texte_valeur(carte, joueur) if usage == EffetsCartes.Usage.VALEUR \
				else Textes.couleur_carte(carte, _etat.effets)
	return effets


func _texte_valeur(carte: int, joueur: int) -> String:
	if Paquet.rang(carte) == EffetsCartes.RANG_AS:
		return Textes.valeur_as(_compteur.valeur(1), _compteur.valeur(0))
	var piece: PiecesEchecs.Piece = PiecesEchecs.PIECES_DES_RANGS[Paquet.rang(carte)]
	return Textes.valeur_piece(piece, _etat.pieces.possede(1 - joueur, piece))


# --- Jouer une carte ---

func utiliser(carte: Carte, usage: EffetsCartes.Usage) -> void:
	var joueur := _pioche.proprietaire(carte)
	if joueur < 0 or usage not in _etat.effets.usages(carte.numero, joueur):
		return
	_affichage.cacher_annonce()
	var place: int = _pioche.cartes[joueur].find(carte)
	_etat.paquet.defausser(joueur, place)
	_pioche.defausser(joueur, place)
	_synchro.repeter(_pioche, &"defausser", [joueur, place])
	if usage == EffetsCartes.Usage.VALEUR:
		_appliquer_valeur(carte, joueur)
	elif Paquet.est_rouge(carte.numero):
		_etat.effets.jouer_rouge()
		_actualiser()
		rouge_jouee.emit()
	else:
		noire_jouee.emit(joueur)


# Effet d'un as, d'un roi, d'une dame ou d'un valet. Le choix en cours n'est pas touché.
# Un total déjà validé n'est pas recalculé : la pièce comptera au tour suivant.
func _appliquer_valeur(carte: Carte, joueur: int) -> void:
	var rang := Paquet.rang(carte.numero)
	if rang == EffetsCartes.RANG_AS:
		_compteur.echanger()
		_annoncer(carte, "les points des deux joueurs sont échangés")
	else:
		var piece: PiecesEchecs.Piece = PiecesEchecs.PIECES_DES_RANGS[rang]
		var volee := _etat.pieces.possede(1 - joueur, piece)
		_etat.pieces.donner(piece, joueur)
		_pieces_table.donner(piece, joueur, carte.global_position)
		_synchro.repeter(_pieces_table, &"donner", [piece, joueur, carte.global_position])
		_annoncer(carte, "le joueur %d %s %s" % [
				joueur + 1, "vole" if volee else "gagne", Textes.NOMS_PIECES[piece]])
		piece_donnee.emit()
	_actualiser()


func _annoncer(carte: Carte, effet: String) -> void:
	_affichage.annoncer("%s : %s" % [Paquet.nom(carte.numero), effet])


# --- Pioche ---

## Donne au joueur la première carte de la pioche, et renvoie son numéro.
func tirer() -> int:
	var carte := _etat.paquet.piocher(_etat.joueur)
	_pioche.afficher_reste(_etat.paquet.reste())
	_pioche.donner(carte, _etat.joueur)
	_synchro.repeter(_pioche, &"afficher_reste", [_etat.paquet.reste()])
	_synchro.repeter(_pioche, &"donner", [carte, _etat.joueur])
	return carte
