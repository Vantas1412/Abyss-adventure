shader_type canvas_item;

// Dimensiones de la carta central y margen del halo de resplandor
uniform vec2 card_size = vec2(190.0, 224.0);
uniform float corner_radius : hint_range(0.0, 40.0) = 4.0;
uniform float glow_margin : hint_range(4.0, 48.0) = 20.0;
uniform float glow_intensity : hint_range(0.2, 4.0) = 1.15;
uniform float glow_falloff : hint_range(0.5, 4.0) = 1.6;
uniform float pulse_speed : hint_range(0.0, 10.0) = 2.8;
uniform float pulse_amount : hint_range(0.0, 0.8) = 0.16;
uniform float rainbow_speed : hint_range(0.1, 5.0) = 1.2;

// Modo de resplandor: arcoíris para cartas raras o verde esmeralda para cartas comunes
uniform bool is_rainbow = true;
uniform vec4 glow_color : source_color = vec4(0.22, 0.88, 0.38, 1.0);

// Paleta espectral holográfica de 360 grados
vec3 get_rainbow(float t) {
	return 0.5 + 0.5 * cos(6.2831853 * (t + vec3(0.0, 0.333, 0.667)));
}

// Función SDF (Signed Distance Field) para un rectángulo con esquinas redondeadas
float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void fragment() {
	// Tamaño total del canvas del glow (carta + márgenes exteriores)
	vec2 total_size = card_size + vec2(glow_margin * 2.0);
	vec2 p = (UV - vec2(0.5)) * total_size;
	vec2 half_card = card_size * 0.5;
	
	// Distancia al contorno de la carta (d <= 0 es dentro de la carta, d > 0 es fuera)
	float d = sd_rounded_box(p, half_card, corner_radius);
	
	if (d > glow_margin) {
		COLOR = vec4(0.0);
	} else {
		// La zona debajo de la carta (d <= 0) es sólida y continua para no dejar huecos.
		// La zona exterior (d > 0) difumina suavemente hacia 0 en glow_margin.
		float norm_d = clamp(d / glow_margin, 0.0, 1.0);
		float alpha = pow(1.0 - norm_d, glow_falloff) * glow_intensity;
		
		// Pulsación armónica sutil
		float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
		alpha *= pulse;
		
		vec3 final_rgb;
		if (is_rainbow) {
			// Color arcoíris cromático continuo que gira alrededor de la silueta de la carta
			float angle = (atan(p.y, p.x) / 6.2831853) + 0.5;
			vec3 rainbow_col = get_rainbow(angle + TIME * rainbow_speed);
			// Borde interior ligeramente más cálido/brillante
			final_rgb = mix(rainbow_col, vec3(1.0), (1.0 - norm_d) * 0.35);
		} else {
			// Glow monocromático esmeralda limpio y nítido
			final_rgb = mix(glow_color.rgb, vec3(1.0), (1.0 - norm_d) * 0.25);
		}
		
		COLOR = vec4(final_rgb, clamp(alpha * glow_color.a, 0.0, 1.0));
	}
}
