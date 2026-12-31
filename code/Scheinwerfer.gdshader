shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
uniform float spaet=0.;
uniform float regen=0.;
uniform vec2 intakt=vec2(1.);
varying float stark;
varying float facing;
varying float dist;
void vertex(){
 stark=mix(intakt.x,intakt.y,COLOR.r)*COLOR.g;
 vec3 f=-normalize(MODEL_MATRIX[2].xyz);
 vec2 offset=(UV-.5)*vec2(1.537,-1.219);
 vec3 origin=VERTEX-vec3(offset,.0);
 vec3 to_camera=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(origin,1.)).xyz;
 vec4 anchor=MODELVIEW_MATRIX*vec4(origin,1.);
 anchor.xy+=offset;
 // Leicht vor die Leuchte setzen, ohne den Bildpunkt zu verschieben.
 // Sonst schneidet die Karosserie den Lichtschein der Optik selbst ab.
 float bias=.078+.473*length(offset);
 anchor.xyz*=1.-min(.41,bias/max(-anchor.z,.1));
 POSITION=PROJECTION_MATRIX*anchor;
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
 ALBEDO=vec3(.817,.903,1.)*(.344*halo+1.362*glass+.513*streak);
 ALPHA=brightness*stark*smoothstep(.038,.278,facing);
}
