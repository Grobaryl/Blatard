extends Node3D
## Enchaîne les étapes d'une partie. À chaque tour, le joueur lance, garde des dés et relance
## le reste. En cas de réussite, il attaque ou pioche une carte. Sur un 12 ou un 30, il lance
## un septième dé, puis blesse l'adversaire ou se soigne du résultat. Puis la main passe.
## Ses dés de lumière peuvent changer le total des six dés ou renforcer une attaque.
##
## Le reste est confié à d'autres scripts, créés au démarrage :
## - EtatPartie : où en est la partie. Affichage et Textes : ce qui est écrit à l'écran.
## - JeuCartes : les cartes. ChoixLumiere : les dés de lumière.
## - PhaseResultat : le résultat des six dés et ses choix. PhaseAttaque : l'attaque.
## - EcransJoueurs : la partie à deux PC, chez l'hôte. Synchro la montre à l'invité.
## Les règles sont dans Tour, Regles, Attaque, Paquet, EffetsCartes, PiecesEchecs et Lumiere ; la physique dans Lanceur.

## Émis quand les six dés gardés sont résolus. « valeur » est l'écart noté, le résultat
## du dé supplémentaire ou le nombre de points perdus, selon le cas.
signal tour_resolu(joueur: int, cas: Regles.Cas, total: int, valeur: int)
## Émis à la fin d'une attaque.
signal attaque_terminee(joueur: int, degats: int)
signal partie_gagnee(joueur: int)

const Etape := EtatPartie.Etape

var etat := EtatPartie.new()

var _affichage := Affichage.new()
var _cartes := JeuCartes.new(etat, _affichage)
var _lumiere := ChoixLumiere.new(etat, _affichage)
var _resultat := PhaseResultat.new(etat, _affichage, _cartes)
var _attaque := PhaseAttaque.new(etat, _affichage, _cartes, _lumiere)
var _ecrans := EcransJoueurs.new(etat, _affichage, _cartes)

@onready var _tour: Tour = $Tour
@onready var _lanceur: Lanceur = $Des
@onready var _lanceur_bonus: Lanceur = $DeBonus
@onready var _lanceur_tenebres: Lanceur = $DeTenebres
@onready var _selection: SelectionDes = $SelectionDes
@onready var _selection_cartes: SelectionCartes = $SelectionCartes
@onready var _panneau_carte: PanneauCarte = %PanneauCarte
@onready var _compteur: Compteur = $Compteur
@onready var _pioche: Pioche = $Pioche
@onready var _vue: Vue = $Vue
@onready var _synchro: Synchro = $Synchro


func _ready() -> void:
	for noeud: Node in [_affichage, _cartes, _lumiere, _resultat, _attaque, _ecrans]:
		add_child(noeud)
	if Reseau.en_reseau():
		_vue.fixer(Reseau.joueur_local())
	if Reseau.mode == Reseau.Mode.INVITE:
		_synchro.preparer_invite()
		return
	_connecter()
	_pioche.afficher_reste(etat.paquet.reste())
	if Reseau.mode == Reseau.Mode.HOTE:
		_synchro.lire_ecran = _ecrans.ecran_pour
		_synchro.action_demandee.connect(_ecrans.suivre_demande)
		_ecrans.de_clique.connect(_sur_de_clique)
		await _synchro.preparer_hote()
	else:
		_selection.de_clique.connect(_sur_de_clique)
		_selection_cartes.carte_cliquee.connect(_cartes.montrer)
		_panneau_carte.utilisee.connect(_cartes.utiliser)
	_commencer_tour(etat.joueur)


