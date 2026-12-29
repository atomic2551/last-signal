shader_type spatial;
// Vertex-colored low-poly foliage with gentle wind sway (stronger toward the top).
render_mode cull_disabled, diffuse_lambert_wrap;

uniform float sway = 0.12;
uniform float sway_start = 1.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y - sway_start, 0.0);
	float t = TIME * 1.1 + wp.x * 0.05 + wp.z * 0.07;
	float gust = 0.6 + 0.4 * sin(TIME * 0.23 + wp.x * 0.01);
	VERTEX.x += sin(t) * sway * h * 0.12 * gust;
	VERTEX.z += cos(t * 0.83) * sway * h * 0.08 * gust;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
