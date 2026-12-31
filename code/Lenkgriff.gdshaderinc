// Bindepose und Gelenkwinkel in Metern. X und Y sind die ersten beiden
// Zeilen der starren Transformation von der Hand zur gedrehten Lenksäule.
// Der Abstand zur abgeflachten Kranzunterseite wird in der Parametrisierung
// des C++-Netzes berechnet. Die Auflage gibt um knapp einen Millimeter nach.
vec3 radpunkt(vec3 p,vec4 x,vec4 y,float slide){
 return vec3(dot(x.xyz,p)+x.w,dot(y.xyz,p)+y.w,dot(cross(x.xyz,y.xyz),p)+slide*.005);
}
vec3 kranzradius(vec3 q,float flach,float dicke){
 if(q.y<-.11781)q.y=(q.y+flach*.11781)/(1.-flach);
 float r=length(q.xy);
 vec2 dir=q.xy/max(.001,r);
 float dick=dicke*(1.+.18*pow(min(1.,abs(dir.x)),11.));
 return vec3(q.xy,dick);
}
float anlegen(inout vec3 p,inout vec3 n,inout vec3 t,float bend,vec4 griff,vec4 x,vec4 y){
 float f=bend*griff.x;
 if(f>.0){
  float a=f*.748*griff.y;
  mat2 rotate=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
  vec2 pivot=vec2(griff.y*.031,.004);
  p.xz=rotate*(p.xz-pivot)+pivot;
  n.xz=rotate*n.xz;
  t.xz=rotate*t.xz;
 }else if(f<.0){
  p+=vec3(.024*griff.y,-.002,-.009)*f;
 }
 vec3 q=radpunkt(p,x,y,griff.x);
 vec3 rim=kranzradius(q,griff.z,griff.w);
 float r=length(rim.xy);
 vec2 radial=vec2(r-.187,q.z);
 float d=length(radial);
 float gap=d-rim.z;
 float lift=smoothstep(.02,.85,griff.x);
 if(gap<.016){
  float soft=rim.z-.00081+.09*clamp(gap,-.006,.007)+.91*max(.0,gap)*smoothstep(.004,.015,gap);
  float touch=mix(soft,max(d,soft),lift);
  radial*=touch/max(.00001,d);
  vec3 target=vec3(rim.xy*((.187+radial.x)/r),radial.y);
  target.y+=griff.z*max(.0,-target.y-.11781);
  p+=mat3(x.xyz,y.xyz,cross(x.xyz,y.xyz))*(target-q);
 }
 return mix(.52,1.,smoothstep(.0,.017,gap))*(1.-lift*.02);
}
