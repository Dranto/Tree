// Sprites cuits des Flétris (scripts/sprite_bake.gd) : l'atlas est en alpha prémultiplié (rendu
// d'un SubViewport transparent). La couleur du dessin porte la teinte d'état ou l'éclair du coup
// reçu : rgb = couleur visée, 1 - alpha = part de cette couleur.
// Élite (outline = 1) : un liseré doré autour de la silhouette, lu dans les pixels voisins de
// l'image (les cases de l'atlas ont une marge transparente plus large que le liseré).
// Variante d'étage (look > 0, Flétris terrés, scripts/sprite_bake.gd › material) : 1 humus, les corps pâlis
// et les yeux de braise voilés de lait ; 2 galeries, une croûte d'argile par plaques ; 3 nappe, les corps
// refroidis et mouillés, un luisant d'eau qui glisse. col_a, col_b, col_c : couleurs de la palette de l'étage.
shader_type canvas_item;
render_mode blend_premul_alpha;

uniform float outline = 0.0;
uniform vec4 outline_color : source_color = vec4(0.85, 0.71, 0.4, 1.0);
// Épaisseur du liseré, en pixels de l'atlas (×3 : un peu plus d'un pixel du jeu).
uniform float outline_px = 4.0;

uniform int look = 0;
uniform vec4 col_a : source_color = vec4(1.0);
uniform vec4 col_b : source_color = vec4(1.0);
uniform vec4 col_c : source_color = vec4(0.5);

varying vec4 tint;
varying vec2 local;

void vertex() {
	tint = COLOR;
	// Position sur le Flétri (pas dans l'atlas) : les plaques ne sautent pas d'une image de marche à l'autre.
	local = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// c : couleur prémultipliée de l'atlas. Rend la couleur prémultipliée de la variante.
vec4 variant(vec4 c) {
	if (c.a < 0.01) {
		return c;
	}
	vec3 b = c.rgb / c.a;
	float lum = dot(b, vec3(0.299, 0.587, 0.114));
	// Braise : très clair, chaud, saturé (yeux, cœurs de braise), pas les corps ocre.
	float ember = smoothstep(0.2, 0.4, b.r - b.b) * smoothstep(0.66, 0.8, lum);
	if (look == 1) {
		// Humus : le corps se délave sans s'éclaircir (dans la nuit, il ne doit pas se voir mieux qu'avant), les yeux se couvrent d'un voile de lait.
		b = mix(b, vec3(lum) * 0.92 + col_a.rgb * 0.1, 0.6);
		b = mix(b, col_b.rgb, ember * 0.75);
	} else if (look == 2) {
		// Galeries : l'argile tient en plaques, plus épaisse vers les pieds, bordées d'une ombre, et laisse les yeux.
		float n = vnoise(local * 0.16) * 0.65 + vnoise(local * 0.43) * 0.35 + local.y * 0.0035;
		float cover = smoothstep(0.4, 0.46, n);
		float rim = cover * (1.0 - smoothstep(0.46, 0.54, n));
		vec3 clay = mix(col_a.rgb, col_b.rgb, smoothstep(0.45, 0.8, vnoise(local * 0.5)));
		clay = mix(clay, col_c.rgb, rim * 0.8);
		b = mix(b, clay, cover * 0.92 * (1.0 - ember));
	} else if (look == 3) {
		// Nappe : refroidie par l'eau, un luisant mouillé qui glisse sur les parties claires.
		b = mix(b, b * vec3(0.78, 0.96, 1.08) + col_a.rgb * 0.16, 0.65);
		float band = sin(local.y * 0.33 + local.x * 0.21 - TIME * 1.1);
		float gloss = smoothstep(0.82, 0.98, band) * smoothstep(0.1, 0.5, lum) * (1.0 - ember);
		b = mix(b, col_b.rgb, gloss * 0.6);
	}
	return vec4(clamp(b, 0.0, 1.0) * c.a, c.a);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (look > 0) {
		c = variant(c);
	}
	c.rgb = mix(c.rgb, tint.rgb * c.a, 1.0 - tint.a);
	if (outline > 0.5) {
		vec2 d = TEXTURE_PIXEL_SIZE * outline_px;
		float n = 0.0;
		n = max(n, textureLod(TEXTURE, UV + vec2(d.x, 0.0), 0.0).a);
		n = max(n, textureLod(TEXTURE, UV - vec2(d.x, 0.0), 0.0).a);
		n = max(n, textureLod(TEXTURE, UV + vec2(0.0, d.y), 0.0).a);
		n = max(n, textureLod(TEXTURE, UV - vec2(0.0, d.y), 0.0).a);
		n = max(n, textureLod(TEXTURE, UV + d * 0.7, 0.0).a);
		n = max(n, textureLod(TEXTURE, UV - d * 0.7, 0.0).a);
		n = max(n, textureLod(TEXTURE, UV + vec2(d.x, -d.y) * 0.7, 0.0).a);
		n = max(n, textureLod(TEXTURE, UV + vec2(-d.x, d.y) * 0.7, 0.0).a);
		float o = smoothstep(0.15, 0.6, n) * (1.0 - c.a);
		c += vec4(outline_color.rgb, 1.0) * o * outline_color.a;
	}
	COLOR = c;
}
