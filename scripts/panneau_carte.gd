class_name PanneauCarte
extends Control
## Montre une carte en grand et demande s'il faut l'utiliser, et pour quoi : couleur ou valeur.
## Le panneau couvre tout l'écran : rien d'autre n'est cliquable tant qu'il est ouvert.

signal utilisee(carte: Carte, usage: EffetsCartes.Usage)
signal fermee

const IMAGE := preload("res://textures/cartes.png")
const COULEURS_JOUEURS: Array[Color] = [Color(0.55, 0.75, 1), Color(1, 0.55, 0.5)]
## Un double-clic ne doit ni valider le panneau qui s'ouvre, ni toucher ce qui est derrière
## quand il se ferme.
const DELAI_DOUBLE_CLIC := 0.4

var _carte: Carte = null

@onready var _contenu: Control = %ContenuCarte
@onready var _image: TextureRect = %ImageCarte
@onready var _nom: Label = %NomCarte
@onready var _proprietaire: Label = %ProprietaireCarte
@onready var _effet: Label = %EffetCarte
@onready var _bouton_couleur: Button = %BoutonCouleur
@onready var _bouton_valeur: Button = %BoutonValeur
@onready var _bouton_annuler: Button = %BoutonAnnuler


func _ready() -> void:
	_bouton_couleur.pressed.connect(_utiliser.bind(EffetsCartes.Usage.COULEUR))
	_bouton_valeur.pressed.connect(_utiliser.bind(EffetsCartes.Usage.VALEUR))
	_bouton_annuler.pressed.connect(fermer)


## « effets » donne le texte de chaque usage possible. S'il y en a deux, le joueur choisit.
func ouvrir(carte: Carte, proprietaire: int, effets: Dictionary[EffetsCartes.Usage, String]) -> void:
	_carte = carte
	var taille := IMAGE.get_size() / Vector2(13, 4)
	var face := AtlasTexture.new()
	face.atlas = IMAGE
	face.region = Rect2(Vector2(carte.numero % 13, floori(carte.numero / 13.0)) * taille, taille)
	_image.texture = face
	_nom.text = Paquet.nom(carte.numero)
	_proprietaire.text = "Carte du joueur %d" % (proprietaire + 1)
	_proprietaire.modulate = COULEURS_JOUEURS[proprietaire]
	var choix := effets.size() > 1
	_bouton_couleur.visible = EffetsCartes.Usage.COULEUR in effets
	_bouton_couleur.text = "Jouer la couleur" if choix else "Utiliser"
	_bouton_valeur.visible = EffetsCartes.Usage.VALEUR in effets
	_bouton_valeur.text = "Jouer la valeur" if choix else "Utiliser"
	if choix:
		_effet.text = "Couleur : %s\n\nValeur : %s" % [
				effets[EffetsCartes.Usage.COULEUR], effets[EffetsCartes.Usage.VALEUR]]
	else:
		_effet.text = "".join(effets.values())
	_contenu.show()
	show()
	_bloquer_boutons(true)
	await get_tree().create_timer(DELAI_DOUBLE_CLIC).timeout
	_bloquer_boutons(false)


func _utiliser(usage: EffetsCartes.Usage) -> void:
	var carte := _carte
	if carte:
		fermer()
		utilisee.emit(carte, usage)


## Carte affichée, ou null.
func carte_ouverte() -> Carte:
	return _carte


func fermer() -> void:
	_carte = null
	_contenu.hide()
	fermee.emit()
	await get_tree().create_timer(DELAI_DOUBLE_CLIC).timeout
	if _carte == null:
		hide()


func _bloquer_boutons(bloques: bool) -> void:
	for bouton: Button in [_bouton_couleur, _bouton_valeur, _bouton_annuler]:
		bouton.mouse_filter = MOUSE_FILTER_IGNORE if bloques else MOUSE_FILTER_STOP
