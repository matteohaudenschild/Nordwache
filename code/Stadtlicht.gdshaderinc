// Das Raster entspricht Bewegung.XS und .ZS. Auf den Kreuzungen
// die gemeinsame Aufnahme der beiden Straßen verwenden. Zur Mitte
// eines Blocks geht sie in die entlang der Fahrspur aufgenommene über.
uniform sampler2DArray strassenzug : source_color, repeat_disable, filter_linear_mipmap;
uniform bool lokallicht=false;
vec3 aim_uv(vec3 v,float zone,float nacht){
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
 float layer=zone;
 if((zone>=58. && zone<=60.) || zone==64.){
  // Zwischen je zwei Quadranten liegen acht überlappende Pixel.
  vec2 section=step(vec2(0.),p);
  float tile=section.x+2.*section.y;
  if(tile>.5)layer=112.+(zone==64.?3.:zone-58.)*3.+tile;
  p=(p+.5-section)*2.;
 }
 return vec3((id+.5+p*(92./192.))*vec2(.333333333,.5),layer+nacht);
}
// Rückprojektion auf die Häuserfronten der Straße. Hohe Wolken und
// der Boden reagieren weniger auf die Entfernung vom Aufnahmepunkt.
vec3 umfeld(vec3 p,vec3 ray,vec2 span,float area,float blur,float time_slot){
 vec3 box=vec3(span.x,ray.y<0.?1.58:22.,span.y);
 vec3 dist=max(box-sign(ray)*p,vec3(.05))/max(abs(ray),vec3(.0001));
 float t=min(dist.x,min(dist.y,dist.z));
 vec3 q=normalize(p*vec3(.887,1.,.887)+ray*t);
 q=mix(q,ray,smoothstep(.55,.956,abs(ray.y)));
 return textureLod(strassenzug,aim_uv(q,area,time_slot),blur).rgb;
}
vec4 strassenlicht(vec3 pos,vec3 ray,float night,float blur){
 if(!lokallicht)return vec4(.0);
 float ax=abs(pos.x);
 float side=pos.x<.0?-1.:1.;
 // Mittelpunkte zwischen den Kreuzungen sind auch die Grenzen
 // der Auswahl. Die Gewichte laufen jeweils mit Ableitung null aus.
 float xi=ax<78.?.0:(ax<171.5?1.:2.);
 float x=xi==.0?33.:(xi==1.?123.:220.);
 float dx=xi==.0?(ax<33.?-33.:45.):(xi==1.?(ax<123.?-45.:48.5):-48.5);
 float ix=side<.0?2.-xi:3.+xi;
 dx*=side;
 x*=side;
 float z,dz,iz;
 if(pos.z< -157.){z=-198.;dz=41.;iz=.0;}
 else if(pos.z< -74.58){z=-116.;dz=pos.z<z?-41.:41.42;iz=1.;}
 else if(pos.z< -6.14){z=-33.16;dz=pos.z<z?-41.42:27.02;iz=2.;}
 else if(pos.z<59.44){z=20.88;dz=pos.z<z?-27.02:38.56;iz=3.;}
 else if(pos.z<136.){z=98.;dz=pos.z<z?-38.56:38.;iz=4.;}
 else if(pos.z<211.){z=174.;dz=pos.z<z?-38.:37.;iz=5.;}
 else{z=248.;dz=-37.;iz=6.;}
 vec3 origin=pos-vec3(x,1.58,z);
 vec2 delta=abs(origin.xz);
 vec2 amount=smoothstep(vec2(.112),vec2(.943),delta/abs(vec2(dx,dz)));
 if(ax>220.)amount.x=.0;
 if(pos.z<= -198. || pos.z>=248.)amount.y=.0;
 vec2 across=vec2(1.)-smoothstep(vec2(7.5),vec2(16.95),delta.yx);
 // Den Kern der Kreuzung einmal auswerten, sonst nur die
 // benachbarten Ansichten, die zu dieser Fläche beitragen.
 vec2 lane=across*amount;
 float center=(1.-amount.x)*(1.-amount.y);
 float total=lane.x+lane.y+center;
 if(total<=.0001)return vec4(.0);
 float phase=125.*step(.5,night);
 float level=clamp(blur-.16,.0,1.97);
 vec3 c=vec3(.0);
 if(center>.0001)c+=center*umfeld(origin,ray,vec2(23.,23.),iz*6.+ix,level,phase);
 if(lane.x>.0001){
  float offset=42.+iz*5.+ix-step(.0,-dx);
  c+=lane.x*umfeld(origin-vec3(dx,.0,.0),ray,vec2(abs(dx)+6.,16.8),offset,level,phase);
 }
 if(lane.y>.0001){
  float offset=77.+(iz-step(.0,-dz))*6.+ix;
  c+=lane.y*umfeld(origin-vec3(.0,.0,dz),ray,vec2(16.8,abs(dz)+6.),offset,level,phase);
 }
 vec2 rim=vec2(1.)-smoothstep(vec2(224.,227.),vec2(238.,241.),vec2(ax,abs(pos.z-25.)));
 return vec4(c/total,min(1.,total)*min(rim.x,rim.y));
}
