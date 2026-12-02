// Trait vivant (graphismes, piste 9) : le léger tremblement d'un dessin fait à la main, sur le héros et
// les boss cuits. Au lieu de cuire trois variantes du trait (mémoire des atlas ×3), l'image est relue
// avec un petit décalage tiré d'un bruit doux, qui change de tirage quelques fois par seconde : le
// contour « bout » comme une suite de dessins, sans aucune image de plus.
//
// trait_vivant (global, moments.gd › _trait_vivant) : amplitude en texels (x, 0 = coupé) et numéro du
// tirage (y). Nul hors du jeu (titre, galeries, tests de dessin) et si les effets sont réduits.
//
// Usage : vertex() { tv_col = COLOR; }  puis  COLOR = texture(TEXTURE, trait_vivant_uv(UV, TEXTURE_PIXEL_SIZE)) * tv_col;
// (TEXTURE ne passe pas en argument d'une fonction : erreur « custom_samplers » du rendu Compatibility.)
global uniform vec2 trait_vivant;
varying vec4 tv_col;

vec2 tv_hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

vec2 trait_vivant_uv(vec2 uv, vec2 px) {
	if (trait_vivant.x <= 0.0) {
		return uv;
	}
	// Bruit doux sur une grille de 9 texels : les traits voisins bougent ensemble, comme un même geste.
	vec2 q = uv / px / 9.0 + trait_vivant.y * vec2(17.31, 31.73);
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	vec2 n = mix(mix(tv_hash(i), tv_hash(i + vec2(1.0, 0.0)), f.x),
		mix(tv_hash(i + vec2(0.0, 1.0)), tv_hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
	return uv + n * 2.0 * trait_vivant.x * px;
}
