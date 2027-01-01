extends Node3D
## Enchaîne les étapes d'une partie. À chaque tour, le joueur lance, garde des dés et relance
## le reste. En cas de réussite, il attaque ou pioche une carte. Sur un 12 ou un 30, il lance
## un septième dé, puis blesse l'adversaire ou se soigne du résultat. Puis la main passe.
## Ses dés de lumière peuvent changer le total des six dés ou renforcer une attaque.
## Chaque fois que le jeu attend un clic, les deux joueurs peuvent jouer une carte pour sa valeur.
## Après chaque lancer, les cartes peuvent aussi gêner le lanceur ou faire relancer les dés.
## Les règles sont dans Tour, Regles, Attaque, Paquet, EffetsCartes, PiecesEchecs et Lumiere ; la physique dans Lanceur.
## À deux PC, seul celui de l'hôte déroule la partie ; Synchro la montre à l'invité.

## Émis quand les six dés gardés sont résolus. « valeur » est l'écart noté, le résultat
## du dé supplémentaire ou le nombre de points perdus, selon le cas.
signal tour_resolu(joueur: int, cas: Regles.Cas, total: int, valeur: int)
## Émis à la fin d'une attaque.
signal attaque_terminee(joueur: int, degats: int)
signal partie_gagnee(joueur: int)

enum Etape {
	TENEBRES, LANCER, CHOISIR, MODIFIER, BONUS, DECIDER, ATTAQUER, PAUSE_ATTAQUE, RENFORCER, FIN_DE_TOUR, PARTIE_FINIE,
}

const COULEUR_REUSSITE := Color(0.62, 0.95, 0.5)
const COULEUR_ECHEC := Color(1, 0.5, 0.4)
const COULEUR_CARTE := Color(1, 0.85, 0.45)
## Article et nom de chaque pièce, dans l'ordre de PiecesEchecs.Piece.
const NOMS_PIECES: Array[String] = ["le roi", "la dame", "le fou"]
## Temps avant que « Attaquer » et « Piocher » réagissent : un double-clic sur le bouton
## précédent ne doit pas choisir à la place du joueur.
const DELAI_DOUBLE_CLIC := 0.4
## À deux PC, temps laissé à l'adversaire pour jouer une carte avant que le joueur puisse
## continuer, et temps maximal s'il est en train d'en lire une. En millisecondes.
const DELAI_REFLEXION := 3000
const DELAI_LECTURE_CARTE := 10000
## Ce que Synchro recopie sur l'écran de chaque joueur.
const NOEUDS_ECRAN: Array[StringName] = [
	&"Resultat", &"Total", &"Detail", &"ValeurTenebres", &"AideTenebres", &"AnnonceCarte",
	&"Consigne", &"Avertissement", &"BoutonLancer", &"Choix", &"BoutonAttaquer", &"BoutonPiocher",
	&"BoutonDiviser", &"BoutonBlesser", &"BoutonSoigner", &"Fin", &"Vitoire",
]

## Dernière valeur notée par chaque joueur après une réussite. C'est la valeur visée en attaque,
## ou le résultat du septième dé après un 12 ou un 30.
var valeurs_notees: Array[int] = [0, 0]
## La pioche et les cartes de chaque joueur.
var paquet := Paquet.new()
## La valeur des ténèbres et les dés de lumière de chaque joueur.
var lumiere := Lumiere.new()
## Qui possède le roi, la dame et le fou.
var pieces := PiecesEchecs.new()

var _etape := Etape.LANCER
var _total := 0
var _attaque: Attaque
var _effets := EffetsCartes.new(pieces)
var _issue: PiecesEchecs.Issue
# Le lancer d'attaque en attente, pendant la pause qui permet de jouer une carte noire.
var _valeurs_en_attente: Array[int] = []
# Le détail du résultat, tel que le lit l'adversaire sur son propre PC.
var _detail_adverse := ""
# À deux PC : moment où le joueur pourra continuer, et si une lecture a déjà prolongé l'attente.
var _fin_reflexion := 0
var _reflexion_prolongee := false

@onready var _tour: Tour = $Tour
@onready var _lanceur: Lanceur = $Des
@onready var _lanceur_bonus: Lanceur = $DeBonus
@onready var _lanceur_tenebres: Lanceur = $DeTenebres
@onready var _reserve: ReserveLumiere = $ReserveLumiere
@onready var _selection: SelectionDes = $SelectionDes
@onready var _pieces_table: PiecesTable = $Pieces
@onready var _selection_cartes: SelectionCartes = $SelectionCartes
@onready var _panneau_carte: PanneauCarte = %PanneauCarte
@onready var _compteur: Compteur = $Compteur
@onready var _pioche: Pioche = $Pioche
@onready var _vue: Vue = $Vue
@onready var _bouton: Button = %BoutonLancer
@onready var _choix: Control = %Choix
@onready var _bouton_attaquer: Button = %BoutonAttaquer
@onready var _bouton_piocher: Button = %BoutonPiocher
@onready var _bouton_diviser: Button = %BoutonDiviser
@onready var _bouton_blesser: Button = %BoutonBlesser
@onready var _bouton_soigner: Button = %BoutonSoigner
@onready var _consigne: Label = %Consigne
@onready var _annonce_carte: Label = %AnnonceCarte
@onready var _avertissement: Label = %Avertissement
@onready var _texte_tenebres: Label = %ValeurTenebres
@onready var _aide_tenebres: Label = %AideTenebres
@onready var _resultat: Control = %Resultat
@onready var _texte_total: Label = %Total
@onready var _texte_detail: Label = %Detail
@onready var _fin: Control = %Fin
@onready var _texte_vitoire: Label = %Vitoire
@onready var _bouton_rejouer: Button = %BoutonRejouer
@onready var _bouton_menu: Button = %BoutonMenu
@onready var _synchro: Synchro = $Synchro


