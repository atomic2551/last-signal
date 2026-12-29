shader_type spatial;
// Dark, cold sea with gentle low-poly swells and shoreline foam.
render_mode cull_back, depth_draw_always, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.02, 0.05, 0.07, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.06, 0.12, 0.13, 1.0);
uniform vec4 foam_color : source_color = vec4(0.55, 0.6, 0.6, 1.0);
uniform float wave_height = 0.35;
uniform float wave_speed = 0.6;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying vec3 world_pos;

float wave(vec2 p, float t) {
	return sin(p.x * 0.11 + t) * 0.5
		+ sin(p.y * 0.08 - t * 1.3) * 0.35
		+ sin((p.x + p.y) * 0.21 + t * 1.7) * 0.15;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	VERTEX.y += wave(world_pos.xz, t) * wave_height;
	// Finite-difference normal.
	float e = 0.5;
	float hx = wave(world_pos.xz + vec2(e, 0.0), t) - wave(world_pos.xz - vec2(e, 0.0), t);
	float hz = wave(world_pos.xz + vec2(0.0, e), t) - wave(world_pos.xz - vec2(0.0, e), t);
	NORMAL = normalize(vec3(-hx * wave_height, 2.0 * e, -hz * wave_height));
}

void fragment() {
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float scene_depth = -view.z;
	float water_depth = clamp(scene_depth - (-VERTEX.z), 0.0, 20.0);
	float shore = 1.0 - smoothstep(0.0, 1.6, water_depth);
	float foam_noise = sin(world_pos.x * 1.3 + TIME * 1.1) * sin(world_pos.z * 1.7 - TIME * 0.9);
	float foam = smoothstep(0.35, 0.9, shore + foam_noise * 0.25);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 6.0, water_depth));
	col = mix(col, foam_color.rgb, foam * 0.7);
	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = col * fresnel * 0.15;
	ALPHA = mix(0.9, 1.0, foam);
}
