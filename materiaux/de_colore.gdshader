shader_type spatial;
// Reprend le dessin du dé (points sombres sur fond clair) avec d'autres couleurs.

uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 couleur_corps : source_color = vec3(0.1);
uniform vec3 couleur_points : source_color = vec3(1.0);
uniform vec3 lueur_corps : source_color = vec3(0.0);
uniform vec3 lueur_points : source_color = vec3(0.0);
uniform float force_lueur = 1.0;
uniform float rugosite : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	float corps = smoothstep(0.1, 0.5, texture(dessin, UV).g);
	ALBEDO = mix(couleur_points, couleur_corps, corps);
	EMISSION = mix(lueur_points, lueur_corps, corps) * force_lueur;
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = rugosite;
}
