shader_type canvas_item;

uniform float cycle_speed : hint_range(0.05, 1.0) = 0.22;
uniform float phase_offset : hint_range(0.0, 10.0) = 0.0;
uniform float max_contrast : hint_range(1.0, 4.0) = 2.4;
uniform float max_brightness : hint_range(1.0, 3.0) = 1.45;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	if (col.a < 0.01) {
		discard;
	}

	// Ciclo lento e intermitente (~4.5 segundos por ciclo total)
	float t = mod(TIME * cycle_speed + phase_offset, 1.0);

	// De 0.0 a 0.40 (40% del tiempo): estado normal en calma
	// De 0.40 a 1.0 (60% del tiempo): aumento gradual de contraste y regreso suave a la normalidad
	float surge = 0.0;
	if (t > 0.40) {
		float norm_t = (t - 0.40) / 0.60;
		surge = sin(norm_t * 3.14159265);
		surge = pow(surge, 1.5);
	}

	// Contraste dinámico: 1.0 (normal) -> max_contrast (pico) -> 1.0 (normal)
	float current_contrast = mix(1.0, max_contrast, surge);
	// Brillo dinámico en el pico de calor
	float current_brightness = mix(1.0, max_brightness, surge);

	// Aumento de contraste: oscurece corteza fría y enciende grietas de magma
	vec3 contrasted = (col.rgb - vec3(0.5)) * current_contrast + vec3(0.5);

	// Realce cálido en el pico de contraste
	vec3 heat_tint = mix(vec3(1.0), vec3(1.18, 1.02, 0.70), surge);

	vec3 final_rgb = clamp(contrasted * current_brightness * heat_tint, 0.0, 2.0);
	COLOR = vec4(final_rgb, col.a) * COLOR;
}