func _ready() -> void:
	if Reseau.en_reseau():
		_vue.fixer(Reseau.joueur_local())
	if Reseau.mode == Reseau.Mode.INVITE:
		_synchro.preparer_invite()
		return
	_connecter()
	_pioche.afficher_reste(paquet.reste())
	if Reseau.mode == Reseau.Mode.HOTE:
		_synchro.lire_ecran = ecran_pour
		_synchro.action_demandee.connect(_sur_action_demandee)
		await _synchro.preparer_hote()
	else:
		_selection.de_clique.connect(_sur_de_clique)
		_selection_cartes.carte_cliquee.connect(_montrer_carte)
		_panneau_carte.utilisee.connect(_utiliser_carte)
	_commencer_tour(_lanceur.joueur)


func _connecter() -> void:
	_bouton.pressed.connect(_sur_bouton)
	_bouton_attaquer.pressed.connect(_commencer_attaque)
	_bouton_piocher.pressed.connect(_piocher)
	_bouton_diviser.pressed.connect(_diviser)
	_bouton_blesser.pressed.connect(_blesser)
	_bouton_soigner.pressed.connect(_se_soigner)
	_bouton_rejouer.pressed.connect(_rejouer)
	_bouton_menu.pressed.connect(Reseau.revenir_au_menu)
	_lanceur.lancer_termine.connect(_sur_lancer_termine)
	_lanceur.rangement_termine.connect(_sur_rangement_termine)
	_lanceur_bonus.lancer_termine.connect(_sur_bonus_termine)
	_lanceur_tenebres.lancer_termine.connect(_sur_tenebres_lancees)
	_lanceur_tenebres.rangement_termine.connect(_attendre_lancer)
	_tour.six_des_gardes.connect(_sur_six_des_gardes)
	_pioche.carte_posee.connect(_passer_la_main)
	_vue.depart.connect(_resultat.hide)
	_vue.depart.connect(_consigne.hide)
	_vue.depart.connect(_annonce_carte.hide)
	_vue.arrivee.connect(_commencer_tour)


func _commencer_tour(joueur: int) -> void:
	_lanceur.joueur = joueur
	_lanceur_bonus.joueur = joueur
	_lanceur_bonus.des[0].retirer()
	_tour.commencer()
	if _doit_lancer_tenebres(joueur):
		_lancer_tenebres()
	else:
		_attendre_lancer()


func _attendre_lancer() -> void:
	_etape = Etape.LANCER
	_afficher_tenebres()
	_proposer_lancer("Lancer les dés")


func _proposer_lancer(texte: String) -> void:
	_bouton.text = texte
	_bouton.disabled = false
	_bouton.show()
	_attendre_clic()


func _sur_bouton() -> void:
	_bouton.disabled = true
	_annonce_carte.hide()
	match _etape:
		Etape.LANCER:
			_fermer_cartes()
			_lanceur.lancer(_tour.en_jeu())
		Etape.CHOISIR:
			_ranger_les_choisis()
		Etape.BONUS:
			_fermer_cartes()
			_lanceur_bonus.lancer([0])
		Etape.ATTAQUER:
			_fermer_cartes()
			_lanceur.lancer(_attaque.en_jeu())
		Etape.PAUSE_ATTAQUE:
			_finir_pause()
			_noter_attaque(_valeurs_en_attente)
		Etape.MODIFIER:
			_fermer_cartes()
			_resoudre(Lumiere.borner(_total + _utiliser_lumiere()))
		Etape.RENFORCER:
			_fermer_cartes()
			_infliger(_attaque.degats() + _utiliser_lumiere())


func _sur_lancer_termine(valeurs: Array[int]) -> void:
	if _etape == Etape.ATTAQUER:
		if EffetsCartes.pause_en_attaque(paquet.mains):
			_faire_pause(valeurs)
		else:
			_noter_attaque(valeurs)
		return
	_resultat.hide()
	_tour.noter_lancer(valeurs)
	_etape = Etape.CHOISIR
	var candidats: Array[De] = []
	for de in _tour.en_jeu():
		candidats.append(_lanceur.des[de])
	_selection.candidats = candidats
	_ouvrir_cartes(candidats.size(), EffetsCartes.Moment.CHOIX_DES_DES)
	_afficher_choix()


func _sur_rangement_termine() -> void:
	if _etape == Etape.ATTAQUER:
		_poursuivre_attaque()
		return
	# Au sixième dé gardé, Tour émet six_des_gardes et il n'y a plus rien à relancer.
	_tour.garder_les_choisis()
	_lanceur.lancer(_tour.en_jeu())


# --- Choix des dés ---

func _sur_de_clique(de: De) -> void:
	if de is DeLumiere:
		_changer_usage(de)
		return
	_tour.basculer(_lanceur.des.find(de))
	de.choisi = not de.choisi
	_afficher_choix()


