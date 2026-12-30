shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D print_texture : source_color, filter_linear, repeat_disable;

void fragment() {
    // Viewport textures have no mip chain. Average the screen pixel footprint.
    vec2 dx = dFdx(UV);
    vec2 dy = dFdy(UV);
    vec4 color = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        for (int j = 0; j < 4; j++) {
            vec2 offset = (vec2(float(i), float(j)) - 1.5) * 0.25;
            color += texture(print_texture, UV + dx * offset.x + dy * offset.y);
        }
    }
    ALBEDO = color.rgb * COLOR.rgb / 16.0;
    ALPHA = color.a / 16.0;
}
