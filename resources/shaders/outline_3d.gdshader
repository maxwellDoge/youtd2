shader_type spatial;
// Inverted hull outline. Used as material_overlay on unit
// models to draw selection/hover outline.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 line_color : source_color = vec4(1.0);
uniform float line_thickness = 0.05;

void vertex() {
	VERTEX += normalize(NORMAL) * line_thickness;
}

void fragment() {
	ALBEDO = line_color.rgb;
	ALPHA = line_color.a;
}