func _afficher_choix() -> void:
	var restants := _tour.en_jeu().size()
	var choisis := _tour.choisis().size()
	var minimum := _effets.minimum_a_garder()
	_bouton.disabled = choisis < minimum
	_consigne.visible = choisis < minimum
	if minimum == 1:
		_consigne.text = "Choisis au moins un dé à garder"
	else:
		_consigne.text = "Carte rouge : garde au moins %d dés (%d sur %d)" % [minimum, choisis, minimum]
	if choisis == 0:
		_bouton.text = "Relancer"
	elif restants == 0:
		_bouton.text = "Valider"
	else:
		_bouton.text = _texte_relance(restants)


func _ranger_les_choisis() -> void:
	var choisis := _tour.choisis()
	_fermer_choix_des_des()
	_lanceur.ranger(choisis, _tour.gardes().size())


func _fermer_choix_des_des() -> void:
	_selection.candidats = []
	_fermer_cartes()
	for de in _tour.choisis():
		_lanceur.des[de].choisi = false


# --- Cartes ---

func _ouvrir_cartes(des_lances: int, moment: EffetsCartes.Moment) -> void:
	_effets.commencer_lancer(_lanceur.joueur, des_lances, moment)
	_attendre_clic()
	_laisser_reflechir()


# Le jeu attend un clic : les cartes deviennent jouables pour leur valeur.
func _attendre_clic() -> void:
	_effets.en_attente = true
	_actualiser_cartes()


func _fermer_cartes() -> void:
	_effets.fermer()
	_actualiser_cartes()


func _actualiser_cartes() -> void:
	var posees: Array[Carte] = []
	var jouables: Array[Carte] = []
	for joueur in 2:
		for carte: Carte in _pioche.cartes[joueur]:
			posees.append(carte)
			if not _effets.usages(carte.numero, joueur).is_empty():
				jouables.append(carte)
	_selection_cartes.posees = posees
	_selection_cartes.jouables = jouables


func _montrer_carte(carte: Carte) -> void:
	var joueur := _pioche.proprietaire(carte)
	_panneau_carte.ouvrir(carte, joueur, _textes_usages(carte.numero, joueur))


func _textes_usages(carte: int, joueur: int) -> Dictionary[EffetsCartes.Usage, String]:
	var effets: Dictionary[EffetsCartes.Usage, String] = {}
	for usage in _effets.usages(carte, joueur):
		effets[usage] = _texte_valeur(carte, joueur) if usage == EffetsCartes.Usage.VALEUR \
				else _texte_couleur(carte)
	return effets


func _utiliser_carte(carte: Carte, usage: EffetsCartes.Usage) -> void:
	var joueur := _pioche.proprietaire(carte)
	if joueur < 0 or usage not in _effets.usages(carte.numero, joueur):
		return
	_annonce_carte.hide()
	var place: int = _pioche.cartes[joueur].find(carte)
	paquet.defausser(joueur, place)
	_pioche.defausser(joueur, place)
	_synchro.repeter(_pioche, &"defausser", [joueur, place])
	if usage == EffetsCartes.Usage.VALEUR:
		_appliquer_valeur(carte, joueur)
	elif Paquet.est_rouge(carte.numero):
		_effets.jouer_rouge()
		_actualiser_cartes()
		_afficher_choix()
	else:
		_relancer_le_lancer(joueur)


# Effet d'un as, d'un roi, d'une dame ou d'un valet. Le choix en cours n'est pas touché.
# Un total déjà validé n'est pas recalculé : la pièce comptera au tour suivant.
func _appliquer_valeur(carte: Carte, joueur: int) -> void:
	var rang := Paquet.rang(carte.numero)
	if rang == EffetsCartes.RANG_AS:
		_compteur.echanger()
		_annoncer(carte, "les points des deux joueurs sont échangés")
	else:
		var piece: PiecesEchecs.Piece = PiecesEchecs.PIECES_DES_RANGS[rang]
		var volee := pieces.possede(1 - joueur, piece)
		pieces.donner(piece, joueur)
		_pieces_table.donner(piece, joueur, carte.global_position)
		_synchro.repeter(_pieces_table, &"donner", [piece, joueur, carte.global_position])
		_annoncer(carte, "le joueur %d %s %s" % [
				joueur + 1, "vole" if volee else "gagne", NOMS_PIECES[piece]])
		# Après le sixième dé gardé, les dés de lumière du tour sont déjà donnés.
		if _tour.gardes().size() < Tour.NOMBRE_DES:
			_afficher_tenebres()
		if _etape == Etape.MODIFIER:
			_afficher_modification()
	_actualiser_cartes()


func _annoncer(carte: Carte, effet: String) -> void:
	_annonce_carte.text = "%s : %s" % [Paquet.nom(carte.numero), effet]
	_annonce_carte.show()


# Effet d'une carte noire : seuls les dés qui viennent d'être lancés repartent.
func _relancer_le_lancer(joueur: int) -> void:
	_bouton.disabled = true
	_consigne.hide()
	var texte := "Le joueur %d fait relancer les dés" % (joueur + 1)
	if _etape == Etape.PAUSE_ATTAQUE:
		_finir_pause()
		_afficher("Attaque : vise les %d" % _attaque.valeur_visee, texte, COULEUR_CARTE)
		_lanceur.lancer(_attaque.en_jeu())
	else:
		_fermer_choix_des_des()
		_tour.annuler_choix()
		_afficher("Carte noire", texte, COULEUR_CARTE)
		_lanceur.lancer(_tour.en_jeu())


func _texte_couleur(carte: int) -> String:
	if Paquet.est_rouge(carte):
		return "Le joueur %d devra garder au moins %d dés sur ce lancer." \
				% [_lanceur.joueur + 1, _effets.minimum_a_garder() + 1]
	var texte := "Relance le dé qui vient d'être lancé."
	if _effets.des_lances > 1:
		texte = "Relance les %d dés qui viennent d'être lancés." % _effets.des_lances
	if _effets.rouges > 0:
		texte += " Annule les cartes rouges jouées sur ce lancer."
	return texte


