shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float staerke=0.;
uniform float innen=0.;
varying float naesse;
void vertex(){
 vec3 seed=INSTANCE_CUSTOM.xyz;
 float v=INSTANCE_CUSTOM.w;
 vec3 box=vec3(19.2,8.74,19.2);
 vec3 drift=vec3(.69+v*.78,-7.2-v*4.2,-.81);
 vec3 center=CAMERA_POSITION_WORLD;
 vec3 offset=mod(seed*box+drift*TIME-center+.5*box,box)-.5*box;
 vec3 position=center+offset;
 float d=length(offset);
 vec3 wind=normalize(-drift);
 vec3 across=normalize(cross(offset,wind));
 naesse=(.084+.24*v)*staerke*smoothstep(.35+innen*1.72,1.66+innen*1.42,d)*(1.-smoothstep(6.26,9.49,d));
 if (position.y<.103) naesse=0.;
 if (position.x>7.38 && position.x<13.63 && position.z>7.36 && position.z<11.94 && position.y<3.41) naesse=0.;
 if (position.x>-.98 && position.x<18.25 && position.z>-17.7 && position.z<.042 && position.y<4.) naesse=0.;
 vec3 pos=position+across*VERTEX.x*(.004+d*.0012)+wind*VERTEX.y*(.083+v*.17);
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
}
void fragment(){
 float drop=1.-abs(UV.y*2.-1.);
 ALBEDO=vec3(.825,.913,.974);
 ALPHA=naesse*drop;
}
