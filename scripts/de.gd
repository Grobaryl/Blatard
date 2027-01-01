class_name De
extends RigidBody3D
## Un dé à six faces. Les faces opposées totalisent 7.

const FACES := {
	1: Vector3.UP, 6: Vector3.DOWN,
	2: Vector3.BACK, 5: Vector3.FORWARD,
	3: Vector3.RIGHT, 4: Vector3.LEFT,
}

## En dessous de ces vitesses (m/s et rad/s), le dé est considéré comme arrêté.
const VITESSE_ARRET := 0.02
const ROTATION_ARRET := 0.2

const CONTOUR_SURVOL := preload("res://materiaux/contour_survol.tres")
const CONTOUR_CHOISI := preload("res://materiaux/contour_choisi.tres")

## Vrai quand la souris est sur le dé.
var survole := false:
	set(nouveau):
		survole = nouveau
		_afficher_contour()
## Vrai quand le joueur veut garder le dé.
var choisi := false:
	set(nouveau):
		choisi = nouveau
		_afficher_contour()

var _glissement: Tween

@onready var _maillage: MeshInstance3D = $Maillage
@onready var _collision: CollisionShape3D = $Collision


## Place le dé dans la main du joueur, orienté au hasard, puis le lance.
func lancer(depart: Vector3, vitesse: Vector3, rotation_max: float) -> void:
	show()
	freeze = false
	_collision.disabled = false
	global_transform = Transform3D(Basis(_orientation_au_hasard()), depart)
	reset_physics_interpolation()
	sleeping = false
	linear_velocity = vitesse
	angular_velocity = Vector3(
		randf_range(-rotation_max, rotation_max),
		randf_range(-rotation_max, rotation_max),
		randf_range(-rotation_max, rotation_max))


## Donne une petite impulsion vers le haut et sur le côté, dans une direction au hasard.
func pousser(force: float) -> void:
	sleeping = false
	var direction := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
	apply_central_impulse((Vector3.UP + direction * 0.5) * force * mass)
	# Le dé bascule dans le sens où il part, comme poussé du bout du doigt.
	angular_velocity = Vector3.UP.cross(direction) * force * 12.0


## Fait glisser le dé jusqu'à une place, sans changer la face du dessus.
## Le dé est ensuite figé : aucun autre dé ne peut le déplacer.
func ranger(arrivee: Vector3, duree: float) -> void:
	if _glissement:
		_glissement.kill()
	freeze = true
	_collision.disabled = true
	var depart := global_position
	var rotation_depart := global_basis.get_rotation_quaternion()
	var rotation_arrivee := _orientation_droite()
	_glissement = create_tween()
	_glissement.tween_method(func(t: float) -> void:
		# Un petit saut, pour passer au-dessus des autres dés.
		var position_t := depart.lerp(arrivee, t) + Vector3.UP * 0.08 * sin(PI * t)
		global_transform = Transform3D(
				Basis(rotation_depart.slerp(rotation_arrivee, t)), position_t),
		0.0, 1.0, duree).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glissement.tween_callback(func() -> void: _collision.disabled = false)


## Enlève le dé de la table jusqu'à son prochain lancer.
func retirer() -> void:
	hide()
	freeze = true
	_collision.disabled = true


func est_arrete() -> bool:
	return sleeping or (linear_velocity.length() < VITESSE_ARRET
			and angular_velocity.length() < ROTATION_ARRET)


## Valeur de la face tournée vers le haut.
func valeur() -> int:
	var meilleure := 1
	for face: int in FACES:
		if _hauteur(face) > _hauteur(meilleure):
			meilleure = face
	return meilleure


## Faux si le dé est « cassé », c'est-à-dire appuyé de travers.
func est_a_plat() -> bool:
	return _hauteur(valeur()) > 0.99


func _hauteur(face: int) -> float:
	return (global_basis * (FACES[face] as Vector3)).y


# Même face vers le haut, mais bien à plat et aligné sur la table.
func _orientation_droite() -> Quaternion:
	var haut: Vector3 = FACES[valeur()]
	var cote := Vector3(haut.y, haut.z, haut.x)
	var direction := global_basis * cote
	var angle := snappedf(atan2(direction.x, direction.z), PI / 2)
	var vers := Vector3(sin(angle), 0, cos(angle))
	var modele := Basis(haut, cote, haut.cross(cote))
	var cible := Basis(Vector3.UP, vers, Vector3.UP.cross(vers))
	return (cible * modele.transposed()).get_rotation_quaternion()


func _afficher_contour() -> void:
	if choisi:
		_maillage.material_overlay = CONTOUR_CHOISI
	elif survole:
		_maillage.material_overlay = CONTOUR_SURVOL
	else:
		_maillage.material_overlay = null


# Quaternion uniforme : aucune face n'est favorisée au départ.
func _orientation_au_hasard() -> Quaternion:
	var q := Quaternion(randfn(0, 1), randfn(0, 1), randfn(0, 1), randfn(0, 1))
	return q.normalized() if q.length() > 0.001 else Quaternion.IDENTITY
