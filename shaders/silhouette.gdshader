shader_type canvas_item;

// Convierte el sprite en una silueta de un solo color (muerte del jugador)
uniform vec4 fill_color : source_color = vec4(1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 col = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(col.rgb, fill_color.rgb, amount), col.a);
}
