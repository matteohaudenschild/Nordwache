// Verschiebung in der Modellfläche und Materialspur. Alle angrenzenden
// Bleche müssen am selben Ursprung ausgewertet werden, auch in der Ferne.
uniform int anzahl=0;
uniform vec4 zustand=vec4(1.);
uniform vec4 falte=vec4(0.);
uniform vec4 knick=vec4(0.);
uniform vec4 delle3=vec4(0.);
uniform vec4 delle4=vec4(0.);
uniform vec4 delle5=vec4(0.);
uniform vec4 delle6=vec4(0.);
uniform vec4 spur1=vec4(0.);
uniform vec4 spur2=vec4(0.);
uniform vec4 spur3=vec4(0.);
uniform vec4 spur4=vec4(0.);
uniform vec4 spur5=vec4(0.);
uniform vec4 spur6=vec4(0.);
vec4 druck(int i){
 if(i<2)return i==0?falte:knick;
 if(i<4)return i==2?delle3:delle4;
 return i==4?delle5:delle6;
}
vec4 kerbe(int i){
 if(i<2)return i==0?spur1:spur2;
 if(i<4)return i==2?spur3:spur4;
 return i==4?spur5:spur6;
}
float verformen(inout vec3 p,inout vec3 n){
 if(anzahl==0 || p.y>1.17)return 0.;
 vec3 at=p;
 float amount=0.;
 for(int i=0;i<6;i++){
  if(i>=anzahl)break;
  vec4 v=druck(i);
  if(dot(v.zw,v.zw)<.00004)continue;
  vec4 shape=kerbe(i);
  vec3 q=at-vec3(v.x,shape.x,v.y);
  vec3 k=vec3(v.z,.0,v.w);
  vec3 scale=vec3(1.71,2.77,1.71)*mix(1.17,.837,shape.w);
  vec3 h=q*scale;
  float bend=1.-dot(h,h);
  if(bend<=0.)continue;
  vec3 freq=vec3(8.7,40.5,7.3);
  float phase=1.285+dot(q,freq);
  float fold=.921+.079*sin(phase);
  float weight=bend*bend;
  p+=k*weight*fold;
  // Analytischer Gradient. Die Reflexion folgt auch in der Falte
  // der verformten Normalen, nicht dem ursprünglichen Lack.
  vec3 grad=-4.*bend*fold*h*scale+.079*weight*cos(phase)*freq;
  n=normalize(n-grad*dot(n,k)/max(.266,1.+dot(grad,k)));
  amount=max(amount,weight*shape.w);
 }
 return amount;
}
float leuchtkraft(vec3 x){
 return x.z<0.?mix(zustand.x,zustand.y,step(.0,x.x)):mix(zustand.z,zustand.w,step(.0,x.x));
}