func _connecter() -> void:
	_affichage.bouton.pressed.connect(_sur_bouton)
	_affichage.bouton_attaquer.pressed.connect(_commencer_attaque)
	_affichage.bouton_piocher.pressed.connect(_resultat.piocher)
	_affichage.bouton_diviser.pressed.connect(_resultat.diviser)
	_affichage.bouton_blesser.pressed.connect(_resultat.blesser)
	_affichage.bouton_soigner.pressed.connect(_resultat.se_soigner)
	_affichage.bouton_rejouer.pressed.connect(_rejouer)
	_affichage.bouton_menu.pressed.connect(Reseau.revenir_au_menu)
	_affichage.clic_attendu.connect(_cartes.attendre_clic)
	_lanceur.lancer_termine.connect(_sur_lancer_termine)
	_lanceur.rangement_termine.connect(_sur_rangement_termine)
	_lanceur_bonus.lancer_termine.connect(_resultat.noter_bonus)
	_lanceur_tenebres.lancer_termine.connect(_sur_tenebres_lancees)
	_lanceur_tenebres.rangement_termine.connect(_attendre_lancer)
	_tour.six_des_gardes.connect(_sur_six_des_gardes)
	_cartes.lancer_ouvert.connect(_ecrans.laisser_reflechir)
	_cartes.rouge_jouee.connect(_afficher_choix)
	_cartes.noire_jouee.connect(_sur_noire_jouee)
	_cartes.piece_donnee.connect(_sur_piece_donnee)
	_resultat.tour_resolu.connect(tour_resolu.emit)
	_resultat.points_perdus.connect(_retirer_points)
	_resultat.tour_termine.connect(_passer_la_main)
	_attaque.terminee.connect(_sur_attaque_terminee)
	_pioche.carte_posee.connect(_passer_la_main)
	_vue.depart.connect(_affichage.effacer_tour)
	_vue.arrivee.connect(_commencer_tour)


# --- Début du tour ---

func _commencer_tour(joueur: int) -> void:
	etat.joueur = joueur
	_lanceur.joueur = joueur
	_lanceur_bonus.joueur = joueur
	_lanceur_bonus.des[0].retirer()
	_tour.commencer()
	if _doit_lancer_tenebres(joueur):
		_lancer_tenebres()
	else:
		_attendre_lancer()


## Le dé est lancé à chaque tour du joueur 0. Sa valeur reste la même jusqu'au lancer suivant.
func _doit_lancer_tenebres(joueur: int) -> bool:
	return joueur == 0


func _lancer_tenebres() -> void:
	etat.etape = Etape.TENEBRES
	_affichage.attendre_tenebres()
	_lanceur_tenebres.lancer([0])


func _sur_tenebres_lancees(valeurs: Array[int]) -> void:
	etat.lumiere.tenebres = valeurs[0]
	_afficher_tenebres()
	_lanceur_tenebres.ranger([0], 0)


func _afficher_tenebres() -> void:
	_affichage.afficher_tenebres(etat.lumiere.tenebres, etat.pieces.des_par_gain(etat.joueur))


func _attendre_lancer() -> void:
	etat.etape = Etape.LANCER
	_afficher_tenebres()
	_affichage.proposer_lancer("Lancer les dés")


# --- Bouton principal et dés ---

func _sur_bouton() -> void:
	_affichage.bouton.disabled = true
	_affichage.cacher_annonce()
	match etat.etape:
		Etape.LANCER:
			_cartes.fermer()
			_lanceur.lancer(_tour.en_jeu())
		Etape.CHOISIR:
			_ranger_les_choisis()
		Etape.BONUS:
			_cartes.fermer()
			_lanceur_bonus.lancer([0])
		Etape.ATTAQUER:
			_cartes.fermer()
			_attaque.lancer()
		Etape.PAUSE_ATTAQUE:
			_attaque.valider_pause()
		Etape.MODIFIER:
			_cartes.fermer()
			_resultat.resoudre(Lumiere.borner(etat.total + _lumiere.utiliser()))
		Etape.RENFORCER:
			_cartes.fermer()
			_attaque.renforcer()


func _sur_lancer_termine(valeurs: Array[int]) -> void:
	if etat.etape == Etape.ATTAQUER:
		_attaque.noter_lancer(valeurs)
		return
	_affichage.cacher_resultat()
	_tour.noter_lancer(valeurs)
	etat.etape = Etape.CHOISIR
	var candidats: Array[De] = []
	for de in _tour.en_jeu():
		candidats.append(_lanceur.des[de])
	_selection.candidats = candidats
	_cartes.ouvrir(candidats.size(), EffetsCartes.Moment.CHOIX_DES_DES)
	_afficher_choix()


func _sur_rangement_termine() -> void:
	if etat.etape == Etape.ATTAQUER:
		_attaque.poursuivre()
		return
	# Au sixième dé gardé, Tour émet six_des_gardes et il n'y a plus rien à relancer.
	_tour.garder_les_choisis()
	_lanceur.lancer(_tour.en_jeu())


# --- Choix des dés ---