func _texte_valeur(carte: int, joueur: int) -> String:
	if Paquet.rang(carte) == EffetsCartes.RANG_AS:
		return "Échange les points : %d pour le joueur 1, %d pour le joueur 2." \
				% [_compteur.valeur(1), _compteur.valeur(0)]
	var piece: PiecesEchecs.Piece = PiecesEchecs.PIECES_DES_RANGS[Paquet.rang(carte)]
	var texte := "%s %s. " % [
			"Vole" if pieces.possede(1 - joueur, piece) else "Donne", NOMS_PIECES[piece]]
	match piece:
		PiecesEchecs.Piece.ROI:
			texte += "Tu gagnes deux dés de lumière au lieu d'un."
		PiecesEchecs.Piece.DAME:
			texte += "À 30 ou plus, tu divises les PV adverses par 2. En dessous, pas d'attaque et la dame est perdue."
		PiecesEchecs.Piece.FOU:
			texte += "À 12 ou moins, tu divises les PV adverses par 2. Au-dessus, pas d'attaque et le fou est perdu."
	return texte


# --- Dé des ténèbres ---

## Le dé est lancé à chaque tour du joueur 0. Sa valeur reste la même jusqu'au lancer suivant.
func _doit_lancer_tenebres(joueur: int) -> bool:
	return joueur == 0


func _lancer_tenebres() -> void:
	_etape = Etape.TENEBRES
	_bouton.text = "Lancer les dés"
	_bouton.disabled = true
	_bouton.show()
	_texte_tenebres.text = "Ténèbres : …"
	_aide_tenebres.text = ""
	_lanceur_tenebres.lancer([0])


func _sur_tenebres_lancees(valeurs: Array[int]) -> void:
	lumiere.tenebres = valeurs[0]
	_afficher_tenebres()
	_lanceur_tenebres.ranger([0], 0)


func _afficher_tenebres() -> void:
	_texte_tenebres.text = "Ténèbres : %d" % lumiere.tenebres
	var gain := "deux dés" if pieces.des_par_gain(_lanceur.joueur) == 2 else "un dé"
	_aide_tenebres.text = "Garde trois %d : %s de lumière" % [lumiere.tenebres, gain]


# --- Dés de lumière ---

func _sur_six_des_gardes(valeurs: Array[int]) -> void:
	var joueur := _lanceur.joueur
	_total = Regles.somme(valeurs)
	var gagnes := lumiere.gagner(joueur, valeurs, pieces.des_par_gain(joueur))
	for i in gagnes:
		var depart := _lanceur_tenebres.des[0].global_position
		_reserve.ajouter(lumiere.tenebres, joueur, depart)
		_synchro.repeter(_reserve, &"ajouter", [lumiere.tenebres, joueur, depart])
		_aide_tenebres.text = "Dé de lumière gagné !" if gagnes == 1 else "%d dés de lumière gagnés !" % gagnes
	if _proposer_lumiere(Etape.MODIFIER, gagnes) or _effets.pause_avant_total(paquet.mains):
		_etape = Etape.MODIFIER
		_afficher_modification()
		_laisser_reflechir()
	else:
		_resoudre(_total)


# Renvoie faux, sans rien afficher, si le joueur n'a aucun dé à utiliser.
func _proposer_lumiere(etape: Etape, gagnes := 0) -> bool:
	var joueur := _lanceur.joueur
	var candidats: Array[De] = []
	for place in lumiere.commencer_choix(joueur, gagnes):
		candidats.append(_reserve.des[joueur][place])
	if candidats.is_empty():
		return false
	_etape = etape
	_selection.candidats = candidats
	return true


func _changer_usage(de: DeLumiere) -> void:
	var place: int = _reserve.des[_lanceur.joueur].find(de)
	de.usage = lumiere.changer_usage(place, _etape == Etape.MODIFIER)
	if _etape == Etape.MODIFIER:
		_afficher_modification()
	else:
		_afficher_renfort()


func _afficher_modification() -> void:
	var brut := _total + lumiere.modification()
	var total := Lumiere.borner(brut)
	var titre := "Total : %s" % _operation(_total, lumiere.modification())
	match Regles.cas(total):
		Regles.Cas.REUSSITE:
			_afficher(titre, _texte_reussite_prevue(total), COULEUR_REUSSITE)
		Regles.Cas.REUSSITE_EXACTE:
			_afficher(titre, _texte_reussite_prevue(total), COULEUR_REUSSITE)
		Regles.Cas.ECHEC:
			_afficher(titre, "Échec, %s en moins%s" % [_points(Regles.points_perdus(total)),
					_texte_pertes(pieces.prevoir(_lanceur.joueur, total).perdues, ", ")], COULEUR_ECHEC)
	if _selection.candidats.is_empty():
		_proposer_lancer("Valider le total")
		_consigne.text = "Une carte peut encore être jouée avant de valider"
	else:
		_proposer_validation("Clique sur tes dés de lumière : ajouter, retirer, annuler")
	var gaspilles := Lumiere.points_gaspilles(brut)
	_consigne.visible = gaspilles == 0
	_avertissement.visible = gaspilles > 0
	_avertissement.text = _texte_gaspillage(gaspilles, lumiere.places_choisies().size(), total)


