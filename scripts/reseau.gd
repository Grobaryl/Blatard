extends Node
## Relie deux PC du même réseau. Chargé au démarrage sous le nom « Reseau », il reste en place
## quand on passe du menu à la partie. Ne connaît pas les règles : il transporte les messages.
## L'hôte est le joueur 0 et fait tourner toute la partie. L'invité est le joueur 1 : il affiche
## ce que l'hôte lui envoie et lui transmet ses clics (voir Synchro).

## L'autre PC vient de se connecter.
signal adversaire_connecte
## La connexion demandée à l'hôte n'a pas abouti.
signal connexion_echouee

## Chez l'hôte : l'invité a chargé la table.
signal invite_pret
## Chez l'hôte : l'invité demande une action.
signal action_recue(action: StringName, valeur: int, usage: int)
## Chez l'invité : ce que l'hôte lui fait afficher.
signal ecran_recu(ecran: Dictionary)
signal geste_recu(noeud: StringName, methode: StringName, arguments: Array)
signal des_recus(instant: float, positions: PackedFloat32Array)

enum Mode { SEUL, HOTE, INVITE }

const PORT := 24565
const SCENE_MENU := "res://scenes/menu_principal.tscn"
const SCENE_PARTIE := "res://scenes/principale.tscn"
## Temps laissé pour joindre l'hôte, en secondes.
const DELAI_CONNEXION := 8.0
## Silence toléré avant de déclarer l'autre PC absent, en millisecondes. Assez long pour
## le premier chargement de la table, qui peut bloquer le jeu plusieurs secondes.
const SILENCE_MIN := 20000
const SILENCE_MAX := 40000
## Cartes réseau de logiciels (machines virtuelles, VPN) : leurs adresses ne servent à rien ici.
const CARTES_VIRTUELLES: Array[String] = [
	"vethernet", "virtualbox", "vmware", "hyper-v", "wsl", "docker", "tailscale", "zerotier", "hamachi"]

var mode := Mode.SEUL
## Vrai chez l'hôte quand l'invité a chargé la table de la partie en cours.
var table_prete := false
## Message à montrer à l'arrivée au menu, par exemple après une déconnexion.
var message_menu := ""

var _invite := 0
# Change à chaque tentative : un ancien délai ne doit pas couper une nouvelle connexion.
var _tentative := 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_sur_connexion)
	multiplayer.peer_disconnected.connect(_sur_deconnexion)
	multiplayer.connection_failed.connect(_sur_echec)
	multiplayer.server_disconnected.connect(_sur_deconnexion.bind(1))


func _notification(quoi: int) -> void:
	# Prévient l'autre PC tout de suite quand la fenêtre est fermée.
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		fermer()


func en_reseau() -> bool:
	return mode != Mode.SEUL


## Numéro du joueur assis devant ce PC. Sans objet quand les deux partagent l'écran.
func joueur_local() -> int:
	return 1 if mode == Mode.INVITE else 0


# --- Connexion ---

## Attend un autre joueur. « adresse » limite l'écoute à une carte réseau ; * les prend toutes.
func heberger(adresse := "*") -> Error:
	fermer()
	var pair := ENetMultiplayerPeer.new()
	pair.set_bind_ip(adresse)
	var erreur := pair.create_server(PORT, 1)
	if erreur == OK:
		multiplayer.multiplayer_peer = pair
		mode = Mode.HOTE
	return erreur


func rejoindre(adresse: String) -> Error:
	fermer()
	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_client(adresse, PORT)
	if erreur != OK:
		return erreur
	multiplayer.multiplayer_peer = pair
	mode = Mode.INVITE
	_surveiller_connexion()
	return OK


## Coupe la connexion et revient au mode sur un seul PC.
func fermer() -> void:
	_tentative += 1
	mode = Mode.SEUL
	_invite = 0
	table_prete = false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


