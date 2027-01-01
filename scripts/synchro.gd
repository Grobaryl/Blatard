class_name Synchro
extends Node
## Partage la partie entre deux PC. Sur un seul PC, ce nœud ne fait rien.
## Chez l'hôte, Principale joue la partie sur une interface cachée, qui montre ce que verrait le
## joueur dont c'est le tour. Synchro en tire l'écran de chaque joueur : celui de l'hôte est
## une copie de l'interface, celui de l'invité lui est envoyé.
## Les clics des deux joueurs passent par « _agir », puis Principale vérifie qu'ils sont permis.

## Un joueur demande une action. À traiter chez l'hôte.
signal action_demandee(joueur: int, action: StringName, valeur: int, usage: int)

## Écrans et positions des dés envoyés par seconde.
const ENVOIS_PAR_SECONDE := 30.0
## Retard d'affichage des dés chez l'invité, en secondes : il cache les petits à-coups du réseau.
const RETARD_DES := 0.1
## Au-delà de cette distance entre deux positions, en mètres, le dé est déplacé d'un coup.
const SAUT_DE := 0.3
## Nombres envoyés pour un dé : visible, position (3), orientation (4).
const TAILLE_DE := 8
## Un double-clic sur le bouton précédent ne doit pas choisir à la place du joueur.
const DELAI_DOUBLE_CLIC := 0.4
## Les mouvements que l'hôte peut faire refaire chez l'invité, et rien d'autre.
const GESTES := {
	&"Pioche": [&"afficher_reste", &"donner", &"defausser"],
	&"Pieces": [&"donner", &"retirer"],
	&"ReserveLumiere": [&"ajouter", &"retirer"],
}
const BOUTONS := {
	&"BoutonLancer": &"bouton",
	&"BoutonAttaquer": &"attaquer",
	&"BoutonPiocher": &"piocher",
	&"BoutonDiviser": &"diviser",
	&"BoutonBlesser": &"blesser",
	&"BoutonSoigner": &"soigner",
	&"BoutonRejouer": &"rejouer",
}

## Renvoie ce que voit un joueur (0 ou 1). Fourni par Principale chez l'hôte.
var lire_ecran: Callable

var _interface: CanvasLayer
var _panneau: PanneauCarte
var _des: Array[De] = []
var _temps := 0.0
var _dernier_ecran_invite := {}
# Dernier écran montré sur ce PC.
var _ecran := {}
var _ouverture_choix := 0.0
# Chez l'invité : positions reçues, avec l'heure de l'hôte, et écart entre les deux horloges.
var _positions: Array[Array] = []
var _decalage := INF

@onready var _partie: Node3D = get_parent()
@onready var _selection: SelectionDes = $"../SelectionDes"
@onready var _selection_cartes: SelectionCartes = $"../SelectionCartes"
@onready var _pioche: Pioche = $"../Pioche"
@onready var _reserve: ReserveLumiere = $"../ReserveLumiere"
@onready var _compteur: Compteur = $"../Compteur"


func _ready() -> void:
	set_process(false)


## Chez l'hôte : montre la table, puis attend que l'invité ait chargé la sienne.
func preparer_hote() -> void:
	var logique: CanvasLayer = $"../Interface"
	_interface = _copier(logique)
	logique.hide()
	_partie.add_child(_interface)
	_preparer()
	Reseau.action_recue.connect(_sur_action_invite)
	_montrer({})
	if not Reseau.table_prete:
		await Reseau.invite_pret
	set_process(true)


## Chez l'invité : tout ce qui s'affiche viendra de l'hôte.
func preparer_invite() -> void:
	_interface = $"../Interface"
	_preparer()
	for de in _des:
		de.retirer()
	Reseau.ecran_recu.connect(_montrer)
	Reseau.geste_recu.connect(_refaire)
	Reseau.des_recus.connect(_noter_positions)
	_montrer({})
	set_process(true)
	Reseau.annoncer_table_prete()


## Chez l'hôte : fait refaire chez l'invité un mouvement qui vient d'être fait ici.
func repeter(noeud: Node, methode: StringName, arguments: Array) -> void:
	if Reseau.mode == Reseau.Mode.HOTE:
		Reseau.envoyer_geste(noeud.name, methode, arguments)