func _texte_reussite_prevue(total: int) -> String:
	var issue := pieces.prevoir(_lanceur.joueur, total)
	var suite := "valeur %d" % Regles.ecart_reussite(total)
	if PiecesEchecs.Action.DIVISER in issue.actions:
		suite = "PV adverses divisés par 2"
	elif issue.septieme_de:
		suite = "avec un dé de plus à lancer"
	elif PiecesEchecs.Action.ATTAQUER not in issue.actions:
		suite = "sans attaque"
	return "Réussite, %s%s" % [suite, _texte_pertes(issue.perdues, ", ")]


func _afficher_renfort() -> void:
	_afficher("Fin de l'attaque", "Dégâts : %s"
			% _operation(_attaque.degats(), lumiere.modification()), COULEUR_REUSSITE)
	_proposer_validation("Clique sur tes dés de lumière pour les ajouter aux dégâts")


func _proposer_validation(consigne: String) -> void:
	_proposer_lancer("Continuer" if lumiere.places_choisies().is_empty() else "Valider")
	_consigne.text = consigne
	_consigne.show()


# Enlève les dés choisis et renvoie ce qu'ils ajoutent ou retirent. Un dé ne sert qu'une fois.
func _utiliser_lumiere() -> int:
	var modification := lumiere.modification()
	_selection.candidats = []
	_consigne.hide()
	_avertissement.hide()
	var places := lumiere.consommer()
	_reserve.retirer(places, _lanceur.joueur)
	_synchro.repeter(_reserve, &"retirer", [places, _lanceur.joueur])
	return modification


# --- Résultat des six dés ---

func _resoudre(total: int) -> void:
	var joueur := _lanceur.joueur
	_total = total
	_issue = pieces.prevoir(joueur, _total)
	pieces.appliquer(_issue)
	for piece in _issue.perdues:
		_pieces_table.retirer(piece)
		_synchro.repeter(_pieces_table, &"retirer", [piece])
	_consigne.text = _texte_issue(_issue)
	_consigne.visible = _consigne.text != ""
	match Regles.cas(_total):
		Regles.Cas.REUSSITE:
			_reussir(Regles.Cas.REUSSITE, Regles.ecart_reussite(_total))
		Regles.Cas.REUSSITE_EXACTE when not _issue.septieme_de:
			_reussir(Regles.Cas.REUSSITE_EXACTE, 0)
		Regles.Cas.REUSSITE_EXACTE:
			_afficher_total("Réussite ! Lance un dé de plus", COULEUR_REUSSITE,
					"Réussite ! Un dé de plus à lancer")
			_etape = Etape.BONUS
			_proposer_lancer("Lancer le dé")
		Regles.Cas.ECHEC:
			var perte := Regles.points_perdus(_total)
			_afficher_total("Échec : tu perds %s" % _points(perte), COULEUR_ECHEC,
					"Échec : le joueur %d perd %s" % [joueur + 1, _points(perte)])
			tour_resolu.emit(joueur, Regles.Cas.ECHEC, _total, perte)
			_retirer_points(joueur, perte)


func _sur_bonus_termine(valeurs: Array[int]) -> void:
	_reussir(Regles.Cas.REUSSITE_EXACTE, valeurs[0])
	_afficher_total("Réussite ! Résultat du dé : %d" % valeurs[0], COULEUR_REUSSITE)
	_bouton_blesser.text = "Infliger %d blessure%s" % [valeurs[0], _pluriel(valeurs[0])]
	_bouton_soigner.text = "Se soigner de %d" % valeurs[0]


func _reussir(cas: Regles.Cas, valeur: int) -> void:
	var joueur := _lanceur.joueur
	valeurs_notees[joueur] = valeur
	if PiecesEchecs.Action.ATTAQUER in _issue.actions:
		_afficher_total("Réussite ! Valeur notée : %d" % valeur, COULEUR_REUSSITE)
	else:
		_afficher_total("Réussite !", COULEUR_REUSSITE)
	tour_resolu.emit(joueur, cas, _total, valeur)
	_etape = Etape.DECIDER
	_bouton.hide()
	_bouton_piocher.disabled = paquet.reste() == 0
	_bouton_piocher.text = "Pioche vide" if _bouton_piocher.disabled else "Piocher une carte"
	if _issue.actions == [PiecesEchecs.Action.PIOCHER] and paquet.reste() == 0:
		_afficher_total("Réussite, mais la pioche est vide", COULEUR_REUSSITE)
		_passer_la_main()
	else:
		_ouvrir_choix()


func _ouvrir_choix() -> void:
	_bouton_attaquer.visible = PiecesEchecs.Action.ATTAQUER in _issue.actions
	_bouton_piocher.visible = PiecesEchecs.Action.PIOCHER in _issue.actions
	_bouton_diviser.visible = PiecesEchecs.Action.DIVISER in _issue.actions
	_bouton_blesser.visible = PiecesEchecs.Action.BLESSER in _issue.actions
	_bouton_soigner.visible = PiecesEchecs.Action.SOIGNER in _issue.actions
	_attendre_clic()
	for bouton: Button in _choix.get_children():
		bouton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choix.show()
	await get_tree().create_timer(DELAI_DOUBLE_CLIC).timeout
	for bouton: Button in _choix.get_children():
		bouton.mouse_filter = Control.MOUSE_FILTER_STOP


func _fermer_choix() -> void:
	_fermer_cartes()
	_annonce_carte.hide()
	_choix.hide()
	_consigne.hide()


# --- Attaque ---

