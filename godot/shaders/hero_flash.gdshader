// Éclair du coup reçu sur le héros cuit (player.gd) : tout le dessin du nœud vire vers flash_col.
shader_type canvas_item;

#include "res://shaders/trait_vivant.gdshaderinc"

uniform vec4 flash_col : source_color = vec4(1.0);
uniform float flash = 0.0;

void vertex() {
	tv_col = COLOR;
}

void fragment() {
	COLOR = texture(TEXTURE, trait_vivant_uv(UV, TEXTURE_PIXEL_SIZE)) * tv_col;
	COLOR.rgb = mix(COLOR.rgb, flash_col.rgb, flash);
}
