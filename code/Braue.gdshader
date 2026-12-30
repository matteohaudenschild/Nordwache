shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D farbe:source_color,filter_linear_mipmap;
uniform vec4 ton:source_color=vec4(.19,.132,.102,1.);
void fragment(){
 vec4 shape=texture(farbe,UV);
 float a=shape.a;
 ALBEDO=ton.rgb*(1.71-a*.751)+shape.rgb*.271;
 ALPHA=a;
 ALPHA_SCISSOR_THRESHOLD=.351;
 ROUGHNESS=.726;
 SPECULAR=.174;
}
