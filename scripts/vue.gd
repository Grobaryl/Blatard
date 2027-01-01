class_name Vue
extends Node3D
## Porte la caméra et la fait tourner autour de la table, d'une place à l'autre.

## Émis quand la caméra commence à tourner.
signal depart
## Émis quand la caméra est arrivée à la place d'un joueur.
signal arrivee(joueur: int)

## Temps laissé pour lire le résultat avant de tourner, en secondes.
@export_range(0.0, 10.0, 0.1) var delai_lecture := 2.5
## Durée du mouvement de caméra, en secondes.
@export_range(0.1, 10.0, 0.1) var duree_rotation := 1.5

## Vrai quand chaque joueur a son propre PC : la caméra reste à sa place.
var fixe := false


## Installe la caméra à la place d'un joueur pour toute la partie.
func fixer(joueur: int) -> void:
	fixe = true
	rotation.y = -PI * joueur


## Attend le délai de lecture, puis amène la caméra à la place du joueur (0 ou 1).
func aller_chez(joueur: int) -> void:
	# Angle négatif : la caméra passe par la gauche du joueur 0, loin du compteur.
	var mouvement := create_tween()
	mouvement.tween_interval(delai_lecture)
	mouvement.tween_callback(depart.emit)
	if fixe:
		mouvement.tween_callback(arrivee.emit.bind(joueur))
		return
	mouvement.tween_property(self, "rotation:y", -PI * joueur, duree_rotation) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	mouvement.tween_callback(arrivee.emit.bind(joueur))
