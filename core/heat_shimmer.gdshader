shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// Мерцающее «жаркое марево» над пламенем: слегка ломает фон, как воздух над огнём.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength = 0.0035;
uniform float speed = 2.4;
uniform float fade_top = 0.55;

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME * speed;
	// восходящий шум: волны поднимаются вверх
	float n1 = sin(uv.y * 46.0 - t * 3.4 + sin(uv.x * 27.0 + t * 1.3) * 2.2);
	float n2 = sin(uv.y * 29.0 - t * 2.2 + uv.x * 15.0 + t);
	vec2 off = vec2(n1, n2) * strength;
	vec3 col = textureLod(screen_tex, uv + off, 0.0).rgb;

	// мягкая маска прямоугольника, марево тает к верху
	float mask = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x)
		* smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, fade_top, UV.y);

	ALBEDO = col;
	ALPHA = mask * 0.6;
}
