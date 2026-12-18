shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	COLOR = texture(TEXTURE, UV);
}
