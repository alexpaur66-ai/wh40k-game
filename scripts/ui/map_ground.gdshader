shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The world map's ground, baked once per map into chunk textures by MapGround (decision 0025).
// For each pixel it finds the hex it lies in and that hex's six neighbours, and mixes their
// terrain paintings: each hex keeps its own painting in the middle and melts into its
// neighbours across a ragged, noise-warped seam. Each hex wears one of the three variants of
// its terrain (stable per hex). Roads are laid as paved strips joining road hexes, and shell
// craters pock the open ground. Then a slow
// colour grade per region (MapGround's land texture: forges warm, sludge sick green, shrines and roads pale gold, the map's rim cold
// violet), big soft patches of light and shade, and brighter mid-tones.
// Relief (decision 0044): each land has a height (crags high, hills rounded, ruins a little
// raised, sludge sunk), rolled by noise and roughened on the high ground, and the ground is lit
// by the map's one sun (upper left, the sun of the standing things' shadows) from the slope of
// that height and the grain of the paintings, so the land reads in three dimensions.
// The alpha carries where the sludge lies as liquid (1 - pool), for MapLiquidLayer's flow; the
// ground layer draws the chunks opaque.

uniform sampler2D cells : filter_nearest;         // per hex: r = terrain index, g = variant (x255), b = a place stands there
uniform sampler2D land : filter_nearest;          // per hex: rgb = colour grade / 2, a = brightness / 2
uniform sampler2DArray paint : filter_linear_mipmap, repeat_enable;  // terrain * 3 + variant
uniform ivec2 dims = ivec2(1, 1);
uniform vec2 origin = vec2(0.0);                  // world position of the chunk's top-left corner
uniform vec2 span = vec2(512.0);                  // world size of the chunk
uniform float hex_size = 34.0;
uniform float tile_world = 230.0;                 // world pixels covered by one painting
uniform float band = 0.46;                        // width of the seam, in hex sizes
uniform float warp = 0.30;                        // how ragged the seams are, in hex sizes
uniform float seed = 0.0;
uniform float lift = 0.86;                        // gamma of the mid-tone lift (< 1 brightens)
uniform float road_width = 0.34;                  // half the width of a road, in hex sizes
uniform float crater_odds = 0.24;                 // share of open hexes with a shell crater
uniform float relief = 1.0;                       // how strongly the land's height is lit
uniform float relief_px = 26.0;                   // world pixels of height per unit of land height
uniform float bump = 1.0;                         // how strongly the paintings' grain is lit

const float ROAD = 1.0;                           // terrain index of the imperial road
const float SLUDGE = 5.0;                         // terrain index of the toxic sludge

const float SQRT3 = 1.7320508;
// Height of each land (plains, road, ruins, hills, crags, sludge).
const float HEIGHTS[6] = {0.0, 0.0, 0.3, 0.85, 1.35, -0.45};
const vec3 SUN = vec3(-0.5, -0.6, 0.62);
const vec2 DIRS[7] = {vec2(0.0, 0.0), vec2(1.0, 0.0), vec2(1.0, -1.0), vec2(0.0, -1.0), vec2(-1.0, 0.0), vec2(-1.0, 1.0), vec2(0.0, 1.0)};

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return s / 0.97;
}

vec2 axial_round(vec2 qr) {
	vec3 c = vec3(qr.x, qr.y, -qr.x - qr.y);
	vec3 r = round(c);
	vec3 d = abs(r - c);
	if (d.x > d.y && d.x > d.z) {
		r.x = -r.y - r.z;
	} else if (d.y > d.z) {
		r.y = -r.x - r.z;
	}
	return r.xy;
}

vec2 to_axial(vec2 p) {
	return vec2((SQRT3 / 3.0 * p.x - p.y / 3.0) / hex_size, (2.0 / 3.0 * p.y) / hex_size);
}

vec2 axial_center(vec2 a) {
	return vec2(hex_size * SQRT3 * (a.x + a.y * 0.5), hex_size * 1.5 * a.y);
}

// Offset ("odd-r") cell of an axial hex.
ivec2 raw_cell(vec2 a) {
	int r = int(a.y);
	int q = int(a.x);
	return ivec2(q + (r - (r & 1)) / 2, r);
}

// The same, kept on the map: hexes past the rim repeat the rim.
ivec2 cell_of(vec2 a) {
	return clamp(raw_cell(a), ivec2(0), dims - ivec2(1));
}

bool on_map(ivec2 c) {
	return c.x >= 0 && c.y >= 0 && c.x < dims.x && c.y < dims.y;
}

