shader_type spatial;

uniform sampler2D grass_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D dirt_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shoulder_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D corner_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D forest_layout : filter_linear, repeat_disable;
uniform vec2 layout_origin;
uniform vec2 layout_size = vec2(76.0, 52.0);

varying vec2 ground_position;

vec2 mirrored_uv(vec2 uv) {
	return 1.0 - abs(mod(uv, 2.0) - 1.0);
}

void vertex() {
	ground_position = VERTEX.xz;
}

void fragment() {
	vec2 layout_uv = (ground_position - layout_origin) / layout_size;
	vec3 layout_masks = texture(forest_layout, layout_uv).rgb;
	vec2 pattern_uv = mirrored_uv(ground_position / 6.5);
	vec3 grass = texture(grass_texture, pattern_uv).rgb;
	vec3 dirt = texture(dirt_texture, mirrored_uv(ground_position / 5.5)).rgb;
	float edge = 1.0 - layout_masks.r;
	vec2 edge_uv = vec2(pattern_uv.x, edge);
	vec3 shoulder = texture(shoulder_texture, edge_uv).rgb;
	vec2 corner_uv = vec2(clamp(edge * 0.68 + pattern_uv.x * 0.32, 0.0, 1.0), edge);
	vec3 corner = texture(corner_texture, corner_uv).rgb;
	shoulder = mix(shoulder, corner, layout_masks.b);
	vec3 trail = mix(dirt, shoulder, smoothstep(0.08, 0.72, edge));

	float grass_tone = dot(grass, vec3(0.2126, 0.7152, 0.0722));
	vec3 olive = mix(grass, grass_tone * vec3(1.12, 1.10, 0.53), 0.67);
	vec3 turf = mix(olive * vec3(0.86, 0.88, 0.79), olive * vec3(0.40, 0.57, 0.46), layout_masks.g);
	float trail_tone = dot(trail, vec3(0.2126, 0.7152, 0.0722));
	trail = mix(trail, trail_tone * vec3(1.05, 0.84, 0.52), 0.58);
	float clearing_light = 1.0 - smoothstep(1.0, 10.0, distance(ground_position, vec2(-7.8, -10.1)));
	turf *= mix(vec3(0.90, 0.96, 1.0), vec3(1.17, 1.10, 0.87), clearing_light);
	ALBEDO = mix(trail, turf, smoothstep(0.54, 0.98, edge));
	ROUGHNESS = 1.0;
}
