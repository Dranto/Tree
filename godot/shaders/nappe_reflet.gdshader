// Reflet d'un gardien de surface dans l'eau de la nappe (scripts/etage_nappe_reflets.gd) : la silhouette
// cuite (alpha seul) teintée d'une couleur, qui ondule en bandes, s'efface vers la tête et ne se pose
// que sur l'eau (relief cuit de la marée, comme shaders/nappe_eau.gdshader).
shader_type canvas_item;

uniform vec4 tint : source_color;
uniform float wave = 0.0;
uniform float amount = 1.0;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec4 relief_rect;
uniform float water_h = 0.8;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = UV;
	float band = floor(uv.y / TEXTURE_PIXEL_SIZE.y / 6.0);
	uv.x += sin(wave + band * 0.9) * 3.0 * amount * TEXTURE_PIXEL_SIZE.x;
	float a = texture(TEXTURE, uv).a;
	// Cuit retourné : la tête (bas de la case) est la plus loin dans l'eau, elle s'efface.
	float cell_y = fract(UV.y);
	float fade = 1.0 - smoothstep(0.3, 1.0, cell_y);
	float lines = 0.75 + 0.25 * step(0.5, fract(band * 0.5));
	float h = texture(relief, (world - relief_rect.xy) / relief_rect.zw).r;
	float wet = smoothstep(0.0, 0.04, water_h - h);
	COLOR = vec4(tint.rgb, tint.a * a * fade * lines * wet * COLOR.a);
}
