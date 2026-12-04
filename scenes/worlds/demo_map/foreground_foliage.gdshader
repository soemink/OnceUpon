shader_type spatial;

uniform vec4 base_color : source_color = vec4(1.0);
uniform vec3 fade_anchor_offset;
uniform float fade_radius = 1.65;
uniform vec3 player_center = vec3(0.0, -100.0, 0.0);
uniform vec3 view_camera;

varying float foreground_fade;

void vertex() {
	foreground_fade = 0.0;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 anchor = origin + (MODEL_MATRIX * vec4(fade_anchor_offset, 0.0)).xyz;
	bool main_view = distance(INV_VIEW_MATRIX[3].xyz, view_camera) < 0.03;
	if (main_view && distance(player_center, anchor) < 9.0) {
		vec3 player_view = (VIEW_MATRIX * vec4(player_center, 1.0)).xyz;
		vec3 anchor_view = (VIEW_MATRIX * vec4(anchor, 1.0)).xyz;
		if (anchor_view.z > player_view.z + 0.15 && anchor_view.z < -0.1) {
			vec2 anchor_at_player_depth = anchor_view.xy * (player_view.z / anchor_view.z);
			float gap = length(anchor_at_player_depth - player_view.xy);
			foreground_fade = 0.86 * (1.0 - smoothstep(fade_radius * 0.56, fade_radius, gap));
		}
	}
}

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.95;

	// Matching screen samples keep the canopy tiers and house surfaces fading together.
	float stipple = fract(dot(floor(FRAGCOORD.xy), vec2(0.75488, 0.56984)));
	if (stipple < foreground_fade) {
		discard;
	}
}
