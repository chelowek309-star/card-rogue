shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_max = 1.6;
uniform float blur_start = 0.38;
uniform float aberration = 0.0012;
uniform float vignette_power = 0.38;
uniform float saturation = 1.05;
uniform float exposure = 1.0;
uniform float flicker = 1.0;
uniform float lid = 1.3;
uniform vec3 shadow_tint = vec3(0.90, 0.93, 1.12);
uniform vec3 light_tint = vec3(1.05, 1.005, 0.92);
// вайб: плёночное зерно, бочка объектива, халация, контраст
uniform float grain = 0.028;
uniform float distortion = 0.010;
uniform float contrast = 0.10;
uniform float halation = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 blur_aberration(vec2 uv, float lod, vec2 px, vec2 off) {
	vec2 o = px * (exp2(lod) - 1.0) * 0.75;
	vec3 c0 = textureLod(screen_tex, uv, lod).rgb;
	vec3 c = c0 * 0.4;
	c += textureLod(screen_tex, uv + vec2(o.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv - vec2(o.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv + vec2(0.0, o.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv - vec2(0.0, o.y), lod).rgb * 0.15;
	// Сдвиг R/B добавляем поверх уже сглаженного кадра (7 чтений вместо 15)
	c.r += textureLod(screen_tex, uv + off, lod).r - c0.r;
	c.b += textureLod(screen_tex, uv - off, lod).b - c0.b;
	return c;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 screen = 1.0 / px;
	float aspect = screen.x / screen.y;
	vec2 uv = SCREEN_UV;
	vec2 d = (uv - vec2(0.5)) * vec2(aspect, 1.0);
	float dist = length(d);

	// лёгкая бочкообразная дисторсия объектива
	uv += (uv - vec2(0.5)) * dist * dist * distortion;

	// размытие и цветовой сдвиг растут к краям, в чётком центре — 1 чтение текстуры
	float edge = smoothstep(blur_start, 0.9, dist);
	vec3 col;
	if (edge > 0.001) {
		float lod = edge * edge * blur_max;
		vec2 off = (uv - vec2(0.5)) * aberration * edge;
		col = blur_aberration(uv, lod, px, off);
	} else {
		col = textureLod(screen_tex, uv, 0.0).rgb;
	}

	// халация: тёплое свечение, переливающееся вокруг ярких мест (пламя, свечи на картах)
	if (halation > 0.001) {
		vec2 h = px * 3.5;
		vec3 glow = textureLod(screen_tex, uv + vec2(h.x, 0.0), 1.6).rgb
			+ textureLod(screen_tex, uv - vec2(h.x, 0.0), 1.6).rgb
			+ textureLod(screen_tex, uv + vec2(0.0, h.y), 1.6).rgb
			+ textureLod(screen_tex, uv - vec2(0.0, h.y), 1.6).rgb;
		glow *= 0.25;
		float g = max(max(glow.r, glow.g), glow.b);
		float gate = smoothstep(0.62, 1.15, g);
		col += glow * vec3(1.0, 0.72, 0.42) * gate * halation;
	}

	// S-кривая: глубже тени, ярче свет — «плёночный» контраст
	vec3 sc = col * col * (3.0 - 2.0 * col);
	col = mix(col, sc, contrast);
	// подъём теней с фиолетовым отливом: уютный рисованный мир, без чёрных дыр
	col = col * 0.965 + vec3(0.024, 0.021, 0.046);

	// мягкая цветокоррекция: тени чуть холоднее, свет чуть теплее
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation);
	col *= mix(shadow_tint, light_tint, smoothstep(0.0, 0.5, lum));
	col *= exposure * flicker;

	// виньетка
	float vig = smoothstep(0.35, 1.0, dist);
	col *= 1.0 - vignette_power * vig * vig;

	// веки (при старте)
	float a = abs(uv.y - 0.5) * 2.0;
	col *= 1.0 - smoothstep(lid - 0.15, lid, a);

	// анимированное плёночное зерно: сильнее в тенях, тише в свете
	float t = TIME;
	float n = hash(FRAGCOORD.xy + vec2(fract(t * 61.7) * 173.0, fract(t * 47.3) * 91.0)) - 0.5;
	float grain_amt = grain * (1.0 - 0.55 * smoothstep(0.12, 0.7, lum));
	col += n * grain_amt;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
