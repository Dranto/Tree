// Portrait d'une stèle de gardien (guardian_stele.gd) : le boss, rendu une fois en couleur, passe à
// l'encre sur papier (ink 1) ou garde ses couleurs (ink 0) ; glow l'éclaire sur les temps de son morceau.
// La texture vient d'un SubViewport transparent (alpha prémultiplié) : repassée en alpha droit.
shader_type canvas_item;

uniform float ink : hint_range(0.0, 1.0) = 1.0;
uniform float glow = 0.0;
uniform vec4 paper : source_color = vec4(0.86, 0.81, 0.68, 1.0);
uniform vec4 ink_col : source_color = vec4(0.17, 0.14, 0.12, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.a > 0.001 ? tex.rgb / tex.a : vec3(0.0);
	float l = dot(rgb, vec3(0.3, 0.59, 0.11));
	vec3 inked = mix(ink_col.rgb, paper.rgb, smoothstep(0.08, 0.8, l));
	rgb = mix(rgb, inked, ink) * (1.0 + glow);
	COLOR = vec4(rgb, tex.a) * tint;
}