int terrain(ivec2 c) {
	return int(floor(texelFetch(cells, c, 0).r * 255.0 + 0.5));
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

void fragment() {
	vec2 p = origin + UV * span;
	// Warp the point before finding its hex, so the seams wander instead of running straight.
	vec2 n = vec2(fbm(p / 52.0 + seed), fbm(p / 52.0 + seed + vec2(31.7, 11.3))) - 0.5;
	vec2 w = p + n * 2.0 * warp * hex_size;
	vec2 a0 = axial_round(to_axial(w));
	float d[7];
	float dmin = 1e9;
	for (int i = 0; i < 7; i++) {
		d[i] = length(w - axial_center(a0 + DIRS[i])) / hex_size;
		dmin = min(dmin, d[i]);
	}
	vec3 col = vec3(0.0);
	float wsum = 0.0;
	float sludge = 0.0;
	vec4 grade = vec4(0.0);
	float gsum = 0.0;
	float hsum = 0.0;
	float hw_sum = 0.0;
	float rough = 0.0;
	vec2 uv = p / tile_world;
	float grain = vnoise(p / 9.0 + seed * 2.0);
	for (int i = 0; i < 7; i++) {
		ivec2 c = cell_of(a0 + DIRS[i]);
		vec4 cell = texelFetch(cells, c, 0);
		float t = floor(cell.r * 255.0 + 0.5);
		// A road hex is ash plain under its road; the road itself is laid below as a strip.
		if (t == ROAD) {
			t = 0.0;
		}
		float layer = t * 3.0 + floor(cell.g * 255.0 + 0.5);
		vec3 tx = textureLod(paint, vec3(uv, layer), 0.0).rgb;
		// Height blend: across a seam the brighter (higher) grains of a painting win, so two
		// lands meet in a crumbling line, not a smear.
		float h = dot(tx, vec3(0.3, 0.5, 0.2));
		float wt = 1.0 - smoothstep(0.0, band, d[i] - dmin);
		wt = wt * wt * (0.55 + h + 0.25 * grain);
		col += tx * wt;
		wsum += wt;
		if (t == SLUDGE) {
			sludge += wt;
		}
		// The land's height follows the same ragged seams, more softly.
		float hw = exp(-d[i] * d[i] / 0.42);
		int ti = int(floor(texelFetch(cells, c, 0).r * 255.0 + 0.5));
		hsum += hw * HEIGHTS[clamp(ti, 0, 5)];
		rough += hw * (ti == 3 || ti == 4 ? 1.0 : (ti == 2 ? 0.4 : 0.0));
		hw_sum += hw;
		// The colour grade follows the real point, smoothly over the hexes around it.
		float dg = length(p - axial_center(a0 + DIRS[i])) / hex_size;
		float gw = exp(-dg * dg / 0.55);
		grade += texelFetch(land, c, 0) * gw;
		gsum += gw;
	}
	col /= max(wsum, 1e-4);
	grade /= max(gsum, 1e-4);
	sludge /= max(wsum, 1e-4);
	hsum /= max(hw_sum, 1e-4);
	rough /= max(hw_sum, 1e-4);
	float liquid = 0.0;
	// Toxic sludge pools: deep, glossy, a sick bright scum on their rims and streaks of light
	// on the surface, well inside the sludge only.
	if (sludge > 0.05) {
		vec2 q = p / 46.0 + vec2(seed * 1.7, 3.1);
		float f = fbm(q);
		float e = 0.02;
		float fx = fbm(q + vec2(e, 0.0)) - f;
		float fy = fbm(q + vec2(0.0, e)) - f;
		float pool = smoothstep(0.445, 0.475, f + (sludge - 1.0) * 0.6);
		float rim = smoothstep(0.415, 0.445, f + (sludge - 1.0) * 0.6) * (1.0 - pool);
		vec3 nrm = normalize(vec3(-fx / e * 0.6, -fy / e * 0.6, 1.0));
		vec3 L = normalize(vec3(-0.5, -0.6, 0.62));
		vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
		float spec = pow(max(dot(nrm, H), 0.0), 60.0);
		vec3 deep = mix(vec3(0.015, 0.04, 0.01), vec3(0.07, 0.13, 0.025), vnoise(p / 14.0));
		vec3 surface = deep + vec3(0.75, 0.95, 0.35) * spec * 0.9;
		col = mix(col, surface, pool * 0.92);
		col = mix(col, vec3(0.7, 0.85, 0.25) * (0.8 + 0.4 * grain), rim * 0.7);
		liquid = pool;
	}
	// Roads: a paved strip from each road hex's centre to each road hex beside it (a small
	// square where a road hex stands alone), with worn, ragged edges and a dark shoulder.
	vec2 rp = p + n * 0.35 * hex_size;
	float road = 0.0;
	float near_road = 0.0;
	float rw = road_width * hex_size;
	vec2 ar = axial_round(to_axial(rp));
	for (int i = 0; i < 7; i++) {
		vec2 a = ar + DIRS[i];
		ivec2 c = raw_cell(a);
		if (!on_map(c) || float(terrain(c)) != ROAD) {
			continue;
		}
		vec2 ca = axial_center(a);
		bool joined = false;
		float d = 1e9;
		for (int j = 1; j < 7; j++) {
			vec2 b = a + DIRS[j];
			ivec2 cb = raw_cell(b);
			if (on_map(cb) && float(terrain(cb)) == ROAD) {
				joined = true;
				d = min(d, seg_dist(rp, ca, axial_center(b)));
			}
		}
		if (!joined) {
			d = length(rp - ca) * 0.8;
		}
		road = max(road, 1.0 - smoothstep(rw * 0.78, rw, d));
		near_road = max(near_road, 1.0 - smoothstep(rw, rw * 1.6, d));
	}
	// Shell craters pock the open ground: a scorched bowl, its far wall lit, its near wall in
	// shadow, a raised lip. Not on roads, sludge, crags or where a place stands.
	vec2 ap = axial_round(to_axial(p));
	for (int i = 0; i < 7; i++) {
		vec2 a = ap + DIRS[i];
		ivec2 c = raw_cell(a);
		if (!on_map(c)) {
			continue;
		}
		vec4 cell = texelFetch(cells, c, 0);
		float t = floor(cell.r * 255.0 + 0.5);
		if (cell.b > 0.5 || !(t == 0.0 || t == 3.0 || t == 2.0)) {
			continue;
		}
		float roll = hash21(a * 0.731 + seed * 0.13);
		if (roll > crater_odds) {
			continue;
		}
		vec2 cc = axial_center(a) + (vec2(hash21(a + 3.1), hash21(a + 7.7)) - 0.5) * 0.7 * hex_size;
		float R = mix(0.11, 0.30, pow(hash21(a + 11.3), 1.6)) * hex_size;
		vec2 d = (p - cc) / R;
		float r = length(d) * (1.0 + 0.16 * (vnoise(p / 5.0 + a * 3.7) - 0.5)) * (1.0 + 0.06 * sin(atan(d.y, d.x) * 3.0 + roll * 20.0));
		if (r > 1.9) {
			continue;
		}
		float rim = exp(-pow((r - 1.0) / 0.24, 2.0));
		float dh = (r < 1.0 ? 2.0 * r * 0.45 : 0.0) + 0.32 * rim * (-2.0 * (r - 1.0) / 0.0576);
		vec2 g = normalize(d + vec2(1e-4)) * dh;
		vec3 nrm = normalize(vec3(-g * 0.55, 1.0));
		vec3 L = normalize(vec3(-0.5, -0.6, 0.62));
		float lit = dot(nrm, L) / L.z;
		float fade = 1.0 - smoothstep(1.5, 1.9, r);
		col *= mix(1.0, clamp(lit, 0.5, 1.4), fade * 0.8);
		col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 1.0, r)) - 0.14 * (1.0 - smoothstep(0.9, 1.9, r)) * (0.6 + 0.8 * grain);
	}
	if (near_road > 0.0) {
		vec3 pave = textureLod(paint, vec3(uv * 1.15, ROAD * 3.0 + 1.0), 0.0).rgb;
		pave *= 0.92 + 0.16 * grain;
		col *= 1.0 - 0.28 * near_road * (1.0 - road);
		col = mix(col, pave, road * 0.94);
	}
	// Relief: the land's height, rolled by wide noise and roughened on the high ground, and the
	// grain of the paintings, lit by the sun from their slopes (screen-space slopes of the bake).
	float lum = dot(col, vec3(0.3, 0.5, 0.2));
	float height = hsum + (fbm(p / 150.0 + seed * 0.7) - 0.5) * 0.5 + rough * (fbm(p / 23.0 + seed * 1.3) - 0.5) * 0.5;
	float hpx = height * relief_px * relief + lum * 1.6 * bump;
	float texel = span.x / 1024.0;
	vec2 slope = vec2(dFdx(hpx), dFdy(hpx)) / texel;
	vec3 nrm = normalize(vec3(-slope, 1.0));
	vec3 L = normalize(SUN);
	float lit = dot(nrm, L) / L.z;
	col *= clamp(mix(1.0, lit, 0.6), 0.68, 1.28);
	// High ground a touch lighter, low ground a touch darker.
	col *= 1.0 + clamp(height, -0.6, 1.4) * 0.05;
	// The land's colour and light.
	col *= grade.rgb * 2.0;
	col *= grade.a * 2.0;
	// Big soft patches of light and shade, so a wide stretch of one land never shows its repeats.
	float m = fbm(p / 300.0 + seed * 3.1);
	col *= mix(0.80, 1.16, smoothstep(0.2, 0.8, m));
	// Brighter mid-tones and a touch more colour.
	col = pow(max(col, vec3(0.0)), vec3(lift)) * 1.04;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, 1.12);
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0 - liquid);
}
