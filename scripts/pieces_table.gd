class_name PiecesTable
extends Node3D
## Les trois pièces d'échecs posées devant les joueurs. Ne fait qu'afficher : qui possède
## quoi est décidé par PiecesEchecs. Les enfants suivent l'ordre de PiecesEchecs.Piece.

## Place du roi, vue du joueur : entre les dés gardés et les dés de lumière.
@export var premiere_place := Vector3(0.258, 0.755, 0.585)
@export var ecart := 0.052
## Durée du trajet d'une pièce, en secondes.
@export var duree_trajet := 0.8

var _mouvements: Array[Tween] = [null, null, null]


## Fait glisser une pièce devant un joueur. Si elle n'est pas encore sur la table,
## elle sort du point donné.
func donner(piece: int, joueur: int, depart: Vector3) -> void:
	var corps: StaticBody3D = get_child(piece)
	var cote := Basis(Vector3.UP, PI * joueur)
	var nouvelle := not corps.visible
	if nouvelle:
		corps.global_position = depart
	depart = corps.global_position
	corps.global_basis = cote
	corps.show()
	_activer(corps, false)
	var arrivee := to_global(cote * (premiere_place + Vector3.RIGHT * ecart * piece))
	var maillage: Node3D = corps.get_node("Maillage")
	var mouvement := _nouveau_mouvement(piece)
	mouvement.tween_method(func(t: float) -> void:
		corps.global_position = depart.lerp(arrivee, t) + Vector3.UP * 0.12 * sin(PI * t)
		maillage.scale = Vector3.ONE * (maxf(t, 0.01) if nouvelle else 1.0),
		0.0, 1.0, duree_trajet).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	mouvement.tween_callback(_activer.bind(corps, true))


## Une pièce perdue quitte la table.
func retirer(piece: int) -> void:
	var corps: StaticBody3D = get_child(piece)
	_activer(corps, false)
	var mouvement := _nouveau_mouvement(piece)
	mouvement.tween_property(corps.get_node("Maillage"), "scale", Vector3.ONE * 0.01, duree_trajet)
	mouvement.tween_callback(corps.hide)


func _nouveau_mouvement(piece: int) -> Tween:
	if _mouvements[piece]:
		_mouvements[piece].kill()
	_mouvements[piece] = create_tween()
	return _mouvements[piece]


func _activer(corps: StaticBody3D, actif: bool) -> void:
	(corps.get_node("Collision") as CollisionShape3D).disabled = not actif
