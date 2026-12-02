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

bool solid(sampler2D tex, vec2 uv) {
	if (uv.x < region.x || uv.y < region.y || uv.x >= region.x + region.z || uv.y >= region.y + region.w) {
		return false;
	}
	return texture(tex, uv).a > 0.5;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 col = c.rgb * tint.rgb * brightness;
	if (c.a > 0.5 && (UV.y - region.y) / region.w < upper_until) {
		bool edge = false;
		if (rim_side != 0.0) {
			edge = !solid(TEXTURE, UV + vec2(rim_side * TEXTURE_PIXEL_SIZE.x, 0.0));
		}
		if (rim_top && !solid(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y))) {
			edge = true;
		}
		if (edge) {
			col = mix(col, rim_color.rgb, rim_color.a);
		}
	}
	COLOR = vec4(col, c.a) * COLOR;
}
