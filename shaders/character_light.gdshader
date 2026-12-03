shader_type canvas_item;
// Characters in a room's lamp light: a warm tint, plus a 1-pixel warm rim on the upper body, on the
// side facing the nearest lamp (and optionally the top edge). Works on whole textures and on regions
// of a sheet: `region` is the current frame in UV space.

uniform vec4 tint = vec4(1.0, 0.88, 0.76, 1.0);
uniform float brightness = 1.0;
uniform vec4 rim_color = vec4(1.0, 0.7686, 0.4706, 0.45); // (255,196,120) at 45 %
uniform float rim_side = 0.0;  // in texture space: -1 left, 1 right, 0 none
uniform bool rim_top = false;
uniform float upper_until = 0.55;  // rim only above this fraction of the frame height
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
// Combat flashes (design v2, 5.2 and 6.3): 0 none, 1 white-out (Inky hurt, his own eye white fcf9f0),
// 2 inked (enemy hit: 0c0a14 silhouette + a 1 px b6dcf6 outline just outside it), 3 eyes only
// (i-frame flicker: only the eye white fcf9f0 shows). flash_amount < 1 is the "reduce flashes" tint.
uniform int flash_mode = 0;
uniform float flash_amount = 1.0;
const vec3 WHITE_OUT = vec3(0.98824, 0.97647, 0.94118);
const vec3 INK_FILL = vec3(0.04706, 0.03922, 0.07843);
const vec3 INK_EDGE = vec3(0.71373, 0.86275, 0.96471);

// TEXTURE is sampled only inside fragment(): passing it into a helper function makes the Forward+
// shader compiler report "custom_samplers.has(...tex_builtin)" (Godot 4.7.2).
bool in_region(vec2 uv) {
	return uv.x >= region.x && uv.y >= region.y && uv.x < region.x + region.z && uv.y < region.y + region.w;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (flash_mode == 3 && c.a > 0.5 && distance(c.rgb, WHITE_OUT) > 0.03) {
		c.a = 0.0;
	}
	if (flash_mode == 2 && c.a < 0.5) {
		bool near = false;
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 n0 = UV + vec2(px.x, 0.0);
		vec2 n1 = UV - vec2(px.x, 0.0);
		vec2 n2 = UV + vec2(0.0, px.y);
		vec2 n3 = UV - vec2(0.0, px.y);
		if (in_region(n0) && texture(TEXTURE, n0).a > 0.5) { near = true; }
		if (in_region(n1) && texture(TEXTURE, n1).a > 0.5) { near = true; }
		if (in_region(n2) && texture(TEXTURE, n2).a > 0.5) { near = true; }
		if (in_region(n3) && texture(TEXTURE, n3).a > 0.5) { near = true; }
		COLOR = near ? vec4(INK_EDGE, flash_amount > 0.99 ? 1.0 : 0.0) * vec4(1.0, 1.0, 1.0, COLOR.a) : vec4(0.0);
	} else {
	vec3 col = c.rgb * tint.rgb * brightness;
	if (c.a > 0.5 && (UV.y - region.y) / region.w < upper_until) {
		bool edge = false;
		if (rim_side != 0.0) {
			vec2 side_uv = UV + vec2(rim_side * TEXTURE_PIXEL_SIZE.x, 0.0);
			edge = !(in_region(side_uv) && texture(TEXTURE, side_uv).a > 0.5);
		}
		if (rim_top) {
			vec2 top_uv = UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y);
			if (!(in_region(top_uv) && texture(TEXTURE, top_uv).a > 0.5)) {
				edge = true;
			}
		}
		if (edge) {
			col = mix(col, rim_color.rgb, rim_color.a);
		}
	}
	if (flash_mode == 1) {
		col = mix(col, WHITE_OUT, flash_amount);
	} else if (flash_mode == 2) {
		col = mix(col, INK_FILL, flash_amount);
	}
	COLOR = vec4(col, c.a) * COLOR;
	}
}
