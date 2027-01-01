class_name Carte
extends StaticBody3D
## Une carte à jouer posée sur la table. Son recto est tourné vers le haut.

const TAILLE := Vector2(0.11, 0.154)
const SOULEVEMENT := Vector3(0, 0.014, -0.018)

## Numéro de la carte, de 0 à 51 (voir Paquet).
var numero := 0

## Vrai quand la souris est sur la carte : elle se soulève. Le corps, lui, ne bouge pas.
var survolee := false:
	set(nouveau):
		survolee = nouveau
		_visuel.position = SOULEVEMENT if survolee else Vector3.ZERO
		_contour.visible = survolee

var _mouvement: Tween

@onready var _visuel: Node3D = $Visuel
@onready var _contour: MeshInstance3D = $Visuel/Contour
@onready var _recto: MeshInstance3D = $Visuel/Recto
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	# Toutes les faces sont dans une seule image : 13 rangs en largeur, 4 couleurs en hauteur.
	var materiau: StandardMaterial3D = _recto.get_active_material(0).duplicate()
	materiau.uv1_offset = Vector3((numero % 13) / 13.0, floorf(numero / 13.0) / 4.0, 0)
	_recto.material_override = materiau


## Glisse depuis la pioche en se retournant, face visible à l'arrivée.
func glisser(depart: Vector3, arrivee: Transform3D, duree: float) -> void:
	var rotation_arrivee := arrivee.basis.get_rotation_quaternion()
	_animer(duree, func(t: float) -> void:
		var position_t := depart.lerp(arrivee.origin, t) + Vector3.UP * 0.16 * sin(PI * t)
		var retournement := Quaternion(Vector3.BACK, PI * (1.0 - t))
		var orientation := Quaternion.IDENTITY.slerp(rotation_arrivee, t)
		global_transform = Transform3D(Basis(orientation * retournement), position_t))


## Glisse à plat jusqu'à une autre place. « saut » est la hauteur du trajet.
func deplacer(arrivee: Transform3D, duree: float, saut := 0.0) -> void:
	var depart := global_transform
	_animer(duree, func(t: float) -> void:
		global_transform = depart.interpolate_with(arrivee, t)
		global_position.y += saut * sin(PI * t))


## Met la carte à sa place tout de suite.
func poser(place: Transform3D) -> void:
	if _mouvement:
		_mouvement.kill()
	_collision.disabled = false
	global_transform = place


func _animer(duree: float, placer: Callable) -> void:
	if _mouvement:
		_mouvement.kill()
	_collision.disabled = true
	placer.call(0.0)
	_mouvement = create_tween()
	_mouvement.tween_method(placer, 0.0, 1.0, duree) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mouvement.tween_callback(func() -> void: _collision.disabled = false)
