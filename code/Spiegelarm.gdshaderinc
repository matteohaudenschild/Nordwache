// Das Wertepaar in UV bezeichnet nur an beweglichen Spiegelteilen
// die senkrechte Drehachse. Erst das Gelenk, dann die ganze Tür drehen.
uniform vec2 nachgeben=vec2(0.);
uniform vec4 gelenke=vec4(0.);
void klappen(inout vec3 p,inout vec3 n,vec2 lager){
 vec2 cs=lager.x<0.?gelenke.xy:gelenke.zw;
 vec2 v=p.xz-lager;
 p.xz+=cs.x*v+cs.y*vec2(-v.y,v.x);
 p.x+=lager.x<0.?nachgeben.x:-nachgeben.y;
 n.xz+=cs.x*n.xz+cs.y*vec2(-n.z,n.x);
}
