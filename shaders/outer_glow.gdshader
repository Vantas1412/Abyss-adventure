shader_type canvas_item;

// Parámetros de color y dimensiones del resplandor exterior
uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.2, 1.0);
uniform float glow_radius : hint_range(0.0, 40.0) = 10.0;
uniform float glow_intensity : hint_range(0.0, 6.0) = 2.2;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.5;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.25;

// Modo arcoíris dinámico (holográfico)
uniform bool is_rainbow = false;
uniform float rainbow_speed : hint_range(0.0, 5.0) = 1.5;

// Expansión de vértices para que el halo nunca se corte en los bordes del sprite
uniform float expand_pixels : hint_range(0.0, 48.0) = 14.0;

// Iluminación / tinte sutil opcional sobre el interior del sprite
uniform float inner_illumination : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

// Direcciones normalizadas precalculadas (elimina 48 cálculos de cos/sin por píxel en GPU móvil)
const vec2 SAMPLE_DIRS[8] = vec2[](
	vec2(1.0, 0.0),
	vec2(-1.0, 0.0),
	vec2(0.0, 1.0),
	vec2(0.0, -1.0),
	vec2(0.70710678, 0.70710678),
	vec2(-0.70710678, 0.70710678),
	vec2(0.70710678, -0.70710678),
	vec2(-0.70710678, -0.70710678)
);

// Paleta arcoíris continua (fórmula coseno espectral)
vec3 get_rainbow(float t) {
	return 0.5 + 0.5 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
}

void vertex() {
	// Capturar el modulate real del CanvasItem antes de que se multiplique por la textura
	v_modulate = COLOR;
	if (expand_pixels > 0.0) {
		vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
		vec2 scale_factor = (tex_size + expand_pixels * 2.0) / tex_size;
		VERTEX += (UV - vec2(0.5)) * expand_pixels * 2.0;
		UV = (UV - vec2(0.5)) * scale_factor + vec2(0.5);
	}
}

void fragment() {
	bool inside_orig = (UV.x >= 0.005 && UV.x <= 0.995 && UV.y >= 0.005 && UV.y <= 0.995);
	vec4 tex = inside_orig ? texture(TEXTURE, UV) : vec4(0.0);
	vec4 src = tex * v_modulate;
	
	if (inner_illumination > 0.0) {
		src.rgb = mix(src.rgb, glow_color.rgb, inner_illumination * 0.25);
	}
	
	// Si el píxel es opaco dentro del sprite, renderizar el sprite con sus colores originales sin oscurecer
	if (src.a >= 0.95) {
		COLOR = src;
	} else {
		// Radio pulsante dinámico
		float rad = glow_radius * (1.0 + sin(TIME * pulse_speed) * pulse_amount);
		vec2 ps = TEXTURE_PIXEL_SIZE;
		
		// Muestreo multi-tap optimizado (16 muestras directas en lugar de 48 bucles trigonométricos)
		float max_alpha = 0.0;
		for (int i = 0; i < 8; i++) {
			vec2 dir = SAMPLE_DIRS[i] * ps;
			
			// Muestra a media distancia
			vec2 uv_mid = UV + dir * (rad * 0.55);
			if (uv_mid.x >= 0.015 && uv_mid.x <= 0.985 && uv_mid.y >= 0.015 && uv_mid.y <= 0.985) {
				float raw_a = textureLod(TEXTURE, uv_mid, 0.0).a;
				if (raw_a > 0.08) {
					max_alpha = max(max_alpha, raw_a * 0.85);
				}
			}
			
			// Muestra a distancia completa
			vec2 uv_outer = UV + dir * rad;
			if (uv_outer.x >= 0.015 && uv_outer.x <= 0.985 && uv_outer.y >= 0.015 && uv_outer.y <= 0.985) {
				float raw_a = textureLod(TEXTURE, uv_outer, 0.0).a;
				if (raw_a > 0.08) {
					max_alpha = max(max_alpha, raw_a * 0.50);
				}
			}
		}
		
		// Determinar color del resplandor: arcoíris animado o color específico
		vec4 current_glow_color = glow_color;
		if (is_rainbow) {
			vec2 centered = UV - vec2(0.5);
			float angle_norm = (atan(centered.y, centered.x) / 6.2831853) + 0.5;
			vec3 rgb = get_rainbow(angle_norm + TIME * rainbow_speed);
			current_glow_color = vec4(rgb, 1.0);
		}
		
		// Atenuación suave en los bordes del quad para garantizar que nunca se dibuje una caja cuadrada
		float edge_fade_x = smoothstep(-0.06, 0.04, UV.x) * smoothstep(1.06, 0.96, UV.x);
		float edge_fade_y = smoothstep(-0.06, 0.04, UV.y) * smoothstep(1.06, 0.96, UV.y);
		float edge_fade = edge_fade_x * edge_fade_y;
		
		// Intensidad y atenuación suave del halo
		float glow_a = clamp(max_alpha * glow_intensity * (1.0 - src.a), 0.0, 1.0) * current_glow_color.a * edge_fade;
		vec4 glow = vec4(current_glow_color.rgb, glow_a);
		
		// Mezcla suave con el sprite
		COLOR = mix(glow, src, src.a);
	}
}
