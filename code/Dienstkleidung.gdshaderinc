// Nahaufnahme der Dienstkleidung. Die Schlagschatten von Funkgerät und
// Stoffabzeichen sitzen im lokalen Maßsystem der Jacke, in Millimetern.
float auflage(vec2 p,vec2 size,float r){
 vec2 d=abs(p)-size+r;
 return length(max(d,vec2(.0)))+min(.0,max(d.x,d.y))-r;
}
vec3 dienststoff(vec3 cloth,vec2 uv,vec3 anchor,float brightness){
 vec2 point=(anchor.rg-.5)*vec2(540.,580.)+vec2(.0,126.);
 float area=smoothstep(.649,.811,anchor.b);
 vec2 p=point-vec2(-101.,174.);
 vec2 q=mat2(vec2(.9954,-.0959),vec2(.0959,.9954))*p;
 float plug=auflage(q,vec2(26.,38.),9.);
 float patch=auflage(point-vec2(106.5,141.),vec2(45.,19.),3.);
 float ao=(1.-smoothstep(-2.,14.,plug))*.583+(1.-smoothstep(-3.,5.,patch))*.349;
 ao+=.227*(1.-smoothstep(-2.,8.,auflage(q+vec2(4.,47.),vec2(5.,13.),4.)));
 // Hemd und Krawatte haben im Atlas eine gemeinsame Fläche. Das
 // schmale diagonale Muster nutzt die ursprüngliche Webrichtung.
 vec2 t=(uv*2048.-vec2(672.,24.))*1.17;
 float edge=clamp(fwidth(t.x)*.71,.721,5.48);
 float r=clamp(t.y-218.,.0,198.);
 float knot=smoothstep(161.,182.,t.y);
 float left=122.-.429*min(75.,r)-.162*max(.0,r-75.)+max(.0,195.-t.y)*1.384;
 float right=202.-.864*min(r,28.)-.341*max(.0,r-28.)-.407*max(.0,r-110.);
 right+=2.-max(.0,198.-t.y)*.496;
 float band=smoothstep(left-edge,left+edge,t.x)*(1.-smoothstep(right-edge,right+edge,t.x))*knot;
 band*=1.-smoothstep(411.,416.,t.y);
 float stripe=smoothstep(.032,.316,brightness);
 vec3 navy=nordfarbe(vec3(.109,.151,.208))*(.788+.443*stripe);
 cloth=mix(cloth,navy,band*.948);
 float shirt=smoothstep(.197,.445,brightness)*(1.-band);
 cloth=mix(cloth,cloth*vec3(1.47,1.207,1.015),shirt*.84);
 return cloth*(1.-area*ao);
}
