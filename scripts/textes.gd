class_name Textes
extends RefCounted
## Fabrique les phrases du jeu. Aucun lien avec la scène : Affichage les montre.

## Article et nom de chaque pièce, dans l'ordre de PiecesEchecs.Piece.
const NOMS_PIECES: Array[String] = ["le roi", "la dame", "le fou"]


static func pluriel(nombre: int) -> String:
	return "s" if nombre > 1 else ""


static func points(nombre: int) -> String:
	return "%d point%s" % [nombre, pluriel(nombre)]


static func relance(nombre: int) -> String:
	return "Relancer %d dé%s" % [nombre, pluriel(nombre)]


## Exemples : « 13 », « 13 + 4 = 17 », « 13 − 2 = 11 ».
static func operation(depart: int, modification: int) -> String:
	if modification == 0:
		return str(depart)
	var signe := "+" if modification > 0 else "−"
	return "%d %s %d = %d" % [depart, signe, absi(modification), depart + modification]


# --- Résultat des six dés ---

static func reussite_prevue(issue: PiecesEchecs.Issue, total: int) -> String:
	var suite := "valeur %d" % Regles.ecart_reussite(total)
	if PiecesEchecs.Action.DIVISER in issue.actions:
		suite = "PV adverses divisés par 2"
	elif issue.septieme_de:
		suite = "avec un dé de plus à lancer"
	elif PiecesEchecs.Action.ATTAQUER not in issue.actions:
		suite = "sans attaque"
	return "Réussite, %s%s" % [suite, pertes(issue.perdues, ", ")]


static func echec_prevu(issue: PiecesEchecs.Issue, total: int) -> String:
	return "Échec, %s en moins%s" % [points(Regles.points_perdus(total)), pertes(issue.perdues, ", ")]


## Explique en une phrase l'effet de la dame et du fou. Vide s'ils n'ont rien changé.
static func effet_pieces(issue: PiecesEchecs.Issue, total: int) -> String:
	if issue.perdues.is_empty():
		if PiecesEchecs.Action.DIVISER not in issue.actions:
			return ""
		return "%s remplace l'attaque" % ("La dame" if total >= Regles.SEUIL_HAUT else "Le fou")
	var texte := pertes(issue.perdues, "")
	texte = texte[0].to_upper() + texte.substr(1)
	if issue.perdues.size() == 1:
		texte += " (total au-dessus de 12)" if issue.perdues[0] == PiecesEchecs.Piece.FOU \
				else " (total en dessous de 30)"
	if not issue.actions.is_empty() and PiecesEchecs.Action.DIVISER not in issue.actions:
		texte += " : pas d'attaque"
	return texte


## Exemples : « dame perdue », « fou perdu », « dame et fou perdus ».
static func pertes(perdues: Array[PiecesEchecs.Piece], debut: String) -> String:
	if perdues.is_empty():
		return ""
	if perdues.size() == 2:
		return debut + "dame et fou perdus"
	return debut + ("fou perdu" if perdues[0] == PiecesEchecs.Piece.FOU else "dame perdue")


## Exemple : « 2 points du dé de lumière seront perdus : le résultat sera 36 ».
static func gaspillage(nombre: int, nombre_des: int, total: int) -> String:
	return "%s %s de lumière %s : le résultat sera %d" % [
		points(nombre),
		"des dés" if nombre_des > 1 else "du dé",
		"seront perdus" if nombre > 1 else "sera perdu",
		total,
	]


# --- Effets des cartes ---

static func couleur_carte(carte: int, effets: EffetsCartes) -> String:
	if Paquet.est_rouge(carte):
		return "Le joueur %d devra garder au moins %d dés sur ce lancer." \
				% [effets.lanceur + 1, effets.minimum_a_garder() + 1]
	var texte := "Relance le dé qui vient d'être lancé."
	if effets.des_lances > 1:
		texte = "Relance les %d dés qui viennent d'être lancés." % effets.des_lances
	if effets.rouges > 0:
		texte += " Annule les cartes rouges jouées sur ce lancer."
	return texte


static func valeur_as(points_joueur_1: int, points_joueur_2: int) -> String:
	return "Échange les points : %d pour le joueur 1, %d pour le joueur 2." \
			% [points_joueur_1, points_joueur_2]


## « volee » : la pièce appartient à l'adversaire.
static func valeur_piece(piece: PiecesEchecs.Piece, volee: bool) -> String:
	var texte := "%s %s. " % ["Vole" if volee else "Donne", NOMS_PIECES[piece]]
	match piece:
		PiecesEchecs.Piece.ROI:
			texte += "Tu gagnes deux dés de lumière au lieu d'un."
		PiecesEchecs.Piece.DAME:
			texte += "À 30 ou plus, tu divises les PV adverses par 2. En dessous, pas d'attaque et la dame est perdue."
		PiecesEchecs.Piece.FOU:
			texte += "À 12 ou moins, tu divises les PV adverses par 2. Au-dessus, pas d'attaque et le fou est perdu."
	return texte
