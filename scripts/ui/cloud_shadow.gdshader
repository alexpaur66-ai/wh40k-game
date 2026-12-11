shader_type canvas_item;

// Shadows of clouds sliding over a town (decision 0026). Every picture standing on the
// town's ground (the ground itself, the walls, the keep and each building) is drawn with
// this, so the same soft shadows pass over all of them. Each pixel is traced back to the
// ground through the town camera (tools/town/scene.py: 24 m up, 12.5 degrees down, 30 mm
// lens, 1600 x 900 screen), and a tiling noise is laid there in metres and moved along x,
// so the shadows shrink and slow with distance as real ones would. Pixels on the sky or
// past the horizon take none.

uniform sampler2D noise : repeat_enable, filter_linear;
// The scene's top-left on the canvas, so the camera's centre falls in the right place.
uniform vec2 origin = vec2(0.0);
// How dark a shadow is at its heart, how wide a patch of noise is (metres), and how fast
// the clouds go (metres a second).
uniform float strength = 0.3;
uniform float scale = 70.0;
uniform float speed = 2.2;
// Shadows fade out beyond this distance (metres), into the haze.
uniform float reach = 260.0;
uniform vec4 shade : source_color = vec4(0.55, 0.6, 0.75, 1.0);

const float FOCAL = 1333.3333;
const float PITCH = 0.21816616;
const float CAM_Z = 24.0;

varying vec2 screen;

void vertex() {
	screen = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - origin;
}

void fragment() {
	vec4 c = COLOR;  // the picture times its modulate, as Godot hands it in
	float xc = (screen.x - 800.0) / FOCAL;
	float yc = (450.0 - screen.y) / FOCAL;
	float dz = yc * cos(PITCH) - sin(PITCH);
	float k = 0.0;
	if (dz < -0.002) {
		float t = CAM_Z / -dz;
		vec2 w = vec2(t * xc, t * (yc * sin(PITCH) + cos(PITCH)));
		vec2 uv = vec2(w.x + TIME * speed, w.y * 1.0 + TIME * speed * 0.35) / scale;
		float n = texture(noise, uv).r * 0.7 + texture(noise, uv * 2.3 + vec2(0.37, 0.11)).r * 0.3;
		k = smoothstep(0.48, 0.72, n) * strength * (1.0 - smoothstep(reach * 0.5, reach, t));
		// Fade in just under the horizon, where the plane runs away.
		k *= smoothstep(-0.002, -0.03, dz);
	}
	c.rgb *= mix(vec3(1.0), shade.rgb, k);
	COLOR = c;
}
