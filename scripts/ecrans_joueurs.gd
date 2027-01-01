class_name EcransJoueurs
extends Node
## Partie à deux PC, chez l'hôte : décrit ce que voit chaque joueur, suit ses clics et laisse
## à l'adversaire le temps de jouer une carte. Synchro transporte le tout.
## Sur un seul PC, ce nœud ne fait rien.

## Un clic permis sur un dé.
signal de_clique(de: De)

## Temps laissé à l'adversaire pour jouer une carte avant que le joueur puisse continuer,
## et temps maximal s'il est en train d'en lire une. En millisecondes.
const DELAI_REFLEXION := 3000
const DELAI_LECTURE_CARTE := 10000

var _etat: EtatPartie
var _affichage: Affichage
var _cartes: JeuCartes
# Moment où le joueur pourra continuer, et si une lecture a déjà prolongé l'attente.
var _fin_reflexion := 0
var _reflexion_prolongee := false

@onready var _lanceur: Lanceur = $"../Des"
@onready var _reserve: ReserveLumiere = $"../ReserveLumiere"
@onready var _selection: SelectionDes = $"../SelectionDes"
@onready var _compteur: Compteur = $"../Compteur"
@onready var _pioche: Pioche = $"../Pioche"


func _init(etat: EtatPartie, affichage: Affichage, cartes: JeuCartes) -> void:
	_etat = etat
	_affichage = affichage
	_cartes = cartes


# --- Ce que voit un joueur ---

## Décrit ce que voit un joueur (0 ou 1) sur son PC. L'interface est écrite pour celui dont
## c'est le tour : l'autre ne reçoit ni ses boutons, ni ses consignes.
func ecran_pour(joueur: int) -> Dictionary:
	var actif := joueur == _etat.joueur
	var noeuds := _affichage.decrire()
	if actif:
		noeuds[&"BoutonLancer"][&"disabled"] = _affichage.bouton.disabled or _adversaire_reflechit()
	else:
		noeuds[&"Detail"][&"text"] = _affichage.detail_adverse
		for nom: StringName in [&"BoutonLancer", &"Choix", &"Avertissement"]:
			noeuds[nom][&"visible"] = false
		if (_etat.etape in [EtatPartie.Etape.CHOISIR, EtatPartie.Etape.RENFORCER]
				or not _selection.candidats.is_empty()):
			noeuds[&"Consigne"][&"visible"] = false
	var cartes := _cartes.textes_jouables(joueur)
	return {
		"noeuds": noeuds,
		"actif": actif,
		"info": _texte_info(joueur, cartes),
		"cartes": cartes,
		"points": [_compteur.valeur(0), _compteur.valeur(1)],
		"lumiere": _etat.etape != EtatPartie.Etape.CHOISIR,
		"candidats": _numeros_candidats(),
		"choisis": _lanceur.des.filter(func(de: De) -> bool: return de.choisi) \
				.map(func(de: De) -> int: return _lanceur.des.find(de)),
		"usages": _reserve.des.map(func(des: Array) -> Array:
			return des.map(func(de: DeLumiere) -> int: return de.usage)),
	}


# Numéros des dés cliquables : ceux du lancer, ou les places des dés de lumière du joueur.
func _numeros_candidats() -> Array:
	var source: Array = _lanceur.des if _etat.etape == EtatPartie.Etape.CHOISIR \
			else _reserve.des[_etat.joueur]
	return _selection.candidats.map(func(de: De) -> int: return source.find(de))


func _texte_info(joueur: int, cartes: Dictionary) -> String:
	var texte := "Tu es le joueur %d\n" % (joueur + 1)
	if _etat.etape == EtatPartie.Etape.PARTIE_FINIE:
		return texte
	if joueur != _etat.joueur:
		texte += "Tour du joueur %d" % (_etat.joueur + 1)
		if not cartes.is_empty():
			texte += "\nTu peux jouer une carte"
	elif _adversaire_reflechit():
		texte += "L'adversaire peut jouer une carte…"
	else:
		texte += "C'est ton tour"
	return texte


# --- Clics des joueurs ---

## Un clic n'est suivi que si le joueur pourrait le faire sur l'interface, à cet instant.
func suivre_demande(joueur: int, action: StringName, valeur: int, usage: int) -> void:
	match action:
		&"carte":
			for carte: Carte in _pioche.cartes[joueur]:
				if carte.numero == valeur:
					_cartes.utiliser(carte, usage as EffetsCartes.Usage)
					return
		&"lire_carte":
			_noter_lecture(joueur, valeur == 1)
		&"rejouer":
			if _etat.etape == EtatPartie.Etape.PARTIE_FINIE:
				_affichage.bouton_rejouer.pressed.emit()
		_ when joueur == _etat.joueur:
			_suivre_action(action, valeur)


func _suivre_action(action: StringName, valeur: int) -> void:
	var choix_ouvert := _affichage.choix.visible
	match action:
		&"de":
			if valeur >= 0 and valeur < _selection.candidats.size():
				de_clique.emit(_selection.candidats[valeur])
		&"bouton":
			if not _adversaire_reflechit():
				_cliquer(_affichage.bouton, true)
		&"attaquer":
			_cliquer(_affichage.bouton_attaquer, choix_ouvert)
		&"piocher":
			_cliquer(_affichage.bouton_piocher, choix_ouvert)
		&"diviser":
			_cliquer(_affichage.bouton_diviser, choix_ouvert)
		&"blesser":
			_cliquer(_affichage.bouton_blesser, choix_ouvert)
		&"soigner":
			_cliquer(_affichage.bouton_soigner, choix_ouvert)


func _cliquer(bouton: Button, affiche: bool) -> void:
	if affiche and bouton.visible and not bouton.disabled:
		bouton.pressed.emit()


# --- Temps de réflexion de l'adversaire ---

## Le joueur pourrait continuer avant que l'adversaire ait pu jouer une carte.
func laisser_reflechir() -> void:
	_reflexion_prolongee = false
	_fin_reflexion = 0
	if Reseau.en_reseau() and not _cartes.textes_jouables(1 - _etat.joueur).is_empty():
		_fin_reflexion = Time.get_ticks_msec() + DELAI_REFLEXION


func _adversaire_reflechit() -> bool:
	return (_etat.etape in [EtatPartie.Etape.CHOISIR, EtatPartie.Etape.MODIFIER, EtatPartie.Etape.PAUSE_ATTAQUE]
			and Time.get_ticks_msec() < _fin_reflexion)


# Une lecture prolonge l'attente, une seule fois. La refermer y met fin.
func _noter_lecture(joueur: int, ouverte: bool) -> void:
	if joueur == _etat.joueur:
		return
	if ouverte and not _reflexion_prolongee:
		_reflexion_prolongee = true
		_fin_reflexion = Time.get_ticks_msec() + DELAI_LECTURE_CARTE
	elif not ouverte:
		_fin_reflexion = 0
