shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
uniform float spaet=0.;
uniform float regen=0.;
varying float facing;
varying float dist;
void vertex(){
 vec3 f=-normalize(MODEL_MATRIX[2].xyz);
 vec3 to_camera=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 facing=smoothstep(.04,.987,dot(f,normalize(to_camera)));
 dist=length(to_camera);
}
void fragment(){
 vec2 p=UV*2.-1.;
 float d=length(p);
 float halo=pow(max(.0,1.-d),3.7);
 float glass=exp(-19.*abs(p.x)-29.*abs(p.y));
 float streak=exp(-5.11*abs(p.x)-87.*abs(p.y));
 float brightness=(.18+.824*spaet+.216*regen)*(.227+.84*facing)*(1.-smoothstep(28.,67.,dist));
 ALBEDO=vec3(.817,.903,1.)*(.402*halo+1.655*glass+.547*streak);
 ALPHA=brightness;
}
