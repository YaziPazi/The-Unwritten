shader_type canvas_item;
// Pause veil: multiply the game by 0.30 (0.25 in the outer band), then add (3,2,10).
// The band is 24 px of the 320x240 menu, shown at 2x on the 640x480 canvas.
// `amount` fades it in and out (0 = plain game, 1 = full veil).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

const vec2 CANVAS = vec2(640.0, 480.0);
const float BAND = 48.0;

void fragment() {
	vec3 game = texture(screen_tex, SCREEN_UV).rgb;
	vec2 px = floor(SCREEN_UV * CANVAS);
	bool outer = px.x < BAND || px.y < BAND || px.x >= CANVAS.x - BAND || px.y >= CANVAS.y - BAND;
	vec3 veiled = game * (outer ? 0.25 : 0.30) + vec3(3.0, 2.0, 10.0) / 255.0;
	COLOR = vec4(mix(game, veiled, amount), 1.0);
}
