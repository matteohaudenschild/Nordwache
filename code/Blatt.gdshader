shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, depth_draw_opaque;
uniform sampler2D blatt : source_color, filter_linear_mipmap,repeat_disable;
uniform float spaet=0.;
varying float ao;
void vertex(){
 vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float licht=clamp(NORMAL.y*.44+.64,.18,1.);
 ao=licht;
 float w=sin(dot(pos.xz,vec2(.779,.413))+TIME*1.52)+.62*sin(pos.y*1.78+TIME*2.35);
 VERTEX.x+=(1.-UV.y)*w*.028;
 VERTEX.z+=.011*w*(1.-UV.y);
}
void fragment(){
 vec4 tex=texture(blatt,UV,-.8);
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.363;
 vec3 leaf=tex.rgb*COLOR.rgb*(.96+.34*ao);
 ALBEDO=leaf;
 ROUGHNESS=.89;
 EMISSION=leaf*ao*mix(.163,.029,spaet);
}
