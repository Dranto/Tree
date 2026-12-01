// Bord du ravivé en lavis (vague A de l'étude graphique, 1/12), partagé par le sol (ground.gdshader)
// et ses éléments (ground_layer.gdshader) : la carte de vie est lue un peu à côté, d'un décalage qui
// varie lentement dans le monde. Une vague de vie ronde devient une tache aux lobes doux qui suit le
// terrain ; le sol et ses fleurs voient le même bord. La vie du jeu (ground.life_at) n'est pas
// déplacée : l'écart au bord dessiné reste sous lavis_amp px du monde.
// Le bruit vient de la texture du sol (canaux r et a, lus à une autre échelle que les plaques).
const float lavis_amp = 34.0;
const float lavis_scale = 0.6;
// Pigment accumulé derrière le front (part d'assombrissement au plus).
const float lavis_rim = 0.24;

vec2 lavis_uv(sampler2D nz, float period, vec2 uv, vec2 size) {
	vec2 w = uv * size;
	vec2 n = textureLod(nz, w / (period * lavis_scale) + vec2(0.13, 0.71), 0.0).ra - 0.5;
	return uv + n * (2.0 * lavis_amp) / size;
}
