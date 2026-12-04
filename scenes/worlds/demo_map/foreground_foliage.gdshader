shader_type spatial;

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_sprite = false;
uniform sampler2D sprite_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 fade_anchor_offset;
uniform float fade_radius = 1.65;
uniform vec3 player_center = vec3(0.0, -100.0, 0.0);
uniform vec3 view_camera;

varying float foreground_fade;

void vertex() {
	foreground_fade = 0.0;
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (use_sprite) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(up, MAIN_CAM_INV_VIEW_MATRIX[2].xyz));
		vec3 forward = cross(right, up);
		mat4 billboard = mat4(
			vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(forward * length(MODEL_MATRIX[2].xyz), 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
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
	vec4 color = base_color;
	if (use_sprite) {
		color *= texture(sprite_texture, UV);
		if (color.a < 0.35) {
			discard;
		}
	}
	ALBEDO = color.rgb;
	ROUGHNESS = 0.95;

	// Matching screen samples keep adjacent surfaces fading together.
	float stipple = fract(dot(floor(FRAGCOORD.xy), vec2(0.75488, 0.56984)));
	if (stipple < foreground_fade) {
		discard;
	}
}
