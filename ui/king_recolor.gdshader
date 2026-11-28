shader_type canvas_item;

uniform vec4 cape_tint : source_color;
uniform vec4 crown_tint : source_color;
uniform bool fur_enabled = false;
uniform sampler2D fur_ramp : source_color, filter_linear, repeat_disable;
uniform vec2 white_threshold = vec2(0.85, 0.10);
uniform vec4 inner_ears = vec4(0.36, 0.16, 0.59, 0.11);
uniform float crown_bottom = 0.19;
uniform vec4 raised_pads = vec4(-1.0);
varying vec4 sprite_modulate;

void vertex() {
	sprite_modulate = COLOR;
}

vec3 rgb_to_hsv(vec3 rgb) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(rgb.bg, k.wz), vec4(rgb.gb, k.xy), step(rgb.b, rgb.g));
	vec4 q = mix(vec4(p.xyw, rgb.r), vec4(rgb.r, p.yzx), step(p.x, rgb.r));
	float chroma = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * chroma + 0.00001)), chroma / (q.x + 0.00001), q.x);
}

vec3 hsv_to_rgb(vec3 hsv) {
	vec3 wheel = clamp(abs(fract(hsv.x + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return hsv.z * mix(vec3(1.0), wheel, hsv.y);
}

vec3 tinted(vec3 source, vec3 target, float reference_value) {
	vec3 dst = rgb_to_hsv(target);
	float value = clamp(source.z + (dst.z - reference_value) * 4.0 * source.z * (1.0 - source.z), 0.0, 1.0);
	float saturation = dst.y * mix(0.75, 1.12, source.y) * (1.0 - 0.48 * smoothstep(0.76, 1.0, source.z));
	return hsv_to_rgb(vec3(dst.x, saturation, value));
}

float pad_mask(vec2 uv, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(0.84, 1.18, length((uv - center) / radius));
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	vec3 hsv = rgb_to_hsv(texel.rgb);

	// The muzzle sits between the crown and the medallion on every sprite.
	// Gold is masked only inside their bands to preserve the copper irises.
	float gold_area = max(1.0 - step(crown_bottom, UV.y),
		step(0.38, UV.y) * (1.0 - step(0.56, UV.y)) * step(0.39, UV.x) * (1.0 - step(0.73, UV.x)));
	float gold = smoothstep(0.045, 0.076, hsv.x) * (1.0 - smoothstep(0.151, 0.18, hsv.x))
		* smoothstep(0.20, 0.37, hsv.y) * gold_area;

	// Restrict red to the cape around and below the face. Low-chroma ermine stays white.
	float cloth_area = max(step(0.37, UV.y), step(0.17, abs(UV.x - 0.52)) * step(0.25, UV.y));
	float red = (1.0 - smoothstep(0.057, 0.094, min(hsv.x, 1.0 - hsv.x)))
		* smoothstep(0.27, 0.48, hsv.y) * cloth_area;

	float pads = max(pad_mask(UV, vec2(0.586, 0.797), vec2(0.045, 0.048)),
		pad_mask(UV, vec2(0.843, 0.751), vec2(0.062, 0.044)));
	pads = max(pads, pad_mask(UV, raised_pads.xy, vec2(0.041, 0.044)));
	pads = max(pads, pad_mask(UV, raised_pads.zw, vec2(0.047, 0.045)));
	float ears = max(pad_mask(UV, inner_ears.xy, vec2(0.048, 0.064)),
		pad_mask(UV, inner_ears.zw, vec2(0.048, 0.064)));
	float flesh = smoothstep(0.48, 0.56, hsv.x) * (1.0 - smoothstep(0.88, 0.96, hsv.x))
		* smoothstep(0.085, 0.14, hsv.y) * (1.0 - smoothstep(0.52, 0.72, hsv.y));
	float blue = smoothstep(0.55, 0.611, hsv.x) * (1.0 - smoothstep(0.671, 0.701, hsv.x))
		* smoothstep(0.09, 0.14, hsv.y) * (1.0 - smoothstep(0.46, 0.64, hsv.y));
	float fur = max(blue, flesh * max(pads, ears));
	bool white = hsv.z > white_threshold.x && hsv.y < white_threshold.y;
	bool iris = UV.y > 0.175 && UV.y < 0.315 && UV.x > 0.36 && UV.x < 0.70
		&& (hsv.x < 0.17 || hsv.z < 0.14);

	vec3 rgb = mix(texel.rgb, tinted(hsv, cape_tint.rgb, 0.60), red * cape_tint.a);
	rgb = mix(rgb, tinted(hsv, crown_tint.rgb, 0.86), gold * crown_tint.a);
	if (fur_enabled && !white && !iris && fur > 0.0) {
		float luminance = dot(texel.rgb, vec3(0.2126, 0.7152, 0.0722));
		rgb = mix(rgb, texture(fur_ramp, vec2(luminance, 0.5)).rgb, fur);
	}
	if (white || iris) {
		rgb = texel.rgb;
	}
	COLOR = vec4(rgb, texel.a) * sprite_modulate;
}
