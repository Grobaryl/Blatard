class_name EtatPartie
extends RefCounted
## Où en est la partie. Principale le crée et le partage avec les scripts qui la font avancer.
## Aucun lien avec la scène.

## Ce que le jeu est en train de faire ou d'attendre.
enum Etape {
	TENEBRES, LANCER, CHOISIR, MODIFIER, BONUS, DECIDER, ATTAQUER, PAUSE_ATTAQUE, RENFORCER, FIN_DE_TOUR, PARTIE_FINIE,
}

var etape := Etape.LANCER
## Joueur dont c'est le tour (0 ou 1).
var joueur := 0
## Total des six dés gardés.
var total := 0
## L'attaque en cours, ou la dernière.
var attaque: Attaque
## Dernière valeur notée par chaque joueur après une réussite. C'est la valeur visée en attaque,
## ou le résultat du septième dé après un 12 ou un 30.
var valeurs_notees: Array[int] = [0, 0]
## La pioche et les cartes de chaque joueur.
var paquet := Paquet.new()
## La valeur des ténèbres et les dés de lumière de chaque joueur.
var lumiere := Lumiere.new()
## Qui possède le roi, la dame et le fou.
var pieces := PiecesEchecs.new()
## Quand et pour quoi les cartes sont jouables.
var effets := EffetsCartes.new(pieces)
