shader_type canvas_item;

// Parámetros de la viñeta temporal
uniform float inner_radius : hint_range(0.0, 1.0) = 0.45;
uniform float outer_radius : hint_range(0.5, 2.0) = 1.25;
uniform float vignette_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 10.0) = 2.4;
uniform float pulse_amount : hint_range(0.0, 0.2) = 0.035;

void fragment() {
	// Coordenadas normalizadas centradas (-1.0 a 1.0)
	vec2 uv = (UV - vec2(0.5)) * 2.0;
	
	// Ligera compensación de aspecto para pantalla panorámica (16:9)
	uv.x *= 1.15;
	
	float dist = length(uv);
	
	// Leve pulsación armónica
	float pulse = sin(TIME * pulse_speed) * pulse_amount;
	float current_inner = clamp(inner_radius + pulse, 0.05, outer_radius - 0.05);
	
	// Suavizado cuadrático hacia los bordes
	float vig = smoothstep(current_inner, outer_radius, dist);
	vig = vig * vig;
	
	COLOR.a *= clamp(vig * vignette_intensity, 0.0, 1.0);
}
