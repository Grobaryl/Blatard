class_name PhaseAttaque
extends Node
## Déroule une attaque, de la valeur visée jusqu'aux dégâts : lancers, pause pour les cartes
## noires, dés gardés et dés de lumière. Les règles sont dans Attaque.

## L'attaque est finie. Principale retire les points et décide de la suite.
signal terminee(degats: int)

var _etat: EtatPartie
var _affichage: Affichage
var _cartes: JeuCartes
var _lumiere: ChoixLumiere
# Le lancer en attente, pendant la pause qui permet de jouer une carte noire.
var _valeurs_en_attente: Array[int] = []

@onready var _lanceur: Lanceur = $"../Des"


func _init(etat: EtatPartie, affichage: Affichage, cartes: JeuCartes, lumiere: ChoixLumiere) -> void:
	_etat = etat
	_affichage = affichage
	_cartes = cartes
	_lumiere = lumiere


func commencer() -> void:
	_etat.attaque = Attaque.new(_etat.valeurs_notees[_etat.joueur])
	_afficher_degats()
	_affichage.proposer_lancer("Lancer les dés")


func lancer() -> void:
	_lanceur.lancer(_etat.attaque.en_jeu())


## Les dés se sont arrêtés.
func noter_lancer(valeurs: Array[int]) -> void:
	if EffetsCartes.pause_en_attaque(_etat.paquet.mains):
		_faire_pause(valeurs)
	else:
		_garder_touches(valeurs)


# --- Pause pour les cartes noires ---

# Montre ce que donne le lancer, sans rien garder encore : une carte noire peut l'annuler.
func _faire_pause(valeurs: Array[int]) -> void:
	_etat.etape = EtatPartie.Etape.PAUSE_ATTAQUE
	_valeurs_en_attente = valeurs
	var visee := _etat.attaque.valeur_visee
	var touches := _etat.attaque.touches_de(valeurs)
	for de in touches:
		_lanceur.des[de].choisi = true
	if touches.is_empty():
		_affichage.afficher(_titre(), "Aucun %d : l'attaque va s'arrêter" % visee, Affichage.COULEUR_ECHEC)
	else:
		_affichage.afficher(_titre(), "Dégâts : %s" % Textes.operation(
				_etat.attaque.degats(), touches.size() * visee), Affichage.COULEUR_REUSSITE)
	_affichage.donner_consigne("Une carte noire peut faire relancer ces dés")
	_cartes.ouvrir(_etat.attaque.en_jeu().size(), EffetsCartes.Moment.ATTAQUE)
	_affichage.proposer_lancer("Continuer")


## Personne n'a joué de carte noire : le lancer compte.
func valider_pause() -> void:
	_finir_pause()
	_garder_touches(_valeurs_en_attente)


## Une carte noire annule le lancer. « texte » dit qui l'a jouée.
func relancer(texte: String) -> void:
	_finir_pause()
	_affichage.afficher(_titre(), texte, Affichage.COULEUR_CARTE)
	lancer()


func _finir_pause() -> void:
	_etat.etape = EtatPartie.Etape.ATTAQUER
	_affichage.cacher_consigne()
	_cartes.fermer()
	for de in _etat.attaque.en_jeu():
		_lanceur.des[de].choisi = false


# --- Dés gardés et dégâts ---

func _garder_touches(valeurs: Array[int]) -> void:
	var deja_gardes := _etat.attaque.nombre_gardes()
	var touches := _etat.attaque.noter_lancer(valeurs)
	if touches.is_empty():
		_finir()
		return
	_lanceur.ranger(touches, deja_gardes)
	_afficher_degats()


## Les dés gardés sont rangés. Avec six dés gardés, l'attaque se termine et l'adversaire
## perd six fois la valeur visée.
func poursuivre() -> void:
	if _etat.attaque.tous_gardes():
		_finir()
	else:
		_affichage.proposer_lancer(Textes.relance(_etat.attaque.en_jeu().size()))


func _finir() -> void:
	var degats := _etat.attaque.degats()
	if Lumiere.peut_renforcer(degats) and _lumiere.proposer(EtatPartie.Etape.RENFORCER):
		_lumiere.afficher_renfort()
	else:
		_infliger(degats)


## Ajoute aux dégâts les dés de lumière choisis.
func renforcer() -> void:
	_infliger(_etat.attaque.degats() + _lumiere.utiliser())


func _infliger(degats: int) -> void:
	if degats == 0:
		_affichage.afficher("Attaque ratée", "Aucun %d : pas de dégâts" % _etat.attaque.valeur_visee,
				Affichage.COULEUR_ECHEC)
	else:
		_affichage.afficher("Attaque terminée", "L'adversaire perd %s" % Textes.points(degats),
				Affichage.COULEUR_REUSSITE, "Tu perds %s" % Textes.points(degats))
	terminee.emit(degats)


func _afficher_degats() -> void:
	_affichage.afficher(_titre(), "Dégâts : %d" % _etat.attaque.degats(), Affichage.COULEUR_REUSSITE)


func _titre() -> String:
	return "Attaque : vise les %d" % _etat.attaque.valeur_visee