func _commencer_attaque() -> void:
	if _etape != Etape.DECIDER:
		return
	_etape = Etape.ATTAQUER
	_fermer_choix()
	_lanceur_bonus.des[0].retirer()
	_attaque = Attaque.new(valeurs_notees[_lanceur.joueur])
	_afficher_attaque()
	_proposer_lancer("Lancer les dés")


# Montre ce que donne le lancer, sans rien garder encore : une carte noire peut l'annuler.
func _faire_pause(valeurs: Array[int]) -> void:
	_etape = Etape.PAUSE_ATTAQUE
	_valeurs_en_attente = valeurs
	var touches := _attaque.touches_de(valeurs)
	for de in touches:
		_lanceur.des[de].choisi = true
	if touches.is_empty():
		_afficher("Attaque : vise les %d" % _attaque.valeur_visee,
				"Aucun %d : l'attaque va s'arrêter" % _attaque.valeur_visee, COULEUR_ECHEC)
	else:
		_afficher("Attaque : vise les %d" % _attaque.valeur_visee, "Dégâts : %s" % _operation(
				_attaque.degats(), touches.size() * _attaque.valeur_visee), COULEUR_REUSSITE)
	_consigne.text = "Une carte noire peut faire relancer ces dés"
	_consigne.show()
	_ouvrir_cartes(_attaque.en_jeu().size(), EffetsCartes.Moment.ATTAQUE)
	_proposer_lancer("Continuer")


func _finir_pause() -> void:
	_etape = Etape.ATTAQUER
	_consigne.hide()
	_fermer_cartes()
	for de in _attaque.en_jeu():
		_lanceur.des[de].choisi = false


func _noter_attaque(valeurs: Array[int]) -> void:
	var deja_gardes := _attaque.nombre_gardes()
	var touches := _attaque.noter_lancer(valeurs)
	if touches.is_empty():
		_finir_attaque()
		return
	_lanceur.ranger(touches, deja_gardes)
	_afficher_attaque()


func _poursuivre_attaque() -> void:
	if _attaque.tous_gardes():
		_six_des_en_attaque()
	else:
		_proposer_lancer(_texte_relance(_attaque.en_jeu().size()))


## Les six dés montrent la valeur visée : l'attaque se termine et l'adversaire
## perd six fois cette valeur.
func _six_des_en_attaque() -> void:
	_finir_attaque()


func _finir_attaque() -> void:
	if Lumiere.peut_renforcer(_attaque.degats()) and _proposer_lumiere(Etape.RENFORCER):
		_afficher_renfort()
	else:
		_infliger(_attaque.degats())


func _infliger(degats: int) -> void:
	var joueur := _lanceur.joueur
	if degats == 0:
		_afficher("Attaque ratée", "Aucun %d : pas de dégâts" % _attaque.valeur_visee, COULEUR_ECHEC)
	else:
		_afficher("Attaque terminée", "L'adversaire perd %s" % _points(degats), COULEUR_REUSSITE,
				"Tu perds %s" % _points(degats))
	attaque_terminee.emit(joueur, degats)
	_compteur.diminuer(1 - joueur, degats)
	if _compteur.valeur(1 - joueur) == 0:
		_finir_partie(joueur)
	elif _attaque.nombre_gardes() == 0:
		_piocher_sans_de_garde()
	else:
		_passer_la_main()


# Une attaque sans aucun dé gardé fait piocher une carte, même si un dé de lumière
# a fait des dégâts. La main passe quand la carte est posée.
func _piocher_sans_de_garde() -> void:
	_etape = Etape.FIN_DE_TOUR
	_annonce_carte.show()
	if paquet.reste() == 0:
		_annonce_carte.text = "Aucun dé gardé, mais la pioche est vide"
		_passer_la_main()
		return
	var carte := _tirer_carte()
	_annonce_carte.text = "Aucun dé gardé : le joueur %d pioche (%s)" \
			% [_lanceur.joueur + 1, Paquet.nom(carte)]


func _afficher_attaque() -> void:
	_afficher("Attaque : vise les %d" % _attaque.valeur_visee,
			"Dégâts : %d" % _attaque.degats(), COULEUR_REUSSITE)


# --- Diviser les points, avec la dame ou le fou ---

func _diviser() -> void:
	if not _terminer_choix():
		return
	var adversaire := 1 - _lanceur.joueur
	var points := _compteur.valeur(adversaire)
	var perte := points - PiecesEchecs.moitie(points)
	_afficher("PV divisés par 2", "L'adversaire perd %s" % _points(perte), COULEUR_REUSSITE,
			"Tu perds %s" % _points(perte))
	_retirer_points(adversaire, perte)


# --- Blesser ou se soigner, après un 12 ou un 30 ---

func _blesser() -> void:
	if not _terminer_choix():
		return
	var joueur := _lanceur.joueur
	var blessures := valeurs_notees[joueur]
	_afficher("Blessures infligées", "L'adversaire perd %s" % _points(blessures), COULEUR_REUSSITE,
			"Tu perds %s" % _points(blessures))
	_retirer_points(1 - joueur, blessures)


func _se_soigner() -> void:
	if not _terminer_choix():
		return
	var joueur := _lanceur.joueur
	var gagnes := _compteur.augmenter(joueur, valeurs_notees[joueur])
	var suite := " " + _points(gagnes)
	if gagnes < valeurs_notees[joueur]:
		suite += " (maximum %d)" % Compteur.VALEUR_MAX
	_afficher("Soin", "Tu gagnes" + suite, COULEUR_REUSSITE, "Le joueur %d gagne" % (joueur + 1) + suite)
	_passer_la_main()


