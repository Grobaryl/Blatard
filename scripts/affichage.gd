class_name Affichage
extends Node
## Écrit sur l'interface : résultat, consignes, boutons, écran de fin. Ne décide de rien.
## À deux PC, l'interface est écrite pour le joueur dont c'est le tour (voir EcransJoueurs).

## Un bouton vient d'être proposé : le jeu attend un clic.
signal clic_attendu

const COULEUR_REUSSITE := Color(0.62, 0.95, 0.5)
const COULEUR_ECHEC := Color(1, 0.5, 0.4)
const COULEUR_CARTE := Color(1, 0.85, 0.45)
## Temps avant que « Attaquer » et « Piocher » réagissent : un double-clic sur le bouton
## précédent ne doit pas choisir à la place du joueur.
const DELAI_DOUBLE_CLIC := 0.4
## Ce que Synchro recopie sur l'écran de chaque joueur.
const NOEUDS_ECRAN: Array[StringName] = [
	&"Resultat", &"Total", &"Detail", &"ValeurTenebres", &"AideTenebres", &"AnnonceCarte",
	&"Consigne", &"Avertissement", &"BoutonLancer", &"Choix", &"BoutonAttaquer", &"BoutonPiocher",
	&"BoutonDiviser", &"BoutonBlesser", &"BoutonSoigner", &"Fin", &"Vitoire",
]

## Le détail du résultat, tel que le lit l'adversaire sur son propre PC.
var detail_adverse := ""

@onready var bouton: Button = _noeud(&"BoutonLancer")
@onready var choix: Control = _noeud(&"Choix")
@onready var bouton_attaquer: Button = _noeud(&"BoutonAttaquer")
@onready var bouton_piocher: Button = _noeud(&"BoutonPiocher")
@onready var bouton_diviser: Button = _noeud(&"BoutonDiviser")
@onready var bouton_blesser: Button = _noeud(&"BoutonBlesser")
@onready var bouton_soigner: Button = _noeud(&"BoutonSoigner")
@onready var bouton_rejouer: Button = _noeud(&"BoutonRejouer")
@onready var bouton_menu: Button = _noeud(&"BoutonMenu")
@onready var _consigne: Label = _noeud(&"Consigne")
@onready var _annonce_carte: Label = _noeud(&"AnnonceCarte")
@onready var _avertissement: Label = _noeud(&"Avertissement")
@onready var _texte_tenebres: Label = _noeud(&"ValeurTenebres")
@onready var _aide_tenebres: Label = _noeud(&"AideTenebres")
@onready var _resultat: Control = _noeud(&"Resultat")
@onready var _texte_total: Label = _noeud(&"Total")
@onready var _texte_detail: Label = _noeud(&"Detail")
@onready var _fin: Control = _noeud(&"Fin")
@onready var _texte_vitoire: Label = _noeud(&"Vitoire")


# Les noms uniques (%) se cherchent depuis la racine de la scène.
func _noeud(nom: StringName) -> Control:
	return get_parent().get_node("%" + nom)


# --- Résultat ---

## « pour_adversaire » remplace le détail sur l'écran de l'autre joueur, à deux PC.
func afficher(titre: String, detail: String, couleur: Color, pour_adversaire := detail) -> void:
	detail_adverse = pour_adversaire
	_texte_total.text = titre
	_texte_detail.text = detail
	_texte_detail.modulate = couleur
	_resultat.show()


func afficher_total(total: int, detail: String, couleur: Color, pour_adversaire := detail) -> void:
	afficher("Total : %d" % total, detail, couleur, pour_adversaire)


func cacher_resultat() -> void:
	_resultat.hide()


# --- Consignes et annonces ---

## Un texte vide cache la consigne.
func donner_consigne(texte: String) -> void:
	_consigne.text = texte
	_consigne.visible = texte != ""


func cacher_consigne() -> void:
	_consigne.hide()


## Des points de lumière perdus : l'avertissement prend la place de la consigne.
func avertir_gaspillage(points: int, texte: String) -> void:
	_consigne.visible = points == 0
	_avertissement.visible = points > 0
	_avertissement.text = texte


func cacher_avertissement() -> void:
	_avertissement.hide()


func annoncer(texte: String) -> void:
	_annonce_carte.text = texte
	_annonce_carte.show()


