shader_type canvas_item;
render_mode unshaded;

const int MAX_RINGS = 8;
const float TUBE = 17.0;
uniform int ring_count = 0;
uniform vec2 board_size;
uniform vec4 rings[MAX_RINGS];
uniform vec4 enamel[MAX_RINGS] : source_color;
uniform float frozen[MAX_RINGS];
uniform vec4 gaps[16];
uniform vec4 overlap_order[28];

// Find the nearest point on the solid centerline. Each cap starts inside the
// solid arc so its rounded tip stops at the edge of the original gap.
vec2 from_centerline(int index, vec2 point, float distance_to_center) {
	vec4 ring = rings[index];
	vec2 direction = point / max(distance_to_center, 0.001);
	for (int slot = 0; slot < 2; slot++) {
		if (float(slot) >= ring.w) { break; }
		vec4 gap = gaps[index * 2 + slot];
		if (dot(direction, gap.xy) > gap.z) {
			vec2 tangent = vec2(-gap.y, gap.x);
			float side = dot(direction, tangent) >= 0.0 ? 1.0 : -1.0;
			vec2 cap = gap.xy * gap.z + tangent * gap.w * side;
			return point - cap * ring.z;
		}
	}
	return direction * (distance_to_center - ring.z);
}

vec3 paint(vec3 color, vec2 offset) {
	vec2 surface = offset / TUBE;
	vec3 normal = vec3(surface, sqrt(max(0.0, 1.0 - dot(surface, surface))));
	vec3 light = vec3(-0.42, -0.48, 0.77);
	float diffuse = max(0.0, dot(normal, light));
	float gloss = pow(max(0.0, dot(normal, vec3(-0.224, -0.256, 0.94))), 19.0);
	float rim = smoothstep(0.80, 1.0, length(surface));
	vec3 metal = color * (0.39 + 0.56 * diffuse) + mix(vec3(0.95, 0.89, 0.80), color, 0.25) * gloss * 0.34;
	return mix(metal, color * 0.19 + vec3(0.025, 0.016, 0.023), rim * 0.86);
}

vec4 pair_plane(int first, int second) {
	int pair = first * (2 * MAX_RINGS - first - 1) / 2 + second - first - 1;
	return overlap_order[pair];
}

