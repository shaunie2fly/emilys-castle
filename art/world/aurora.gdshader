shader_type canvas_item;

uniform float speed = 0.65;
uniform vec4 color_a : source_color = vec4(0.24, 0.96, 0.68, 0.34);
uniform vec4 color_b : source_color = vec4(0.32, 0.84, 1.0, 0.30);
uniform vec4 color_c : source_color = vec4(0.76, 0.48, 1.0, 0.24);

void fragment() {
	vec2 uv = floor(UV * vec2(240.0, 96.0)) / vec2(240.0, 96.0);
	float t = TIME * speed;
	float wave1 = sin(uv.x * 7.0 + t * 0.9) * 0.14 + cos(uv.x * 13.0 - t * 0.55) * 0.06;
	float wave2 = cos(uv.x * 5.2 - t * 0.7) * 0.12;

	float band1 = smoothstep(0.28, 0.02, abs(uv.y - (0.34 + wave1)));
	float band2 = smoothstep(0.24, 0.02, abs(uv.y - (0.56 + wave2)));
	float shimmer = 0.65 + 0.35 * sin(uv.x * 26.0 + t * 2.1 + uv.y * 8.0);

	vec4 col = mix(color_a, color_b, smoothstep(0.2, 0.8, uv.x));
	col = mix(col, color_c, band2 * 0.6);

	float alpha = (band1 * 0.85 + band2 * 0.55) * shimmer * smoothstep(0.0, 0.15, uv.y) * smoothstep(1.0, 0.78, uv.y);
	COLOR = vec4(col.rgb, clamp(alpha * col.a * 1.45, 0.0, 0.52));
}
