shader_type canvas_item;
// The dark that falls over the battlefield in a great scene (decision 0036): it lies over the
// land and the figures but under the effects, so the power burns bright in it. Up to three
// pools of light (the caster, the target, a monster lord) stay lit, flattened like the ground.

uniform vec4 shade : source_color = vec4(0.02, 0.016, 0.03, 1.0);
uniform float amount = 0.0;
uniform vec2 size = vec2(1600.0, 900.0);
uniform vec3 spot_a = vec3(-9999.0, -9999.0, 1.0);   // x, y, radius (pixels of the stage)
uniform vec3 spot_b = vec3(-9999.0, -9999.0, 1.0);
uniform vec3 spot_c = vec3(-9999.0, -9999.0, 1.0);

float pool(vec2 p, vec3 s) {
	vec2 d = (p - s.xy) * vec2(1.0, 1.45);
	return 1.0 - smoothstep(s.z * 0.3, s.z, length(d));
}

void fragment() {
	vec2 p = UV * size;
	float lit = max(pool(p, spot_a), max(pool(p, spot_b), pool(p, spot_c)));
	// The edges of the field sink deeper than its middle.
	vec2 c = UV - 0.5;
	float edge = smoothstep(0.25, 0.75, length(c * vec2(1.0, 1.3)));
	float a = amount * (1.0 - 0.82 * lit) * (0.82 + 0.18 * edge);
	COLOR = vec4(shade.rgb, clamp(a, 0.0, 0.95));
}
