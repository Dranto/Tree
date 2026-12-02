// Loi « nuit » de l'étage de l'humus (jalon 15, scripts/etage_nuit.gd) : une seule passe plein écran.
// Chaque source est un disque aplati (vue de trois quarts) qui ouvre le noir ; les sources se mêlent
// en « écran » (deux lueurs voisines éclairent plus qu'une seule, sans dépasser 1).
shader_type canvas_item;

const int MAX_LIGHTS = 64;
// x, y (px de l'écran), rayon (px), intensité (0-1).
uniform vec4 lights[MAX_LIGHTS];
uniform int count = 0;
// Couleur du noir (alpha : opacité au plus noir).
uniform vec4 night : source_color = vec4(0.015, 0.012, 0.008, 0.95);
// Lumière minimale partout (réglage « nuit plus claire »).
uniform float ambient = 0.0;
// Taille du rectangle (px de l'écran).
uniform vec2 size = vec2(1600.0, 900.0);
// Aplatissement vertical des disques de lumière.
uniform float flatten = 1.35;

void fragment() {
	vec2 p = UV * size;
	float dark = 1.0 - ambient;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= count) {
			break;
		}
		vec4 l = lights[i];
		vec2 d = (p - l.xy) * vec2(1.0, flatten);
		float k = 1.0 - smoothstep(l.z * 0.2, l.z, length(d));
		dark *= 1.0 - clamp(l.w * k, 0.0, 1.0);
	}
	COLOR = vec4(night.rgb, night.a * dark);
}