void fragment() {
	vec2 point = UV * board_size;
	vec4 layers[MAX_RINGS];
	int depths[MAX_RINGS];
	float contact[MAX_RINGS];
	float shade[MAX_RINGS];
	float shadow = 0.0;
	int hits = 0;
	int single = 0;
	int nearest = -1;
	int next_nearest = -1;
	float nearest_distance = TUBE + 7.0;
	float next_distance = TUBE + 7.0;
	for (int index = 0; index < MAX_RINGS; index++) {
		layers[index] = vec4(0.0);
		depths[index] = 0;
		contact[index] = 0.0;
		shade[index] = 1.0;
		if (index >= ring_count) { continue; }
		vec2 local = point - rings[index].xy;
		float distance_to_center = length(local);
		float axis_distance = abs(distance_to_center - rings[index].z);
		if (axis_distance < TUBE + 7.0) {
			vec2 offset = from_centerline(index, local, distance_to_center);
			float edge = length(offset) - TUBE;
			contact[index] = (1.0 - smoothstep(0.0, 7.0, edge)) * 0.27 * enamel[index].a;
			float alpha = (1.0 - smoothstep(-0.65, 0.85, edge)) * enamel[index].a;
			if (alpha > 0.0) {
				vec3 metal = paint(enamel[index].rgb, offset);
				if (frozen[index] > 0.5) {
					// Frost is shaded on the same woven surface, including rounded gap tips.
					float rim = smoothstep(6.0, TUBE, length(offset));
					float facets = 0.5 + 0.5 * sin(dot(local, vec2(0.21, -0.34)));
					float sheen = pow(max(0.0, 1.0 - abs(dot(offset, vec2(0.5, 0.75)) + 5.0) / 8.0), 3.0);
					vec3 frost = mix(vec3(0.47, 0.72, 0.88), vec3(0.94, 0.99, 1.0), rim * 0.5 + sheen * 0.45);
					metal = mix(metal, frost, 0.55 + 0.20 * facets) + vec3(0.11, 0.14, 0.16) * sheen;
				}
				layers[index] = vec4(metal, alpha);
				hits++;
				single = index;
				if (axis_distance < nearest_distance) {
					next_distance = nearest_distance;
					next_nearest = nearest;
					nearest_distance = axis_distance;
					nearest = index;
				} else if (axis_distance < next_distance) {
					next_distance = axis_distance;
					next_nearest = index;
				}
			}
		}
		vec2 shadow_point = local - vec2(3.0, 8.0);
		float shadow_distance = length(shadow_point);
		if (abs(shadow_distance - rings[index].z) < TUBE + 12.0) {
			float blurred_edge = length(from_centerline(index, shadow_point, shadow_distance)) - TUBE;
			shadow += (1.0 - smoothstep(-7.0, 12.0, blurred_edge)) * 0.45 * enamel[index].a;
		}
	}

	// Woven planes split disjoint lenses. A one-way release assigns the
	// same pair order everywhere that the two tubes meet.
	if (hits > 0) {
		for (int first = 0; first < MAX_RINGS - 1; first++) {
			if (contact[first] <= 0.0) { continue; }
			for (int second = first + 1; second < MAX_RINGS; second++) {
				if (contact[second] <= 0.0) { continue; }
				bool a = layers[first].a > 0.0;
				bool b = layers[second].a > 0.0;
				if (!a && !b) { continue; }
				vec4 order = pair_plane(first, second);
				float side = dot(order.xy, point) + order.z;
				bool first_over = side >= 0.0;
				if (a && b) {
					depths[first_over ? first : second]++;
				}
				int under = first_over ? second : first;
				int over = first_over ? first : second;
				// Contact shadows can extend beyond a tube's coverage. Fade at
				// the split so the penumbra also stays continuous.
				float fade = order.x == 0.0 && order.y == 0.0 ? 1.0 : smoothstep(0.0, 3.0, abs(side));
				shade[under] *= 1.0 - contact[over] * fade;
			}
		}
	}

	vec4 composed = vec4(vec3(0.04, 0.027, 0.055) * min(shadow, 0.64), min(shadow, 0.64));
	if (hits == 1) {
		vec4 layer = layers[single];
		composed = vec4(layer.rgb * shade[single] * layer.a, layer.a) + composed * (1.0 - layer.a);
	} else if (hits > 1) {
		int under = -1;
		int over = -1;
		if (hits > 2) {
			// Lock overrides can form a cycle where three tubes meet. If the
			// depth counts disagree at that junction, preserve the order of
			// the pair whose centerlines are nearest to this pixel.
			int first = min(nearest, next_nearest);
			int second = max(nearest, next_nearest);
			vec4 order = pair_plane(first, second);
			bool first_over = dot(order.xy, point) + order.z >= 0.0;
			int above = first_over ? first : second;
			int below = first_over ? second : first;
			if (depths[above] < depths[below] || (depths[above] == depths[below] && above < below)) {
				under = below;
				over = above;
			}
		}
		for (int depth = 0; depth < MAX_RINGS; depth++) {
			if (depth >= hits) { break; }
			for (int index = 0; index < MAX_RINGS; index++) {
				if (index >= ring_count) { break; }
				if (layers[index].a > 0.0 && depths[index] == depth) {
					int slot = index == under ? over : (index == over ? under : index);
					vec4 layer = layers[slot];
					composed = vec4(layer.rgb * shade[slot] * layer.a, layer.a) + composed * (1.0 - layer.a);
				}
			}
		}
	}
	COLOR = vec4(composed.rgb / max(composed.a, 0.0001), composed.a);
}
