// L'eau de la nappe (étage III, scripts/etage_maree.gd) : une seule passe sur le sol marchable de
// l'étage. Le relief (0 → 1) est cuit une fois dans « relief » ; l'eau est à la hauteur water_h.
// - sous l'eau : lavis bleu-vert, plus sombre au fond, isobathes gravées à l'encre (le lit se lit
//   comme une carte d'herbier), reflets étirés, lueurs de la nappe, reflet du puits de lumière ;
// - au bord : un trait d'encre (la ligne d'eau) et un liseré d'écume clair juste dedans ;
// - à découvert sous la laisse de haute mer : vase mouillée et rides de sable (sol gravé) ;
// - au-dessus de la laisse (îlots, racines) : rien, le décor dessous reste tel quel ;
// - rides : gouttes, pas du héros et coups (uniforme « ripples »), cernes autour du héros.
shader_type canvas_item;
render_mode blend_mix;

#include "res://shaders/herbier.gdshaderinc"
#include "res://shaders/cycle_tint.gdshaderinc"

uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec4 relief_rect;
uniform float water_h = 0.1;
uniform float high_h = 0.8;
uniform float tide = 0.0;
uniform vec4 ripples[10];
uniform int ripple_count = 0;
uniform vec3 hero;
uniform vec2 shaft;
uniform vec4 c_deep : source_color;
uniform vec4 c_shallow : source_color;
uniform vec4 c_glint : source_color;
uniform vec4 c_ink : source_color;
uniform vec4 c_wet : source_color;
uniform vec4 c_glow : source_color;
uniform float reduced = 0.0;

varying vec2 vworld;

void vertex() {
	vworld = cycle_tint_world(VERTEX, MODEL_MATRIX);
}

// Trait d'environ w pixels d'écran sur la courbe où v = 0 ; fw : variation de v d'un pixel à l'autre
// (calculée une fois par pixel : les dérivées coûtent en rendu logiciel).
float iso(float v, float fw, float w) {
	float e = abs(v) / max(fw, 1e-5);
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 1.0, e);
}

