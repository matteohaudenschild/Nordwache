shader_type spatial;
render_mode unshaded, cull_back, skip_vertex_transform, depth_draw_never, shadows_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D tiefe:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D lauf:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gummi:repeat_enable,filter_linear_mipmap;
uniform float sekunden=0.;
varying flat vec4 daten;
varying flat vec4 anfang;
varying flat vec4 kanten;
varying flat vec4 weg;
varying flat vec2 niveau;

float kreuz(vec2 a,vec2 b){return a.x*b.y-a.y*b.x;}

void vertex(){
 daten=INSTANCE_CUSTOM;
 daten.x=MODEL_MATRIX[0].y*65536.;
 anfang=COLOR;
 vec2 a=MODEL_MATRIX[0].xz;
 vec2 z=MODEL_MATRIX[1].xz;
 vec2 d=-MODEL_MATRIX[2].xz;
 weg=vec4(MODEL_MATRIX[3].xz-.5*d,d);
 kanten=vec4(a,z-a);
 niveau=vec2(MODEL_MATRIX[3].y,MODEL_MATRIX[2].y);
 float t=.5-VERTEX.z;
 vec3 box;
 box.xz=weg.xy+t*d+VERTEX.x*mix(a,z,t);
 box.y=niveau.x+(t-.5)*niveau.y+VERTEX.y*.104;
 VERTEX=(VIEW_MATRIX*vec4(box,1.)).xyz;
}

void fragment(){
 vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
 float raw=textureLod(tiefe,SCREEN_UV,0.).x;
 float range_m=1./max(.0001,dot(vec2(raw,1.),mat));
 vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX*(range_m/max(.0001,-VERTEX.z)),1.)).xyz;
 vec2 q=world.xz-weg.xy;
 // Bilineare Abbildung des Vierecks umkehren. Die Richtung der
 // Querkanten und ihre Breite dürfen sich während der Kurve ändern.
 float flatness=kreuz(q,kanten.xy);
 float den=kreuz(weg.zw,kanten.xy)-kreuz(q,kanten.zw);
 float curve=kreuz(weg.zw,kanten.zw);
 float t=2.*flatness/max(.0001,den+sqrt(max(.0,den*den+4.*curve*flatness)));
 vec2 across=kanten.xy+t*kanten.zw;
 float u=.5+sign(daten.y)*dot(q-weg.zw*t,across)/max(.001,dot(across,across));
 vec2 uv=vec2(u,abs(daten.y)-1.+daten.z*t);
 float intensity=mix(anfang.r,anfang.g,t);
 float drag=mix(anfang.b,anfang.a,t);
 float stamp=texture(lauf,uv).b;
 float outside=abs(u-.5)*2.;
 float groove=min(abs(outside-.204),abs(outside-.558));
 float clean=smoothstep(.013,.052,groove);
 float film=texture(gummi,vec2(u,dot(world.xz,vec2(.615,.743)))).g;
 float wear=mix(.29+.78*film,.49+.47*film,daten.w);
 float trail=mix(.11+.96*stamp,.328+.614*clean,drag);
 float edge=(1.-smoothstep(.737,.914,outside));
 float lift=world.y-niveau.x-(t-.5)*niveau.y;
 float ground=(1.-smoothstep(.007,.022,lift))*(1.-smoothstep(.012,.036,-lift));
 float life=mix(67.,7.,daten.w);
 float age=sekunden-daten.x;
 float vis=(1.-smoothstep(life*.53,life,age))*(1.-smoothstep(27.,46.,range_m));
 float amount=intensity*edge*wear*trail*vis*ground;
 if(t<.0 || t>=1.)amount=.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 amount=1.-sqrt(max(.0,1.-amount));
#endif
 ALBEDO=nordfarbe(mix(vec3(.052,.054,.062),vec3(.132,.157,.194),daten.w));
 ALPHA=clamp(amount,.0,.914);
}