func _process(delta: float) -> void:
	if Reseau.mode == Reseau.Mode.INVITE:
		_placer_des()
		return
	_temps += delta
	if _temps < 1.0 / ENVOIS_PAR_SECONDE:
		return
	_temps = 0.0
	_montrer(lire_ecran.call(0))
	var ecran_invite: Dictionary = lire_ecran.call(1)
	if ecran_invite != _dernier_ecran_invite:
		_dernier_ecran_invite = ecran_invite
		Reseau.envoyer_ecran(ecran_invite)
	Reseau.envoyer_des(_maintenant(), _lire_positions())


# --- Clics ---

func _preparer() -> void:
	for lanceur: Lanceur in [$"../Des", $"../DeBonus", $"../DeTenebres"]:
		_des.append_array(lanceur.des)
	for nom: StringName in BOUTONS:
		var bouton: Button = _noeud(nom)
		bouton.pressed.connect(_sur_bouton.bind(bouton, BOUTONS[nom]))
	(_noeud(&"BoutonMenu") as Button).pressed.connect(Reseau.revenir_au_menu)
	_panneau = _noeud(&"PanneauCarte")
	_panneau.utilisee.connect(_sur_carte_utilisee)
	_panneau.fermee.connect(_agir.bind(&"lire_carte", 0))
	_selection.de_clique.connect(_sur_de_clique)
	_selection_cartes.carte_cliquee.connect(_sur_carte_cliquee)


func _sur_bouton(bouton: Button, action: StringName) -> void:
	if bouton.get_parent() == _noeud(&"Choix") and _maintenant() - _ouverture_choix < DELAI_DOUBLE_CLIC:
		return
	# Un second clic ne part pas. L'hôte renvoie l'écran après chaque action, même refusée.
	bouton.disabled = true
	_agir(action)


func _sur_de_clique(de: De) -> void:
	_agir(&"de", _selection.candidats.find(de))


func _sur_carte_cliquee(carte: Carte) -> void:
	var effets: Dictionary[EffetsCartes.Usage, String] = {}
	var textes: Dictionary = _ecran["cartes"].get(carte.numero, {})
	for usage: int in textes:
		effets[usage as EffetsCartes.Usage] = textes[usage]
	if effets.is_empty():
		return
	_panneau.ouvrir(carte, Reseau.joueur_local(), effets)
	_agir(&"lire_carte", 1)


func _sur_carte_utilisee(carte: Carte, usage: EffetsCartes.Usage) -> void:
	_agir(&"carte", carte.numero, usage)


func _agir(action: StringName, valeur := 0, usage := 0) -> void:
	if Reseau.mode == Reseau.Mode.HOTE:
		action_demandee.emit(0, action, valeur, usage)
	else:
		Reseau.demander(action, valeur, usage)


func _sur_action_invite(action: StringName, valeur: int, usage: int) -> void:
	action_demandee.emit(1, action, valeur, usage)
	_dernier_ecran_invite = {}


# --- Écran ---

# Affiche un écran décrit par Principale.ecran_pour. Vide : la partie n'a pas commencé.
func _montrer(ecran: Dictionary) -> void:
	if ecran.is_empty():
		for nom: StringName in [&"BoutonLancer", &"Resultat", &"Choix", &"Consigne"]:
			_noeud(nom).hide()
		(_noeud(&"ValeurTenebres") as Label).text = ""
		(_noeud(&"AideTenebres") as Label).text = ""
		_montrer_info("En attente de l'autre joueur…")
		return
	var choix_ferme := not _noeud(&"Choix").visible
	for nom: StringName in ecran["noeuds"]:
		var proprietes: Dictionary = ecran["noeuds"][nom]
		var noeud := _noeud(nom)
		for propriete: StringName in proprietes:
			if noeud.get(propriete) != proprietes[propriete]:
				noeud.set(propriete, proprietes[propriete])
	if choix_ferme and _noeud(&"Choix").visible:
		_ouverture_choix = _maintenant()
	_ecran = ecran
	_montrer_info(ecran["info"])
	if Reseau.mode == Reseau.Mode.INVITE:
		_montrer_table(ecran)
	_selection.active = ecran["actif"]
	_actualiser_cartes(ecran["cartes"])