## Adresses de ce PC sur le réseau local, la plus probable en premier.
func adresses_locales() -> Array[String]:
	var adresses: Array[String] = []
	for carte in IP.get_local_interfaces():
		var nom := ("%s %s" % [carte["friendly"], carte["name"]]).to_lower()
		if CARTES_VIRTUELLES.any(func(mot: String) -> bool: return mot in nom):
			continue
		for adresse: String in carte["addresses"]:
			if _est_locale(adresse) and adresse not in adresses:
				adresses.append(adresse)
	# Les box donnent presque toujours une adresse en 192.168.
	var box := adresses.filter(func(a: String) -> bool: return a.begins_with("192.168."))
	var autres := adresses.filter(func(a: String) -> bool: return not a.begins_with("192.168."))
	adresses.assign(box + autres)
	return adresses


func _est_locale(adresse: String) -> bool:
	if adresse.begins_with("192.168.") or adresse.begins_with("10."):
		return true
	var morceaux := adresse.split(".")
	return morceaux.size() == 4 and morceaux[0] == "172" and int(morceaux[1]) in range(16, 32)


func _surveiller_connexion() -> void:
	var tentative := _tentative
	await get_tree().create_timer(DELAI_CONNEXION).timeout
	if tentative == _tentative and _invite == 0:
		_sur_echec()


func _sur_connexion(pair: int) -> void:
	_invite = pair
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	enet.get_peer(pair).set_timeout(0, SILENCE_MIN, SILENCE_MAX)
	adversaire_connecte.emit()


func _sur_echec() -> void:
	fermer()
	connexion_echouee.emit()


func _sur_deconnexion(_pair: int) -> void:
	# Chez l'invité, Godot signale deux fois le départ de l'hôte.
	if en_reseau():
		revenir_au_menu("L'autre joueur a quitté la partie.")


# --- Début et fin de partie ---

func jouer_seul() -> void:
	fermer()
	get_tree().change_scene_to_file(SCENE_PARTIE)


## Chez l'hôte : ouvre une nouvelle table sur les deux PC.
func commencer_partie() -> void:
	table_prete = false
	_ouvrir_table.rpc_id(_invite)
	get_tree().change_scene_to_file(SCENE_PARTIE)


## Chez l'invité : la table est chargée, l'hôte peut commencer.
func annoncer_table_prete() -> void:
	_noter_invite_pret.rpc_id(1)


func revenir_au_menu(message := "") -> void:
	fermer()
	message_menu = message
	get_tree().change_scene_to_file(SCENE_MENU)


# --- Messages pendant la partie ---

func demander(action: StringName, valeur: int, usage: int) -> void:
	_recevoir_action.rpc_id(1, action, valeur, usage)


func envoyer_ecran(ecran: Dictionary) -> void:
	if table_prete:
		_recevoir_ecran.rpc_id(_invite, ecran)


func envoyer_geste(noeud: StringName, methode: StringName, arguments: Array) -> void:
	if table_prete:
		_recevoir_geste.rpc_id(_invite, noeud, methode, arguments)


func envoyer_des(instant: float, positions: PackedFloat32Array) -> void:
	if table_prete:
		_recevoir_des.rpc_id(_invite, instant, positions)


@rpc("authority", "call_remote", "reliable")
func _ouvrir_table() -> void:
	get_tree().change_scene_to_file(SCENE_PARTIE)


@rpc("any_peer", "call_remote", "reliable")
func _noter_invite_pret() -> void:
	if mode == Mode.HOTE:
		table_prete = true
		invite_pret.emit()


@rpc("any_peer", "call_remote", "reliable")
func _recevoir_action(action: StringName, valeur: int, usage: int) -> void:
	if mode == Mode.HOTE and table_prete:
		action_recue.emit(action, valeur, usage)


@rpc("authority", "call_remote", "reliable")
func _recevoir_ecran(ecran: Dictionary) -> void:
	ecran_recu.emit(ecran)


@rpc("authority", "call_remote", "reliable")
func _recevoir_geste(noeud: StringName, methode: StringName, arguments: Array) -> void:
	geste_recu.emit(noeud, methode, arguments)


# Un message perdu n'est pas renvoyé : le suivant arrive un trentième de seconde plus tard.
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _recevoir_des(instant: float, positions: PackedFloat32Array) -> void:
	des_recus.emit(instant, positions)
