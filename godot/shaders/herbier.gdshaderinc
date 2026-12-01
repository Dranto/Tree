// Lumière et papier du monde (vague A de l'étude graphique, 1/12). Appliqué au rendu des images cuites
// du monde (sol en carrés, décor, lieux, bords, petite vie), à la suite de l'étalonnage du cycle
// (shaders/cycle_tint.gdshaderinc) : les personnages, les effets et le HUD n'y passent pas, ils restent
// au-dessus (hiérarchie de lecture de la charte). Aucun calque plein écran en plus : quelques calculs
// par pixel dans des passes qui existent déjà.
// - lumière de la planche : chaude en haut à gauche de l'écran, plus sourde en bas à droite (elle
//   n'éclaircit rien : le fond reste sombre sous les personnages) ;
// - pigment : les verts très saturés (terre ravivée, feuillages) tirent vers une couleur de pigment
//   (moins vive, un peu plus jaune) au lieu d'un vert d'écran ;
// - marbrure du papier, ancrée au monde (elle ne glisse pas sur l'écran).
// Réglages : data/feel.json › papier, posés par scripts/moments.gd (zéro hors du jeu : rien ne change).
//
// herbier_view : centre de la vue (x, y, pixels du monde), demi-largeur et demi-hauteur visibles.
// herbier_light : x force de la lumière, y chaleur (z et w libres).
// Le pigment et la marbrure sont cuits dans les carrés du sol (herbier_bake), pas recalculés à chaque image.
global uniform vec4 herbier_view;
global uniform vec4 herbier_light;

float herbier_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(1 << 20));
	uint h = q.x * 1597334677u ^ q.y * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h & 1023u) / 1023.0;
}

// À l'affichage (chaque image, toutes les images cuites du monde) : la lumière seule, deux opérations.
vec3 herbier_rgb(vec3 c, vec2 world) {
	if (herbier_light.x == 0.0 && herbier_light.y == 0.0) {
		return c;
	}
	// Position sur l'écran (-1 à 1), puis distance à la lumière (0 en haut à gauche, 1 en bas à droite).
	vec2 s = (world - herbier_view.xy) / max(herbier_view.zw, vec2(1.0));
	float d = clamp(dot(s, vec2(0.6, 0.4)) * 0.5 + 0.5, 0.0, 1.0);
	// La lumière n'éclaircit jamais le sol (charte : le fond reste sombre sous les personnages) : le
	// côté opposé s'assourdit, le côté éclairé se réchauffe à luminosité égale.
	c *= 1.0 - herbier_light.x * d;
	c += herbier_light.y * max(0.0, 1.0 - d * 1.6) * vec3(0.028, 0.004, -0.03) * (c.r + c.g + c.b);
	return c;
}

// À la cuisson d'un carré de sol (ground.gdshader, une fois par carré) : pigment et marbrure du papier.
// « pp » : x grain (marbrure), y pigment (data/feel.json › papier, passés par ground.gd).
vec3 herbier_bake(vec3 c, vec2 world, vec2 pp) {
	if (pp == vec2(0.0)) {
		return c;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// Pigment : seulement les verts vifs (le vert passe nettement le rouge et le bleu).
	float mx = max(c.r, max(c.g, c.b));
	float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.001);
	float green = smoothstep(0.02, 0.10, c.g - max(c.r, c.b)) * smoothstep(0.30, 0.70, sat);
	vec3 pig = vec3(l) + (c - vec3(l)) * 0.6 + vec3(0.03, 0.014, 0.0);
	c = mix(c, max(pig, vec3(0.0)), pp.y * green);
	// Marbrure du papier : taches larges et douces (pas de grain fin au pixel : il ne se voit guère à
	// cette échelle et chaque capture de référence en pèserait le double).
	vec2 q = world * 0.012;
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float a = herbier_hash(q);
	float b = herbier_hash(q + vec2(1.0, 0.0));
	float e = herbier_hash(q + vec2(0.0, 1.0));
	float g = herbier_hash(q + vec2(1.0, 1.0));
	float mottle = mix(mix(a, b, f.x), mix(e, g, f.x), f.y) - 0.5;
	return c * (1.0 + pp.x * mottle * 1.6);
}