void fragment() {
	vec2 w = vworld;
	float t = TIME * (reduced > 0.5 ? 0.4 : 1.0);
	float h = texture(relief, (w - relief_rect.xy) / relief_rect.zw).r;
	// Bord un peu tremblé, à la main (fixe : il ne bouge pas avec l'eau). Des sinus plutôt qu'un bruit :
	// la passe couvre l'écran, chaque calcul compte en rendu logiciel.
	h += (sin(w.x * 0.21 + sin(w.y * 0.13) * 2.0) + sin(w.y * 0.17 + w.x * 0.05)) * 0.0045;
	float d = water_h - h;
	float fh = fwidth(h);
	// Au sec au-dessus de la laisse (îlots, racines) : rien à dessiner.
	if (h > high_h + 0.06 && d < 0.0) {
		discard;
	}
	vec4 col = vec4(0.0);
	if (d > 0.0) {
		float deep = smoothstep(0.0, 0.42, d);
		vec3 c = mix(c_shallow.rgb, c_deep.rgb, deep);
		float a = mix(0.42, 0.86, deep);
		// Isobathes : le lit gravé sous l'eau, plus pâle au fond.
		float band = fract(h / 0.065);
		float lines = iso(band - 0.5, fh / 0.065, 1.0) * 0.32 * (1.0 - deep * 0.6) * smoothstep(0.0, 0.04, d);
		c = mix(c, c_ink.rgb, lines);
		// Reflets étirés qui glissent lentement.
		float s = sin(w.y * 0.5 + sin(w.x * 0.013 + t * 0.25) * 3.0 + sin(w.x * 0.031) * 1.5);
		float s2 = sin(w.x * 0.045 - t * 0.6 + sin(w.y * 0.09) * 2.0);
		float glint = smoothstep(0.86, 0.99, s) * smoothstep(0.1, 0.8, s2);
		c = mix(c, c_glint.rgb, glint * 0.38);
		// La lumière du puits sur l'eau.
		float sh = 1.0 - smoothstep(60.0, 520.0, length((w - shaft) * vec2(1.0, 1.35)));
		c = mix(c, c_glow.rgb, sh * (0.22 + 0.06 * sin(t * 1.6 + w.x * 0.02)));
		// Lueurs de la nappe : petits points qui s'allument et s'éteignent.
		vec2 cell = floor(w / 26.0);
		float rnd = herbier_hash(cell + vec2(311.0, 97.0));
		if (rnd > 0.965) {
			vec2 ctr = (cell + 0.25 + 0.5 * vec2(herbier_hash(cell + 7.0), herbier_hash(cell + 13.0))) * 26.0;
			float tw = 0.5 + 0.5 * sin(t * (0.8 + rnd * 2.0) + rnd * 40.0);
			float dot_k = 1.0 - smoothstep(1.2, 2.6, length(w - ctr));
			c = mix(c, c_glow.rgb, dot_k * tw * 0.85);
			a = max(a, dot_k * tw * 0.8);
		}
		// Rides : gouttes, pas, coups.
		float rip = 0.0;
		for (int i = 0; i < ripple_count; i++) {
			vec4 r = ripples[i];
			if (r.z > 2.2) {
				continue;
			}
			vec2 dv = (w - r.xy) * vec2(1.0, 1.3);
			float rad = 6.0 + r.z * (34.0 + 26.0 * r.w);
			if (dot(dv, dv) > (rad + 2.0) * (rad + 2.0)) {
				continue;
			}
			float dist = length(dv);
			float fade = (1.0 - r.z / 2.2) * r.w;
			rip += (1.0 - smoothstep(0.0, 1.6, abs(dist - rad))) * fade;
			rip += (1.0 - smoothstep(0.0, 1.2, abs(dist - rad * 0.62))) * fade * 0.5;
		}
		// Cernes autour du héros dans l'eau (deux anneaux qui respirent).
		if (hero.z > 0.5) {
			float hd = length((w - hero.xy) * vec2(1.0, 1.45));
			for (int k = 0; k < 2; k++) {
				float ph = fract(t * 0.55 + float(k) * 0.5);
				float rr = 18.0 + ph * 30.0;
				rip += (1.0 - smoothstep(0.0, 1.4, abs(hd - rr))) * (1.0 - ph) * 0.8;
			}
			// Le corps coupe l'eau : un peu d'ombre juste autour.
			c = mix(c, c_deep.rgb, (1.0 - smoothstep(10.0, 20.0, hd)) * 0.35);
		}
		c = mix(c, c_glint.rgb, clamp(rip, 0.0, 1.0) * 0.75);
		a = max(a, clamp(rip, 0.0, 1.0) * 0.7);
		// Écume : liseré clair juste dedans la ligne d'eau.
		float foam = iso(d - 0.022, fh, 1.6) * (0.6 + 0.4 * sin(w.x * 0.3 + w.y * 0.2 + t));
		c = mix(c, c_glint.rgb, foam * 0.6);
		col = vec4(c, a);
	} else if (h < high_h) {
		// Lit à découvert : vase mouillée (plus sombre près de l'eau), rides de sable gravées.
		float near = 1.0 - smoothstep(0.0, 0.16, -d);
		float wet = 0.22 + 0.3 * near;
		float rid = sin((w.x * 0.45 + w.y) / 6.0 + sin(w.x * 0.017) * 3.0 + sin(w.y * 0.021) * 3.0);
		float sand = iso(rid, fwidth(w.x) * 0.2, 1.0) * 0.22 * (1.0 - near * 0.5);
		vec3 c = mix(c_wet.rgb, c_ink.rgb, sand);
		col = vec4(c, max(wet, sand));
		// Flaques qui brillent dans les creux.
		float pool = 1.0 - smoothstep(0.0, 0.03, -d);
		col.rgb = mix(col.rgb, c_glint.rgb, pool * 0.12);
	}
	// La laisse de haute mer : un trait pointillé d'encre, à sec seulement.
	float mark = iso(h - high_h, fh, 1.2) * step(0.45, fract((w.x * 0.7 + w.y) / 16.0)) * step(d, 0.0);
	col = mix(col, vec4(c_ink.rgb, 0.55), mark * 0.6);
	// La ligne d'eau : trait d'encre.
	float edge = iso(d, fh, 2.0);
	col = mix(col, vec4(c_ink.rgb, 0.9), edge * step(h, high_h + 0.05) * 0.85);
	col.rgb = herbier_rgb(cycle_tint_core(col.rgb, w), w);
	COLOR = col;
}
