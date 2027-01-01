class_name MenuPause
extends CanvasLayer
## S'ouvre avec Échap pendant une partie et permet de revenir au menu principal.
## La partie n'est pas arrêtée : à deux PC, l'autre joueur peut continuer.

@onready var _bouton_continuer: Button = %BoutonContinuer
@onready var _bouton_quitter: Button = %BoutonQuitter
@onready var _avertissement: Label = %AvertissementQuitter


func _ready() -> void:
	hide()
	_avertissement.visible = Reseau.en_reseau()
	_bouton_continuer.pressed.connect(hide)
	_bouton_quitter.pressed.connect(Reseau.revenir_au_menu)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		visible = not visible
		get_viewport().set_input_as_handled()
