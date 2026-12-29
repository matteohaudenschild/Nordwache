// Sechs Blickrichtungen in einem 3x2-Atlas. Die Fläche wechselt
// bei 90 Grad. 2,4 Grad Reserve halten die Mipmap-Ränder außerhalb.
uniform sampler2DArray strassenzug : source_color, repeat_disable, filter_linear_mipmap;
uniform bool lokallicht=false;
vec3 aim_uv(vec3 v,float layer){
 vec3 d=abs(v);
 vec2 p;
 vec2 id;
 if(d.x>=d.y && d.x>=d.z){
  p=vec2(sign(v.x)*v.z,-v.y)/max(d.x,.0001);
  id=vec2(v.x>0.?0.:1.,0.);
 } else if (d.y>=d.z) {
  p=vec2(v.x,-sign(v.y)*v.z)/max(d.y,.0001);
  id=v.y>0.?vec2(2.,0.):vec2(0.,1.);
 } else {
  p=vec2(-sign(v.z)*v.x,-v.y)/d.z;
  id=vec2(v.z>0.?1.:2.,1.);
 }
 return vec3((id+.5+p*.47948)*vec2(.333333333,.5),layer);
}
vec4 strassenlicht(vec3 pos,vec3 ray,float night,float blur){
 vec4 result=vec4(0.);
 if(lokallicht){
  float area=0.;
  float x=5.8;
  float z=20.88;
  float w=32.;
  if(pos.z>60.){area=3.;x=4.;z=98.;w=39.;}
  else if(pos.x>37.8){area=1.;x=76.;w=38.2;}
  else if(pos.x< -26.2){area=2.;x=-73.;w=46.8;}
  vec3 p=pos-vec3(x,1.58,z);
  float mask=max(abs(p.x)/w,abs(p.z)/15.);
  float strength=1.-smoothstep(.55,1.,mask);
  if(strength>.001){
   // Seitlich begrenzen die Häuser die Spiegelung. Bei steilen Strahlen
   // bleibt der Himmel in der Ferne und der Boden direkt unter dem Auto.
   vec3 box=vec3(w+5.,ray.y<0.?1.58:22.,16.8);
   vec3 dist=max(box-sign(ray)*p,vec3(.05))/max(abs(ray),vec3(.0001));
   float t=min(dist.x,min(dist.y,dist.z));
   vec3 q=normalize(p*vec3(.79,1.,.876)+ray*t);
   q=mix(q,ray,smoothstep(.52,.963,abs(ray.y)));
   vec3 uvw=aim_uv(q,area+4.*step(.5,night));
   vec3 picture=textureLod(strassenzug,uvw,clamp(blur,.0,2.4)).rgb;
   result=vec4(picture,strength);
  }
 }
 return result;
}
