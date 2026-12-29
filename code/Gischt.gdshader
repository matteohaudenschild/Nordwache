shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D nebel:repeat_disable,filter_linear;
uniform float kraft=.0;
uniform float spaet=.0;
void vertex(){
 float s=length(MODEL_MATRIX[0].xyz);
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*s*1.374,0.),vec4(INV_VIEW_MATRIX[1].xyz*s,.0),vec4(INV_VIEW_MATRIX[2].xyz,.0),MODEL_MATRIX[3]);
}
void fragment(){
 float fade=texture(nebel,UV).b;
 ALBEDO=mix(vec3(.63,.68,.728),vec3(.386,.441,.551),spaet);
 ALPHA=fade*COLOR.a*kraft;
 ALBEDO=nordfarbe(ALBEDO);
}
