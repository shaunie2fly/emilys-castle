shader_type canvas_item;

uniform vec2 rect_size = vec2(76.0, 44.0);
uniform float wave_speed = 2.4;
uniform vec4 top_color : source_color = vec4(0.32, 0.80, 0.96, 0.78);
uniform vec4 mid_color : source_color = vec4(0.20, 0.58, 0.88, 0.88);
uniform vec4 deep_color : source_color = vec4(0.12, 0.35, 0.66, 0.94);
uniform vec4 foam_color : source_color = vec4(0.92, 0.99, 1.0, 0.96);

void fragment() {
	vec2 px = floor(UV * rect_size);
	float t = TIME * wave_speed;

	// Pixel-stepped dual-sine surface wave
	float wave = sin(px.x * 0.24 + t) * 1.15 + cos(px.x * 0.13 - t * 0.75) * 0.65;
	float surface_y = 2.5 + floor(wave + 0.5);

	if (px.y < surface_y) {
		discard;
	}

	float depth = (px.y - surface_y) / max(1.0, rect_size.y - surface_y);
	vec4 col = mix(top_color, mid_color, smoothstep(0.05, 0.45, depth));
	col = mix(col, deep_color, smoothstep(0.45, 0.95, depth));

	// Crisp 2px pixel-art surface foam ribbon + drifting sparkle flecks
	if (px.y <= surface_y + 1.5) {
		float foam_edge = sin(px.x * 0.45 - t * 1.8);
		if (px.y < surface_y + 0.8 || foam_edge > -0.35) {
			col = foam_color;
		}
		float spark = sin(px.x * 1.35 + floor(TIME * 6.0) * 2.7);
		if (spark > 0.92) {
			col = vec4(1.0, 1.0, 1.0, 1.0);
		}
	} else {
		// Dual-speed subtle horizontal shimmer ripples in shallow & mid water
		float sx1 = floor(px.x * 0.25 + t * 1.5 + floor(px.y * 0.22) * 3.1);
		float band1 = mod(px.y - surface_y, 7.0);
		float g1 = sin(sx1 * 2.1 + px.y * 1.7);

		float sx2 = floor(px.x * 0.18 - t * 1.1 + floor(px.y * 0.33) * 2.3);
		float band2 = mod(px.y - surface_y + 3.0, 9.0);
		float g2 = cos(sx2 * 1.9 + px.y * 1.3);

		if (depth < 0.65 && band1 < 1.5 && g1 > 0.78) {
			col = mix(col, foam_color, 0.62);
		} else if (depth < 0.78 && band2 < 1.3 && g2 > 0.82) {
			col = mix(col, top_color, 0.55);
		}
	}

	COLOR = col;
}
