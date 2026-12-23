shader_type canvas_item;

// Shader de estilo recorte de papel plano (Estilo Paper Mario / Sticker)
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 8.0, 0.5) = 2.0;
uniform bool enable_outline = true;
uniform float paper_crease_intensity : hint_range(0.0, 0.5) = 0.06;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	
	if (enable_outline && outline_width > 0.0) {
		vec2 size = TEXTURE_PIXEL_SIZE * outline_width;
		float alpha = col.a;
		
		// Muestreo circular para borde de pegatina uniforme
		alpha = max(alpha, texture(TEXTURE, UV + vec2(size.x, 0.0)).a);
		alpha = max(alpha, texture(TEXTURE, UV - vec2(size.x, 0.0)).a);
		alpha = max(alpha, texture(TEXTURE, UV + vec2(0.0, size.y)).a);
		alpha = max(alpha, texture(TEXTURE, UV - vec2(0.0, size.y)).a);
		alpha = max(alpha, texture(TEXTURE, UV + vec2(size.x, size.y) * 0.707).a);
		alpha = max(alpha, texture(TEXTURE, UV - vec2(size.x, size.y) * 0.707).a);
		alpha = max(alpha, texture(TEXTURE, UV + vec2(-size.x, size.y) * 0.707).a);
		alpha = max(alpha, texture(TEXTURE, UV + vec2(size.x, -size.y) * 0.707).a);
		
		if (col.a < 0.15 && alpha > 0.15) {
			col = outline_color;
			col.a = alpha;
		}
	}
	
	// Sutil gradiente vertical de iluminación estilo cartulina
	float paper_lit = 1.0 + (UV.y - 0.5) * paper_crease_intensity;
	col.rgb *= paper_lit;
	
	COLOR = col;
}
