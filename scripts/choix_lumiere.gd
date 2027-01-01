class_name ChoixLumiere
extends Node
## Fait gagner des dés de lumière, puis laisse le joueur les utiliser : pour changer le total
## des six dés, ou pour renforcer une attaque. Les règles sont dans Lumiere.

var _etat: EtatPartie
var _affichage: Affichage

@onready var _reserve: ReserveLumiere = $"../ReserveLumiere"
@onready var _selection: SelectionDes = $"../SelectionDes"
@onready var _synchro: Synchro = $"../Synchro"


func _init(etat: EtatPartie, affichage: Affichage) -> void:
	_etat = etat
	_affichage = affichage


## Donne les dés gagnés avec les six dés gardés, et renvoie leur nombre.
## Ils partent du point donné.
func gagner(valeurs: Array[int], depart: Vector3) -> int:
	var joueur := _etat.joueur
	var tenebres := _etat.lumiere.tenebres
	var gagnes := _etat.lumiere.gagner(joueur, valeurs, _etat.pieces.des_par_gain(joueur))
	for i in gagnes:
		_reserve.ajouter(tenebres, joueur, depart)
		_synchro.repeter(_reserve, &"ajouter", [tenebres, joueur, depart])
	if gagnes > 0:
		_affichage.annoncer_gain(gagnes)
	return gagnes


## Commence un choix, pour l'étape MODIFIER ou RENFORCER.
## Renvoie faux, sans rien afficher, si le joueur n'a aucun dé à utiliser.
func proposer(etape: EtatPartie.Etape, gagnes := 0) -> bool:
	var candidats: Array[De] = []
	for place in _etat.lumiere.commencer_choix(_etat.joueur, gagnes):
		candidats.append(_reserve.des[_etat.joueur][place])
	if candidats.is_empty():
		return false
	_etat.etape = etape
	_selection.candidats = candidats
	return true


func changer_usage(de: DeLumiere) -> void:
	var place: int = _reserve.des[_etat.joueur].find(de)
	var modifie_total := _etat.etape == EtatPartie.Etape.MODIFIER
	de.usage = _etat.lumiere.changer_usage(place, modifie_total)
	if modifie_total:
		afficher_modification()
	else:
		afficher_renfort()


## Ce que deviendrait le total des six dés.
func afficher_modification() -> void:
	var modification := _etat.lumiere.modification()
	var brut := _etat.total + modification
	var total := Lumiere.borner(brut)
	var issue := _etat.pieces.prevoir(_etat.joueur, total)
	var titre := "Total : %s" % Textes.operation(_etat.total, modification)
	if Regles.cas(total) == Regles.Cas.ECHEC:
		_affichage.afficher(titre, Textes.echec_prevu(issue, total), Affichage.COULEUR_ECHEC)
	else:
		_affichage.afficher(titre, Textes.reussite_prevue(issue, total), Affichage.COULEUR_REUSSITE)
	if _selection.candidats.is_empty():
		_affichage.proposer_lancer("Valider le total")
		_affichage.donner_consigne("Une carte peut encore être jouée avant de valider")
	else:
		_proposer_validation("Clique sur tes dés de lumière : ajouter, retirer, annuler")
	var gaspilles := Lumiere.points_gaspilles(brut)
	_affichage.avertir_gaspillage(gaspilles,
			Textes.gaspillage(gaspilles, _etat.lumiere.places_choisies().size(), total))


## Ce que deviendraient les dégâts de l'attaque.
func afficher_renfort() -> void:
	_affichage.afficher("Fin de l'attaque", "Dégâts : %s" % Textes.operation(
			_etat.attaque.degats(), _etat.lumiere.modification()), Affichage.COULEUR_REUSSITE)
	_proposer_validation("Clique sur tes dés de lumière pour les ajouter aux dégâts")


func _proposer_validation(consigne: String) -> void:
	_affichage.proposer_lancer("Continuer" if _etat.lumiere.places_choisies().is_empty() else "Valider")
	_affichage.donner_consigne(consigne)


## Enlève les dés choisis et renvoie ce qu'ils ajoutent ou retirent. Un dé ne sert qu'une fois.
func utiliser() -> int:
	var modification := _etat.lumiere.modification()
	_selection.candidats = []
	_affichage.cacher_consigne()
	_affichage.cacher_avertissement()
	var places := _etat.lumiere.consommer()
	_reserve.retirer(places, _etat.joueur)
	_synchro.repeter(_reserve, &"retirer", [places, _etat.joueur])
	return modification