func _sur_de_clique(de: De) -> void:
	if de is DeLumiere:
		_lumiere.changer_usage(de)
		return
	_tour.basculer(_lanceur.des.find(de))
	de.choisi = not de.choisi
	_afficher_choix()


func _afficher_choix() -> void:
	_affichage.afficher_choix_des_des(
			_tour.en_jeu().size(), _tour.choisis().size(), etat.effets.minimum_a_garder())


func _ranger_les_choisis() -> void:
	var choisis := _tour.choisis()
	_fermer_choix_des_des()
	_lanceur.ranger(choisis, _tour.gardes().size())


func _fermer_choix_des_des() -> void:
	_selection.candidats = []
	_cartes.fermer()
	for de in _tour.choisis():
		_lanceur.des[de].choisi = false


func _sur_six_des_gardes(valeurs: Array[int]) -> void:
	etat.total = Regles.somme(valeurs)
	var gagnes := _lumiere.gagner(valeurs, _lanceur_tenebres.des[0].global_position)
	if _lumiere.proposer(Etape.MODIFIER, gagnes) or etat.effets.pause_avant_total(etat.paquet.mains):
		etat.etape = Etape.MODIFIER
		_lumiere.afficher_modification()
		_ecrans.laisser_reflechir()
	else:
		_resultat.resoudre(etat.total)


# --- Cartes jouées ---

# Seuls les dés qui viennent d'être lancés repartent.
func _sur_noire_jouee(joueur: int) -> void:
	_affichage.bouton.disabled = true
	_affichage.cacher_consigne()
	var texte := "Le joueur %d fait relancer les dés" % (joueur + 1)
	if etat.etape == Etape.PAUSE_ATTAQUE:
		_attaque.relancer(texte)
	else:
		_fermer_choix_des_des()
		_tour.annuler_choix()
		_affichage.afficher("Carte noire", texte, Affichage.COULEUR_CARTE)
		_lanceur.lancer(_tour.en_jeu())


func _sur_piece_donnee() -> void:
	# Après le sixième dé gardé, les dés de lumière du tour sont déjà donnés.
	if _tour.gardes().size() < Tour.NOMBRE_DES:
		_afficher_tenebres()
	if etat.etape == Etape.MODIFIER:
		_lumiere.afficher_modification()


# --- Attaque ---

func _commencer_attaque() -> void:
	if _resultat.terminer_choix(Etape.ATTAQUER):
		_attaque.commencer()


func _sur_attaque_terminee(degats: int) -> void:
	var adversaire := 1 - etat.joueur
	attaque_terminee.emit(etat.joueur, degats)
	_compteur.diminuer(adversaire, degats)
	if _compteur.valeur(adversaire) == 0:
		_finir_partie(etat.joueur)
	elif etat.attaque.nombre_gardes() == 0:
		_piocher_sans_de_garde()
	else:
		_passer_la_main()


# Une attaque sans aucun dé gardé fait piocher une carte, même si un dé de lumière
# a fait des dégâts. La main passe quand la carte est posée.
func _piocher_sans_de_garde() -> void:
	etat.etape = Etape.FIN_DE_TOUR
	if etat.paquet.reste() == 0:
		_affichage.annoncer("Aucun dé gardé, mais la pioche est vide")
		_passer_la_main()
		return
	_affichage.annoncer("Aucun dé gardé : le joueur %d pioche (%s)" \
			% [etat.joueur + 1, Paquet.nom(_cartes.tirer())])


# --- Fin du tour et de la partie ---

func _retirer_points(joueur: int, points: int) -> void:
	_compteur.diminuer(joueur, points)
	if _compteur.valeur(joueur) == 0:
		_finir_partie(1 - joueur)
	else:
		_passer_la_main()


func _passer_la_main() -> void:
	etat.etape = Etape.FIN_DE_TOUR
	_vue.aller_chez(1 - etat.joueur)


func _finir_partie(gagnant: int) -> void:
	etat.etape = Etape.PARTIE_FINIE
	_affichage.afficher_fin(gagnant)
	partie_gagnee.emit(gagnant)


# Recharger la scène remet tout à zéro : points, cartes, dés et caméra.
func _rejouer() -> void:
	if _affichage.bouton_rejouer.disabled:
		return
	_affichage.bouton_rejouer.disabled = true
	if Reseau.en_reseau():
		Reseau.commencer_partie()
	else:
		get_tree().reload_current_scene()
