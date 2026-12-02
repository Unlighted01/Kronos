shader_type canvas_item;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(0.20, 0.16, 0.11, tex.a);
}