# L'hôte a déjà ces valeurs sur sa table.
func _montrer_table(ecran: Dictionary) -> void:
	for joueur in 2:
		if _compteur.valeur(joueur) != ecran["points"][joueur]:
			_compteur.fixer(joueur, ecran["points"][joueur])
		for place in _reserve.des[joueur].size():
			var de: DeLumiere = _reserve.des[joueur][place]
			var usage: int = ecran["usages"][joueur][place]
			if de.usage != usage:
				de.usage = usage
	for i in _des.size():
		_des[i].choisi = i in ecran["choisis"]
	# L'écran donne des numéros de dés, ou des places dans la réserve de l'invité.
	var candidats: Array[De] = []
	if ecran["actif"]:
		for numero: int in ecran["candidats"]:
			candidats.append(_reserve.des[1][numero] if ecran["lumiere"] else _des[numero])
	_selection.candidats = candidats


func _actualiser_cartes(textes: Dictionary) -> void:
	var posees: Array[Carte] = []
	var jouables: Array[Carte] = []
	for joueur in 2:
		for carte: Carte in _pioche.cartes[joueur]:
			posees.append(carte)
			if joueur == Reseau.joueur_local() and carte.numero in textes:
				jouables.append(carte)
	_selection_cartes.posees = posees
	_selection_cartes.jouables = jouables
	# L'autre joueur a continué : la carte affichée n'est plus jouable.
	if _panneau.carte_ouverte() and _panneau.carte_ouverte() not in jouables:
		_panneau.fermer()


func _montrer_info(texte: String) -> void:
	var info: Label = _noeud(&"InfoReseau")
	info.text = texte
	info.show()


func _noeud(nom: StringName) -> Control:
	return _interface.get_node("%" + nom)


# Copie sans les connexions : ses boutons ne doivent pas agir directement sur la partie.
func _copier(modele: CanvasLayer) -> CanvasLayer:
	var copie: CanvasLayer = modele.duplicate(DUPLICATE_SCRIPTS)
	copie.name = "InterfaceHote"
	# Sans propriétaire, les noms uniques (%) ne seraient pas trouvés.
	for noeud in copie.find_children("*", "", true, false):
		noeud.owner = copie
	return copie


# --- Mouvements de la table chez l'invité ---

func _refaire(noeud: StringName, methode: StringName, arguments: Array) -> void:
	if methode in GESTES.get(noeud, []):
		# Un dé de lumière utilisé disparaît : il ne doit plus être cliquable.
		if noeud == &"ReserveLumiere":
			_selection.candidats = []
		_partie.get_node(NodePath(noeud)).callv(methode, arguments)


func _lire_positions() -> PackedFloat32Array:
	var positions := PackedFloat32Array()
	for de in _des:
		var lieu := de.global_position
		var sens := de.global_basis.get_rotation_quaternion()
		positions.append_array([1.0 if de.visible else 0.0,
				lieu.x, lieu.y, lieu.z, sens.x, sens.y, sens.z, sens.w])
	return positions


func _noter_positions(instant: float, positions: PackedFloat32Array) -> void:
	if positions.size() != _des.size() * TAILLE_DE:
		return
	# Le trajet le plus rapide donne l'écart des horloges. Il remonte un peu à chaque message,
	# pour suivre un réseau qui ralentit.
	_decalage = minf(_decalage + 0.001, _maintenant() - instant)
	_positions.append([instant, positions])


func _placer_des() -> void:
	if _positions.is_empty():
		return
	var instant := _maintenant() - _decalage - RETARD_DES
	while _positions.size() > 2 and _positions[1][0] <= instant:
		_positions.pop_front()
	var avant: PackedFloat32Array = _positions[0][1]
	var apres: PackedFloat32Array = _positions[-1 if _positions.size() == 1 else 1][1]
	var part := 1.0
	if _positions.size() > 1:
		part = clampf(inverse_lerp(_positions[0][0], _positions[1][0], instant), 0.0, 1.0)
	for i in _des.size():
		var debut := i * TAILLE_DE
		_des[i].visible = (avant if part < 1.0 else apres)[debut] > 0.5
		var depart := _lieu(avant, debut)
		var arrivee := _lieu(apres, debut)
		if depart.origin.distance_to(arrivee.origin) > SAUT_DE:
			_des[i].global_transform = depart if part < 1.0 else arrivee
		else:
			_des[i].global_transform = depart.interpolate_with(arrivee, part)


func _lieu(positions: PackedFloat32Array, debut: int) -> Transform3D:
	var sens := Quaternion(positions[debut + 4], positions[debut + 5],
			positions[debut + 6], positions[debut + 7])
	return Transform3D(Basis(sens.normalized()),
			Vector3(positions[debut + 1], positions[debut + 2], positions[debut + 3]))


func _maintenant() -> float:
	return Time.get_ticks_msec() / 1000.0