# Renvoie faux si le choix a déjà été fait.
func _terminer_choix() -> bool:
	if _etape != Etape.DECIDER:
		return false
	_etape = Etape.FIN_DE_TOUR
	_fermer_choix()
	_lanceur_bonus.des[0].retirer()
	return true


# --- Pioche ---

func _piocher() -> void:
	if _etape != Etape.DECIDER or paquet.reste() == 0:
		return
	_etape = Etape.FIN_DE_TOUR
	_fermer_choix()
	_afficher("Carte piochée", Paquet.nom(_tirer_carte()), COULEUR_REUSSITE)


# Donne au joueur la première carte de la pioche, et renvoie son numéro.
func _tirer_carte() -> int:
	var joueur := _lanceur.joueur
	var carte := paquet.piocher(joueur)
	_pioche.afficher_reste(paquet.reste())
	_pioche.donner(carte, joueur)
	_synchro.repeter(_pioche, &"afficher_reste", [paquet.reste()])
	_synchro.repeter(_pioche, &"donner", [carte, joueur])
	return carte


# --- Fin du tour et de la partie ---

func _retirer_points(joueur: int, points: int) -> void:
	_compteur.diminuer(joueur, points)
	if _compteur.valeur(joueur) == 0:
		_finir_partie(1 - joueur)
	else:
		_passer_la_main()


func _passer_la_main() -> void:
	_etape = Etape.FIN_DE_TOUR
	_vue.aller_chez(1 - _lanceur.joueur)


func _finir_partie(gagnant: int) -> void:
	_etape = Etape.PARTIE_FINIE
	_bouton.hide()
	_annonce_carte.hide()
	# « Vitoire » est l'orthographe voulue pour ce jeu : ne pas la corriger.
	_texte_vitoire.text = "Joueur %d Vitoire" % (gagnant + 1)
	_fin.show()
	partie_gagnee.emit(gagnant)


# Recharger la scène remet tout à zéro : points, cartes, dés et caméra.
func _rejouer() -> void:
	if _bouton_rejouer.disabled:
		return
	_bouton_rejouer.disabled = true
	if Reseau.en_reseau():
		Reseau.commencer_partie()
	else:
		get_tree().reload_current_scene()


# --- Partie à deux PC, chez l'hôte ---

## Décrit ce que voit un joueur (0 ou 1) sur son PC. L'interface est écrite pour celui dont
## c'est le tour : l'autre ne reçoit ni ses boutons, ni ses consignes.
func ecran_pour(joueur: int) -> Dictionary:
	var actif := joueur == _lanceur.joueur
	var noeuds := {}
	for nom in NOEUDS_ECRAN:
		var noeud: Control = get_node("%" + nom)
		var proprietes := {&"visible": noeud.visible, &"modulate": noeud.modulate}
		if noeud is Label or noeud is Button:
			proprietes[&"text"] = noeud.get("text")
		if noeud is Button:
			proprietes[&"disabled"] = noeud.get("disabled")
		noeuds[nom] = proprietes
	if actif:
		noeuds[&"BoutonLancer"][&"disabled"] = _bouton.disabled or _adversaire_reflechit()
	else:
		noeuds[&"Detail"][&"text"] = _detail_adverse
		for nom: StringName in [&"BoutonLancer", &"Choix", &"Avertissement"]:
			noeuds[nom][&"visible"] = false
		if _etape in [Etape.CHOISIR, Etape.RENFORCER] or not _selection.candidats.is_empty():
			noeuds[&"Consigne"][&"visible"] = false
	var cartes := _textes_cartes(joueur)
	return {
		"noeuds": noeuds,
		"actif": actif,
		"info": _texte_info(joueur, cartes),
		"cartes": cartes,
		"points": [_compteur.valeur(0), _compteur.valeur(1)],
		"lumiere": _etape != Etape.CHOISIR,
		"candidats": _numeros_candidats(),
		"choisis": _lanceur.des.filter(func(de: De) -> bool: return de.choisi) \
				.map(func(de: De) -> int: return _lanceur.des.find(de)),
		"usages": _reserve.des.map(func(des: Array) -> Array:
			return des.map(func(de: DeLumiere) -> int: return de.usage)),
	}


# Numéros des dés cliquables : ceux du lancer, ou les places des dés de lumière du joueur.
func _numeros_candidats() -> Array:
	var source: Array = _lanceur.des if _etape == Etape.CHOISIR else _reserve.des[_lanceur.joueur]
	return _selection.candidats.map(func(de: De) -> int: return source.find(de))


# Pour chaque carte jouable du joueur, le texte de chaque usage permis.
func _textes_cartes(joueur: int) -> Dictionary:
	var textes := {}
	for carte: int in paquet.mains[joueur]:
		var effets := _textes_usages(carte, joueur)
		if not effets.is_empty():
			textes[carte] = effets
	return textes


func _texte_info(joueur: int, cartes: Dictionary) -> String:
	var texte := "Tu es le joueur %d\n" % (joueur + 1)
	if _etape == Etape.PARTIE_FINIE:
		return texte
	if joueur != _lanceur.joueur:
		texte += "Tour du joueur %d" % (_lanceur.joueur + 1)
		if not cartes.is_empty():
			texte += "\nTu peux jouer une carte"
	elif _adversaire_reflechit():
		texte += "L'adversaire peut jouer une carte…"
	else:
		texte += "C'est ton tour"
	return texte


