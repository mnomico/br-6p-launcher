shader_type canvas_item;
// The picture behind the menu, darkened and reduced to a few colour levels with
// an ordered dither, for the low-colour look of the game's menu.

uniform float brightness = 0.4;
uniform float levels = 8.0;

const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float dither = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	vec3 rgb = floor(c.rgb * brightness * (levels - 1.0) + 0.5 + dither) / (levels - 1.0);
	COLOR = vec4(rgb, c.a);
}
