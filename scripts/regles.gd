class_name Regles
extends RefCounted
## Règles de résolution d'un tour. Aucun lien avec la scène : que du calcul.

enum Cas {
	REUSSITE,  ## Total inférieur à 12 ou supérieur à 30.
	REUSSITE_EXACTE,  ## Total égal à 12 ou à 30 : un septième dé est lancé.
	ECHEC,  ## Total de 13 à 29 : le joueur perd des points.
}

const SEUIL_BAS := 12
const SEUIL_HAUT := 30


static func somme(valeurs: Array[int]) -> int:
	var total := 0
	for valeur in valeurs:
		total += valeur
	return total


static func cas(total: int) -> Cas:
	if total == SEUIL_BAS or total == SEUIL_HAUT:
		return Cas.REUSSITE_EXACTE
	if total < SEUIL_BAS or total > SEUIL_HAUT:
		return Cas.REUSSITE
	return Cas.ECHEC


## Écart entre le total et le seuil dépassé, en cas de réussite.
static func ecart_reussite(total: int) -> int:
	return SEUIL_BAS - total if total < SEUIL_BAS else total - SEUIL_HAUT


## Points perdus en cas d'échec : écart avec le seuil le plus proche.
## Exemples : 20 fait perdre 8 points, 21 en fait perdre 9.
static func points_perdus(total: int) -> int:
	return mini(total - SEUIL_BAS, SEUIL_HAUT - total)