func cacher_annonce() -> void:
	_annonce_carte.hide()


# --- Dé des ténèbres ---

func attendre_tenebres() -> void:
	bouton.text = "Lancer les dés"
	bouton.disabled = true
	bouton.show()
	_texte_tenebres.text = "Ténèbres : …"
	_aide_tenebres.text = ""


func afficher_tenebres(valeur: int, des_par_gain: int) -> void:
	_texte_tenebres.text = "Ténèbres : %d" % valeur
	var gain := "deux dés" if des_par_gain == 2 else "un dé"
	_aide_tenebres.text = "Garde trois %d : %s de lumière" % [valeur, gain]


func annoncer_gain(nombre: int) -> void:
	_aide_tenebres.text = "Dé de lumière gagné !" if nombre == 1 else "%d dés de lumière gagnés !" % nombre


# --- Boutons ---

func proposer_lancer(texte: String) -> void:
	bouton.text = texte
	bouton.disabled = false
	bouton.show()
	clic_attendu.emit()


## Pendant le choix des dés à garder.
func afficher_choix_des_des(restants: int, choisis: int, minimum: int) -> void:
	bouton.disabled = choisis < minimum
	_consigne.visible = choisis < minimum
	if minimum == 1:
		_consigne.text = "Choisis au moins un dé à garder"
	else:
		_consigne.text = "Carte rouge : garde au moins %d dés (%d sur %d)" % [minimum, choisis, minimum]
	if choisis == 0:
		bouton.text = "Relancer"
	elif restants == 0:
		bouton.text = "Valider"
	else:
		bouton.text = Textes.relance(restants)


func preparer_pioche(reste: int) -> void:
	bouton_piocher.disabled = reste == 0
	bouton_piocher.text = "Pioche vide" if bouton_piocher.disabled else "Piocher une carte"


## Après le septième dé.
func preparer_bonus(valeur: int) -> void:
	bouton_blesser.text = "Infliger %d blessure%s" % [valeur, Textes.pluriel(valeur)]
	bouton_soigner.text = "Se soigner de %d" % valeur


func ouvrir_choix(actions: Array[PiecesEchecs.Action]) -> void:
	bouton_attaquer.visible = PiecesEchecs.Action.ATTAQUER in actions
	bouton_piocher.visible = PiecesEchecs.Action.PIOCHER in actions
	bouton_diviser.visible = PiecesEchecs.Action.DIVISER in actions
	bouton_blesser.visible = PiecesEchecs.Action.BLESSER in actions
	bouton_soigner.visible = PiecesEchecs.Action.SOIGNER in actions
	clic_attendu.emit()
	_bloquer_choix(true)
	choix.show()
	await get_tree().create_timer(DELAI_DOUBLE_CLIC).timeout
	_bloquer_choix(false)


func fermer_choix() -> void:
	_annonce_carte.hide()
	choix.hide()
	_consigne.hide()


func _bloquer_choix(bloque: bool) -> void:
	for element: Button in choix.get_children():
		element.mouse_filter = Control.MOUSE_FILTER_IGNORE if bloque else Control.MOUSE_FILTER_STOP


# --- Fin du tour et de la partie ---

## Quand la caméra part chez l'autre joueur.
func effacer_tour() -> void:
	_resultat.hide()
	_consigne.hide()
	_annonce_carte.hide()


func afficher_fin(gagnant: int) -> void:
	bouton.hide()
	_annonce_carte.hide()
	# « Vitoire » est l'orthographe voulue pour ce jeu : ne pas la corriger.
	_texte_vitoire.text = "Joueur %d Vitoire" % (gagnant + 1)
	_fin.show()


# --- Copie pour deux PC ---

## Décrit l'interface actuelle, pour Synchro : les propriétés de chaque nœud de NOEUDS_ECRAN.
func decrire() -> Dictionary:
	var noeuds := {}
	for nom in NOEUDS_ECRAN:
		var noeud := _noeud(nom)
		var proprietes := {&"visible": noeud.visible, &"modulate": noeud.modulate}
		if noeud is Label or noeud is Button:
			proprietes[&"text"] = noeud.get("text")
		if noeud is Button:
			proprietes[&"disabled"] = noeud.get("disabled")
		noeuds[nom] = proprietes
	return noeuds
