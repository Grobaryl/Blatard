class_name Compteur
extends StaticBody3D
## Compteur à deux faces posé au bord de la table. Il contient une valeur par
## joueur (0 ou 1), toujours comprise entre 0 et 99.
## Chaque joueur voit sa propre valeur en bas et celle de l'adversaire en haut.
## La couleur suit le joueur : bleu pour le joueur 0, rouge pour le joueur 1.

## Émis quand la valeur d'un joueur vient d'atteindre 0.
signal zero_atteint(joueur: int)

const VALEUR_DEPART := 36
## Limite de l'affichage à deux chiffres. Un joueur qui se soigne peut dépasser 36.
const VALEUR_MAX := 99

var _valeurs: Array[int] = [VALEUR_DEPART, VALEUR_DEPART]

# Pour chaque joueur, l'affichage de sa valeur sur les deux faces.
@onready var _affichages: Array[Array] = [
	[$FaceJoueur0/Toi/Valeur, $FaceJoueur1/Adversaire/Valeur],
	[$FaceJoueur1/Toi/Valeur, $FaceJoueur0/Adversaire/Valeur],
]


func _ready() -> void:
	for joueur in _valeurs.size():
		_afficher(joueur)


func valeur(joueur: int) -> int:
	return _valeurs[joueur]


func fixer(joueur: int, nouvelle: int) -> void:
	var ancienne := _valeurs[joueur]
	_valeurs[joueur] = clampi(nouvelle, 0, VALEUR_MAX)
	_afficher(joueur)
	if _valeurs[joueur] == 0 and ancienne != 0:
		zero_atteint.emit(joueur)


## Retire une quantité à la valeur d'un joueur, sans descendre sous 0.
func diminuer(joueur: int, quantite := 1) -> void:
	fixer(joueur, _valeurs[joueur] - maxi(quantite, 0))


## Ajoute une quantité à la valeur d'un joueur, sans dépasser la limite.
## Renvoie les points réellement gagnés.
func augmenter(joueur: int, quantite: int) -> int:
	var ancienne := _valeurs[joueur]
	fixer(joueur, ancienne + maxi(quantite, 0))
	return _valeurs[joueur] - ancienne


## Échange les valeurs des deux joueurs.
func echanger() -> void:
	_valeurs.reverse()
	for joueur in _valeurs.size():
		_afficher(joueur)


func _afficher(joueur: int) -> void:
	for affichage: Label3D in _affichages[joueur]:
		affichage.text = "%02d" % _valeurs[joueur]
