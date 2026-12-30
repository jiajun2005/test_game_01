shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
void fragment() {
    float radius = length(UV * 2.0 - 1.0);
    if (radius > 1.0) discard;
    vec3 scene = texture(reflection, vec2(1.0 - UV.x, UV.y)).rgb;
    ALBEDO = mix(scene, vec3(0.018, 0.081, 0.09), 0.045 + 0.42 * smoothstep(0.82, 1.0, radius));
}
