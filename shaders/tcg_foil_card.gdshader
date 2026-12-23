shader_type canvas_item;

// Textura Normal Map de reflejos tipo TCG (normal mapcarta.png o normal map matecarta.png)
uniform sampler2D normal_map : filter_linear_mipmap, repeat_disable;

// Parámetros de reflejo (ajustados según inspector del usuario)
uniform bool is_rainbow = true; // True para cartas raras (arcoíris), False para comunes (brillo mate)
uniform bool is_back_face = false; // True para el reverso de la carta (brillo mate al 60% sin normal map frontal)
uniform float foil_intensity : hint_range(0.0, 2.0) = 0.158;
uniform float min_ambient_gain : hint_range(0.0, 0.5) = 0.0; // Ganancia mínima de fondo sutil
uniform float time_speed : hint_range(0.0, 3.0) = 0.551;
uniform float rotation_speed : hint_range(0.0, 3.0) = 0.566;
uniform vec2 tilt_offset = vec2(0.0, 0.0); // Desplazamiento reactivo al mouse/inclinación
uniform float beam_width : hint_range(0.05, 1.0) = 0.457;
uniform float rainbow_scale : hint_range(0.1, 6.0) = 0.5;

// Paleta de difracción espectral holográfica (arcoíris iridiscente TCG)
vec3 holographic_rainbow(float t) {
	return 0.5 + 0.5 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec4 base_color = texture(TEXTURE, UV);
	
	// Preservar la forma con esquinas redondeadas transparentes de la carta
	if (base_color.a < 0.01) {
		COLOR = vec4(0.0);
	} else {
		vec3 norm = vec3(0.0, 0.0, 1.0);
		float h_c = 0.5;
		
		// El reverso no usa el Normal Map frontal
		if (!is_back_face) {
			vec2 texel = vec2(1.0 / 558.0, 1.0 / 648.0) * 1.8;
			h_c = texture(normal_map, UV).r;
			float h_r = texture(normal_map, UV + vec2(texel.x, 0.0)).r;
			float h_l = texture(normal_map, UV - vec2(texel.x, 0.0)).r;
			float h_u = texture(normal_map, UV - vec2(0.0, texel.y)).r;
			float h_d = texture(normal_map, UV + vec2(0.0, texel.y)).r;
			norm = normalize(vec3((h_l - h_r) * 4.5, (h_u - h_d) * 4.5, 1.0));
		}
		
		// Tiempo y rotación del haz de luz
		float t = TIME * time_speed;
		float angle = t * rotation_speed + tilt_offset.x * 2.2;
		vec2 light_dir = vec2(cos(angle), sin(angle));
		vec2 perp_dir = vec2(-sin(angle), cos(angle));
		
		// Desplazamiento del reflejo (onda que cruza la carta periódicamente + inclinación)
		vec2 centered_uv = UV - vec2(0.5);
		float beam_pos = dot(centered_uv, light_dir);
		float sweep = sin(t * 1.4 + tilt_offset.y * 2.5) * 0.65;
		
		// Influencia del Normal Map en el desplazamiento y la rotación del reflejo
		float normal_disp = is_back_face ? 0.0 : (dot(norm.xy, light_dir) * 0.40 + (h_c - 0.5) * 0.30);
		float normal_rot = is_back_face ? 0.0 : (dot(norm.xy, perp_dir) * 0.35);
		
		// Coordenada final del reflejo deformada por las facetas geométricas
		float coord = beam_pos - sweep + normal_disp;
		float cross_coord = dot(centered_uv, perp_dir) + normal_rot;
		
		// Intensidad del haz de luz especular más definido y limpio
		float beam = smoothstep(beam_width, 0.0, abs(coord));
		beam = pow(beam, is_back_face ? 1.8 : 2.2);
		
		// Destello especular brillante cuando la faceta apunta a la luz
		vec3 light_vec = normalize(vec3(light_dir * 0.7 + norm.xy * 0.4, 0.7));
		vec3 view_vec = vec3(0.0, 0.0, 1.0);
		vec3 half_v = normalize(light_vec + view_vec);
		float spec = pow(max(dot(norm, half_v), 0.0), is_back_face ? 16.0 : 32.0);
		
		// Color holográfico arcoíris para raras, o brillo satinado/mate para comunes o reverso
		bool active_rainbow = is_rainbow && !is_back_face;
		vec3 rainbow = holographic_rainbow(coord * rainbow_scale + h_c * 2.0 + cross_coord * 0.8);
		vec3 shine_color = active_rainbow ? rainbow : vec3(0.88, 0.92, 0.98);
		
		// Iridiscencia sutil de fondo permanente (solo presente en raras)
		vec3 ambient_foil = active_rainbow
			? holographic_rainbow(dot(UV, vec2(1.2, 1.6)) * 1.8 + norm.y * 1.2 + t * 0.25) * min_ambient_gain
			: vec3(min_ambient_gain * 0.3);
		
		// Composición del efecto: reverso al 60% mate transparente
		float shine_mult = is_back_face ? 0.60 : (active_rainbow ? 1.1 : 0.75);
		vec3 foil_effect = shine_color * beam * shine_mult;
		foil_effect += vec3(1.0, 0.98, 0.90) * spec * (is_back_face ? 0.25 : (active_rainbow ? 0.75 : 0.45));
		if (!is_back_face) {
			foil_effect += ambient_foil;
		}
		
		// Mezcla con el sprite base de la carta
		float final_foil_intensity = is_back_face ? 0.60 : foil_intensity;
		vec3 final_rgb = base_color.rgb + foil_effect * final_foil_intensity * base_color.a;
		
		COLOR = vec4(final_rgb, base_color.a);
	}
}
