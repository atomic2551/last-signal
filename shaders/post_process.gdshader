shader_type canvas_item;
// Cinematic finish: cold color grade, vignette, film grain and slight lens fringing.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.35;
uniform float grain = 0.045;
uniform float aberration = 0.0015;
uniform float desaturate = 0.12;
uniform vec3 tint = vec3(0.94, 1.0, 1.02);
uniform float distortion = 0.0; // radio interference pulses

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	if (distortion > 0.0) {
		float band = step(0.97, hash(vec2(floor(uv.y * 90.0), floor(TIME * 30.0))));
		uv.x += band * distortion * 0.03;
	}
	vec2 off = c * aberration * (1.0 + r2 * 4.0);
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), desaturate) * tint;
	col *= 1.0 - smoothstep(0.15, 0.85, r2 * 2.2) * vignette;
	col += (hash(uv * 1000.0 + fract(TIME)) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