# Un clic n'est suivi que si le joueur pourrait le faire sur l'interface, à cet instant.
func _sur_action_demandee(joueur: int, action: StringName, valeur: int, usage: int) -> void:
	match action:
		&"carte":
			for carte: Carte in _pioche.cartes[joueur]:
				if carte.numero == valeur:
					_utiliser_carte(carte, usage as EffetsCartes.Usage)
					return
		&"lire_carte":
			_sur_lecture_carte(joueur, valeur == 1)
		&"rejouer":
			if _etape == Etape.PARTIE_FINIE:
				_rejouer()
		_ when joueur == _lanceur.joueur:
			_suivre_action(action, valeur)


func _suivre_action(action: StringName, valeur: int) -> void:
	match action:
		&"de":
			if valeur >= 0 and valeur < _selection.candidats.size():
				_sur_de_clique(_selection.candidats[valeur])
		&"bouton":
			if not _adversaire_reflechit():
				_cliquer(_bouton, _bouton.visible)
		&"attaquer":
			_cliquer(_bouton_attaquer, _choix.visible)
		&"piocher":
			_cliquer(_bouton_piocher, _choix.visible)
		&"diviser":
			_cliquer(_bouton_diviser, _choix.visible)
		&"blesser":
			_cliquer(_bouton_blesser, _choix.visible)
		&"soigner":
			_cliquer(_bouton_soigner, _choix.visible)


func _cliquer(bouton: Button, affiche: bool) -> void:
	if affiche and bouton.visible and not bouton.disabled:
		bouton.pressed.emit()


# Sur deux PC, le joueur pourrait continuer avant que l'adversaire ait pu jouer une carte.
func _laisser_reflechir() -> void:
	_reflexion_prolongee = false
	_fin_reflexion = 0
	if Reseau.en_reseau() and not _textes_cartes(1 - _lanceur.joueur).is_empty():
		_fin_reflexion = Time.get_ticks_msec() + DELAI_REFLEXION


func _adversaire_reflechit() -> bool:
	return (_etape in [Etape.CHOISIR, Etape.MODIFIER, Etape.PAUSE_ATTAQUE]
			and Time.get_ticks_msec() < _fin_reflexion)


# Une lecture prolonge l'attente, une seule fois. La refermer y met fin.
func _sur_lecture_carte(joueur: int, ouverte: bool) -> void:
	if joueur == _lanceur.joueur:
		return
	if ouverte and not _reflexion_prolongee:
		_reflexion_prolongee = true
		_fin_reflexion = Time.get_ticks_msec() + DELAI_LECTURE_CARTE
	elif not ouverte:
		_fin_reflexion = 0


# --- Textes ---

# Explique en une phrase l'effet de la dame et du fou. Vide s'ils n'ont rien changé.
func _texte_issue(issue: PiecesEchecs.Issue) -> String:
	if issue.perdues.is_empty():
		if PiecesEchecs.Action.DIVISER not in issue.actions:
			return ""
		return "%s remplace l'attaque" % ("La dame" if _total >= Regles.SEUIL_HAUT else "Le fou")
	var texte := _texte_pertes(issue.perdues, "")
	texte = texte[0].to_upper() + texte.substr(1)
	if issue.perdues.size() == 1:
		texte += " (total au-dessus de 12)" if issue.perdues[0] == PiecesEchecs.Piece.FOU \
				else " (total en dessous de 30)"
	if not issue.actions.is_empty() and PiecesEchecs.Action.DIVISER not in issue.actions:
		texte += " : pas d'attaque"
	return texte


# Exemples : « dame perdue », « fou perdu », « dame et fou perdus ».
func _texte_pertes(perdues: Array[PiecesEchecs.Piece], debut: String) -> String:
	if perdues.is_empty():
		return ""
	if perdues.size() == 2:
		return debut + "dame et fou perdus"
	return debut + ("fou perdu" if perdues[0] == PiecesEchecs.Piece.FOU else "dame perdue")


func _afficher_total(detail: String, couleur: Color, detail_adverse := detail) -> void:
	_afficher("Total : %d" % _total, detail, couleur, detail_adverse)


# « detail_adverse » remplace le détail sur l'écran de l'autre joueur, à deux PC.
func _afficher(titre: String, detail: String, couleur: Color, detail_adverse := detail) -> void:
	_detail_adverse = detail_adverse
	_texte_total.text = titre
	_texte_detail.text = detail
	_texte_detail.modulate = couleur
	_resultat.show()


# Exemples : « 13 », « 13 + 4 = 17 », « 13 − 2 = 11 ».
func _operation(depart: int, modification: int) -> String:
	if modification == 0:
		return str(depart)
	var signe := "+" if modification > 0 else "−"
	return "%d %s %d = %d" % [depart, signe, absi(modification), depart + modification]


# Exemple : « 2 points du dé de lumière seront perdus : le résultat sera 36 ».
func _texte_gaspillage(points: int, nombre_des: int, total: int) -> String:
	return "%s %s de lumière %s : le résultat sera %d" % [
		_points(points),
		"des dés" if nombre_des > 1 else "du dé",
		"seront perdus" if points > 1 else "sera perdu",
		total,
	]


func _texte_relance(nombre: int) -> String:
	return "Relancer %d dé%s" % [nombre, _pluriel(nombre)]


func _points(nombre: int) -> String:
	return "%d point%s" % [nombre, _pluriel(nombre)]


func _pluriel(nombre: int) -> String:
	return "s" if nombre > 1 else ""
