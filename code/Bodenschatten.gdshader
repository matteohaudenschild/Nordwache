shader_type spatial;
render_mode skip_vertex_transform, unshaded, fog_disabled, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;
// Außenmaße der Bodenwanne, in Metern. Die Angaben für die Räder
// stammen aus demselben Blender-Netz wie die Simulation.
uniform vec2 wanne;
uniform vec4 naben;
uniform vec4 boden=vec4(-.019);
uniform vec2 einschlag=vec2(.0);
varying flat vec2 seite;
varying flat vec2 vorn;
varying flat vec2 mitte;
varying flat vec4 lenkung;

void vertex(){
 seite=normalize(MODEL_MATRIX[0].xz);
 vorn=vec2(seite.y,-seite.x);
 mitte=MODEL_MATRIX[3].xz;
 lenkung=vec4(cos(einschlag.x),sin(einschlag.x),cos(einschlag.y),sin(einschlag.y));
 // Das Volumen umschließt den Belag vom Kanalrand bis zum Vorplatz.
 // Seine horizontale Projektion hängt weder vom Wanken noch vom Nicken ab.
 vec3 p=vec3(0.,VERTEX.y,0.);
 p.xz=mitte+seite*VERTEX.x-vorn*VERTEX.z;
 VERTEX=(VIEW_MATRIX*vec4(p,1.)).xyz;
}

void fragment(){
 // Rekonstruktion des tatsächlich sichtbaren Punkts. Eine ebene Blende
 // mehrere Zentimeter über dem Pflaster würde Reifen und Schuhe schneiden.
 vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
 float raw=textureLod(tiefe,SCREEN_UV,0.).x;
 float d=1./max(.0001,dot(vec2(raw,1.),mat));
 vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX*(d/max(.0001,-VERTEX.z)),1.)).xyz;
 vec2 p=world.xz-mitte;
 vec2 local=vec2(dot(p,seite),-dot(p,vorn));
 vec2 pos=abs(local);
 bool left=local.x<.0;
 bool front=local.y<.5*(naben.y+naben.z);
 float h=left?(front?boden.x:boden.y):(front?boden.z:boden.w);
 vec2 arc=left?lenkung.xy:lenkung.zw;
 vec2 q=vec2(local.x-(left?-naben.x:naben.x),local.y-(front?naben.y:naben.z));
 vec2 wheel=front?vec2(q.x*arc.x-q.y*arc.y,q.x*arc.y+q.y*arc.x):q;
 vec2 edge=pos-wanne+vec2(.34,.41);
 float hood=length(max(edge,vec2(.0)))+min(.0,max(edge.x,edge.y))-.238;
 float under=1.-smoothstep(-.237,.548,hood);
 float tire=length(max(abs(wheel)*vec2(1.,.817)-vec2(naben.w*.7,.041),vec2(.0)));
 float rim=1.-smoothstep(.007,.101,tire);
 float penumbra=1.-smoothstep(.0,.364,tire);
 float lift=world.y-h;
 float floor_mix=(1.-smoothstep(.002,.047,lift))*(1.-smoothstep(.019,.059,-lift));
 float contact=(1.-smoothstep(.001,.019,lift))*(1.-smoothstep(.016,.043,-lift));
 float shade=1.-(1.-under*.875*floor_mix)*(1.-penumbra*.559*floor_mix)*(1.-rim*.86*contact);
 shade*=1.-smoothstep(22.,30.,d);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 shade=1.-sqrt(max(.0,1.-shade));
#endif
 ALBEDO=vec3(.0);
 ALPHA=clamp(shade,.0,1.);
}
