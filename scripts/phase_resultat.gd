class_name PhaseResultat
extends Node
## Résout les six dés gardés : échec, réussite ou septième dé. Puis applique ce que choisit le
## joueur : piocher, diviser, blesser ou se soigner. L'attaque est dans PhaseAttaque.
## Les règles sont dans Regles et PiecesEchecs.

## Émis quand les six dés gardés sont résolus. « valeur » est l'écart noté, le résultat
## du dé supplémentaire ou le nombre de points perdus, selon le cas.
signal tour_resolu(joueur: int, cas: Regles.Cas, total: int, valeur: int)
## Un joueur doit perdre des points, puis la main passe.
signal points_perdus(joueur: int, points: int)
## Il ne reste rien à faire : la main passe.
signal tour_termine

var _etat: EtatPartie
var _affichage: Affichage
var _cartes: JeuCartes
var _issue: PiecesEchecs.Issue

@onready var _lanceur_bonus: Lanceur = $"../DeBonus"
@onready var _pieces_table: PiecesTable = $"../Pieces"
@onready var _compteur: Compteur = $"../Compteur"
@onready var _synchro: Synchro = $"../Synchro"


func _init(etat: EtatPartie, affichage: Affichage, cartes: JeuCartes) -> void:
	_etat = etat
	_affichage = affichage
	_cartes = cartes


# --- Résultat des six dés ---

func resoudre(total: int) -> void:
	var joueur := _etat.joueur
	_etat.total = total
	_issue = _etat.pieces.prevoir(joueur, total)
	_etat.pieces.appliquer(_issue)
	for piece in _issue.perdues:
		_pieces_table.retirer(piece)
		_synchro.repeter(_pieces_table, &"retirer", [piece])
	_affichage.donner_consigne(Textes.effet_pieces(_issue, total))
	match Regles.cas(total):
		Regles.Cas.REUSSITE:
			_reussir(Regles.Cas.REUSSITE, Regles.ecart_reussite(total))
		Regles.Cas.REUSSITE_EXACTE when not _issue.septieme_de:
			_reussir(Regles.Cas.REUSSITE_EXACTE, 0)
		Regles.Cas.REUSSITE_EXACTE:
			_affichage.afficher_total(total, "Réussite ! Lance un dé de plus", Affichage.COULEUR_REUSSITE,
					"Réussite ! Un dé de plus à lancer")
			_etat.etape = EtatPartie.Etape.BONUS
			_affichage.proposer_lancer("Lancer le dé")
		Regles.Cas.ECHEC:
			var perte := Regles.points_perdus(total)
			_affichage.afficher_total(total, "Échec : tu perds %s" % Textes.points(perte),
					Affichage.COULEUR_ECHEC,
					"Échec : le joueur %d perd %s" % [joueur + 1, Textes.points(perte)])
			tour_resolu.emit(joueur, Regles.Cas.ECHEC, total, perte)
			points_perdus.emit(joueur, perte)


## Le septième dé s'est arrêté.
func noter_bonus(valeurs: Array[int]) -> void:
	_reussir(Regles.Cas.REUSSITE_EXACTE, valeurs[0])
	_affichage.afficher_total(_etat.total, "Réussite ! Résultat du dé : %d" % valeurs[0],
			Affichage.COULEUR_REUSSITE)
	_affichage.preparer_bonus(valeurs[0])


func _reussir(cas: Regles.Cas, valeur: int) -> void:
	var joueur := _etat.joueur
	_etat.valeurs_notees[joueur] = valeur
	if PiecesEchecs.Action.ATTAQUER in _issue.actions:
		_affichage.afficher_total(_etat.total, "Réussite ! Valeur notée : %d" % valeur,
				Affichage.COULEUR_REUSSITE)
	else:
		_affichage.afficher_total(_etat.total, "Réussite !", Affichage.COULEUR_REUSSITE)
	tour_resolu.emit(joueur, cas, _etat.total, valeur)
	_etat.etape = EtatPartie.Etape.DECIDER
	_affichage.bouton.hide()
	_affichage.preparer_pioche(_etat.paquet.reste())
	if _issue.actions == [PiecesEchecs.Action.PIOCHER] and _etat.paquet.reste() == 0:
		_affichage.afficher_total(_etat.total, "Réussite, mais la pioche est vide",
				Affichage.COULEUR_REUSSITE)
		tour_termine.emit()
	else:
		_affichage.ouvrir_choix(_issue.actions)


# --- Choix du joueur ---

## Ferme le choix et passe à l'étape donnée. Renvoie faux si le choix a déjà été fait.
func terminer_choix(suite := EtatPartie.Etape.FIN_DE_TOUR) -> bool:
	if _etat.etape != EtatPartie.Etape.DECIDER:
		return false
	_etat.etape = suite
	_cartes.fermer()
	_affichage.fermer_choix()
	_lanceur_bonus.des[0].retirer()
	return true


## La main passe quand la carte est posée.
func piocher() -> void:
	if _etat.paquet.reste() == 0 or not terminer_choix():
		return
	_affichage.afficher("Carte piochée", Paquet.nom(_cartes.tirer()), Affichage.COULEUR_REUSSITE)


## Divise les points de l'adversaire, avec la dame ou le fou.
func diviser() -> void:
	if not terminer_choix():
		return
	var adversaire := 1 - _etat.joueur
	var points := _compteur.valeur(adversaire)
	_faire_perdre("PV divisés par 2", points - PiecesEchecs.moitie(points))


## Inflige le résultat du septième dé.
func blesser() -> void:
	if terminer_choix():
		_faire_perdre("Blessures infligées", _etat.valeurs_notees[_etat.joueur])


## Gagne le résultat du septième dé.
func se_soigner() -> void:
	if not terminer_choix():
		return
	var joueur := _etat.joueur
	var demandes := _etat.valeurs_notees[joueur]
	var gagnes := _compteur.augmenter(joueur, demandes)
	var suite := " " + Textes.points(gagnes)
	if gagnes < demandes:
		suite += " (maximum %d)" % Compteur.VALEUR_MAX
	_affichage.afficher("Soin", "Tu gagnes" + suite, Affichage.COULEUR_REUSSITE,
			"Le joueur %d gagne" % (joueur + 1) + suite)
	tour_termine.emit()


func _faire_perdre(titre: String, points: int) -> void:
	_affichage.afficher(titre, "L'adversaire perd %s" % Textes.points(points),
			Affichage.COULEUR_REUSSITE, "Tu perds %s" % Textes.points(points))
	points_perdus.emit(1 - _etat.joueur, points)
