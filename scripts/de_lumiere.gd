class_name DeLumiere
extends De
## Un dé de lumière. Il n'est jamais lancé : il montre toujours la valeur gagnée.

const CONTOUR_AJOUT := preload("res://materiaux/contour_ajout.tres")
const CONTOUR_RETRAIT := preload("res://materiaux/contour_retrait.tres")

## 1 : ajouté, -1 : retiré, 0 : inutilisé.
var usage := 0:
	set(nouveau):
		usage = nouveau
		_afficher_contour()
		_signe.visible = usage != 0
		_signe.text = ("+%d" if usage > 0 else "−%d") % valeur()

var _decalage_signe := Vector3.ZERO

@onready var _signe: Label3D = $Signe


## Tourne la face donnée vers le haut. « cote » est l'orientation du joueur assis devant.
func montrer(face: int, cote: Basis) -> void:
	var axe: Vector3 = FACES[face]
	var redresse := Basis(Vector3.RIGHT, PI) if axe == Vector3.DOWN \
			else Basis(Quaternion(axe, Vector3.UP))
	global_basis = cote * redresse
	# Le signe reste face au joueur, devant le dé, quelle que soit la face du dessus.
	_signe.top_level = true
	_signe.global_basis = cote * Basis(Vector3.RIGHT, deg_to_rad(-35))
	_decalage_signe = cote * Vector3(0, 0.004, 0.036)


func _process(_delta: float) -> void:
	_signe.global_position = global_position + _decalage_signe


func _afficher_contour() -> void:
	if usage > 0:
		_maillage.material_overlay = CONTOUR_AJOUT
	elif usage < 0:
		_maillage.material_overlay = CONTOUR_RETRAIT
	else:
		super()
