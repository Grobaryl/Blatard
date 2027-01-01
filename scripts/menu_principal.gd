class_name MenuPrincipal
extends Node3D
## Premier écran du jeu : lance une partie sur un seul PC, ou relie deux PC du même réseau.

const FICHIER_REGLAGES := "user://reseau.cfg"

@onready var _pages: Array[Control] = [%PageAccueil, %PageReseau, %PageHeberger, %PageRejoindre]
@onready var _message: Label = %Message
@onready var _adresses: Label = %Adresses
@onready var _saisie: LineEdit = %SaisieAdresse
@onready var _bouton_connexion: Button = %BoutonConnexion


func _ready() -> void:
	%BoutonSeul.pressed.connect(Reseau.jouer_seul)
	%BoutonReseau.pressed.connect(_ouvrir.bind(%PageReseau))
	%BoutonQuitter.pressed.connect(get_tree().quit)
	%BoutonHeberger.pressed.connect(_heberger)
	%BoutonRejoindre.pressed.connect(_ouvrir_rejoindre)
	%RetourReseau.pressed.connect(_ouvrir.bind(%PageAccueil))
	%RetourHeberger.pressed.connect(_annuler)
	%RetourRejoindre.pressed.connect(_annuler)
	_bouton_connexion.pressed.connect(_rejoindre)
	_saisie.text_submitted.connect(func(_texte: String) -> void: _rejoindre())
	Reseau.adversaire_connecte.connect(_sur_adversaire_connecte)
	Reseau.connexion_echouee.connect(_sur_echec)
	_saisie.text = _lire_derniere_adresse()
	_ouvrir(%PageAccueil)
	_dire(Reseau.message_menu)
	Reseau.message_menu = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not %PageAccueil.visible:
		if %PageReseau.visible:
			_ouvrir(%PageAccueil)
		else:
			_annuler()


func _ouvrir(page: Control) -> void:
	for autre in _pages:
		autre.visible = autre == page
	_dire("")


func _dire(texte: String) -> void:
	_message.text = texte


func _annuler() -> void:
	Reseau.fermer()
	_ouvrir(%PageReseau)


# --- Héberger ---

func _heberger() -> void:
	_ouvrir(%PageHeberger)
	if Reseau.heberger() != OK:
		_ouvrir(%PageReseau)
		_dire("Impossible d'héberger : une autre partie est peut-être déjà ouverte sur ce PC.")
		return
	var adresses := Reseau.adresses_locales()
	_adresses.text = "\nou ".join(adresses) if not adresses.is_empty() \
			else "Aucun réseau trouvé"


# L'hôte ouvre la table sur les deux PC ; l'invité attend son signal.
func _sur_adversaire_connecte() -> void:
	if Reseau.mode == Reseau.Mode.HOTE:
		Reseau.commencer_partie()
	else:
		_enregistrer_adresse(_saisie.text.strip_edges())
		_dire("Connecté ! La partie commence…")


# --- Rejoindre ---

func _ouvrir_rejoindre() -> void:
	_ouvrir(%PageRejoindre)
	_attendre_connexion(false)
	_saisie.grab_focus()


func _rejoindre() -> void:
	if _bouton_connexion.disabled:
		return
	var adresse := _saisie.text.strip_edges()
	if not adresse.is_valid_ip_address():
		_dire("Écris l'adresse affichée sur l'autre PC, par exemple 192.168.1.20")
		return
	if Reseau.rejoindre(adresse) != OK:
		_sur_echec()
		return
	_attendre_connexion(true)
	_dire("Connexion à %s…" % adresse)


func _sur_echec() -> void:
	_attendre_connexion(false)
	_dire("Pas de réponse. Vérifie l'adresse, et que le pare-feu de l'autre PC autorise le jeu.")


func _attendre_connexion(en_cours: bool) -> void:
	_bouton_connexion.disabled = en_cours
	_saisie.editable = not en_cours


func _lire_derniere_adresse() -> String:
	var reglages := ConfigFile.new()
	reglages.load(FICHIER_REGLAGES)
	return reglages.get_value("reseau", "adresse", "")


func _enregistrer_adresse(adresse: String) -> void:
	var reglages := ConfigFile.new()
	reglages.set_value("reseau", "adresse", adresse)
	reglages.save(FICHIER_REGLAGES)
