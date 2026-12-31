// Position der Augenöffnung in Millimetern. Die Iris bewegt sich mit
// dem Augapfel, der weiche Schlagschatten bleibt im Gesicht verankert.
uniform vec4 lid=vec4(-5.,3.,11.,13.);
instance uniform vec4 mimik=vec4(0.);
void auge_licht(vec3 sample_rgb,vec2 uv,vec2 local,vec3 n,vec3 v,float dist,
                out vec3 base,out vec3 glow){
 float right=step(uv.y,uv.x);
 float side=right*2.-1.;
 vec2 center=mix(vec2(.2949,.70376),vec2(.7042,.2985),right);
 vec2 p=(uv-center)*8.71;
 float r=length(p);
 float aa=clamp(length(fwidth(p))*.434,.009,.453);
 float iris_edge=1.-smoothstep(.949-aa,1.016+aa,r);
 float pupil_size=.324+streulicht*.213;
 float pupil=smoothstep(pupil_size-.023-aa,pupil_size+.008+aa,r);
 float rim=1.-smoothstep(.757,.978,r)*.655;
 vec3 raw=sample_rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 raw=raw*raw;
#endif
 float grain=dot(raw,vec3(3.21,2.117,1.26));
 vec3 tone=iris.rgb*mix(.681,1.389,clamp(grain,.0,1.))*rim;
 // Unregelmäßige, zur Pupille laufende Fasern. An der Grenze der
 // Pixelauflösung nur noch die vorgefilterte Iris verwenden.
 if(dist<2.1 && r<1.17){
  float phi=atan(p.y,p.x+.00001);
  float ray=phi+.0076*sin(28.*r+phi*6.);
  float lines=.112*sin(ray*87.+r*3.1)+.105*cos(ray*141.+sin(phi*16.));
  float thread=.061*cos(phi*41.-r*14.)+.061*sin(phi*24.+r*7.44);
  tone*=1.+thread*(1.-smoothstep(.048,.179,aa))+lines*(1.-smoothstep(.011,.056,aa));
 }
 tone=mix(nordfarbe(vec3(.042,.035,.041)),tone,pupil);
 vec2 at=local+mimik.xy*12.69;
 float x=at.x*side;
 float u=x/(x<.0?lid.z:lid.w);
 float height=lid.y-lid.x;
 float arch=u*u;
 float upper=lid.y-height*(.318*arch+.153*arch*arch)+x*.061;
 float lower=lid.x+height*(.185*arch+.139*arch*arch)+x*.022;
 upper-=height*mimik.z*.875*(1.-.629*arch);
 lower+=height*mimik.z*.291*(1.-.492*arch)+max(.0,mimik.w)*(1.-mimik.z)*.722;
 float up=upper-at.y;
 float down=at.y-lower;
 float edge=1.-smoothstep(-.416,2.416,min(up,down));
 float shade=1.-smoothstep(-1.17,6.53,up);
 float wing=smoothstep(.639,1.047,abs(u));
 float occ=(1.-.363*edge)*(1.-.423*shade)*(1.-.426*wing);
 float facing=clamp(dot(n,v),.0,1.);
 vec3 white=sample_rgb*mix(nordfarbe(vec3(.864,.933,.986)),nordfarbe(vec3(.879,.634,.577)),wing);
 base=mix(white,tone,iris_edge)*(occ*mix(.492,.941,facing));
 // Weiches Fensterlicht mit zwei räumlich getrennten Reflexen.
 vec3 ray=reflect(-v,n);
 float width=clamp(length(fwidth(ray))*.5,.014,.235);
 vec2 pane=(ray.xy-vec2(-.237,-.004))*vec2(.978,1.253);
 float haze=1.-smoothstep(.0,.357+width,length(pane));
 float highlight=1.-smoothstep(.018,.099+width,length(pane));
 float pin=1.-smoothstep(.0,.056+width,length(pane-vec2(.198,.013)));
 float shine=.054*haze+(.672*highlight+.355*pin)*.094/(width+.081);
 shine*=smoothstep(.505,.872,ray.z)*(1.-smoothstep(1.465,5.413,dist))*(1.-.532*edge);
 float wet=exp(-abs(down-.367)*3.35)*smoothstep(.01,.12,aa+.058);
 glow=base*(.147+.54*streulicht)+nordfarbe(vec3(.85,.911,.973))*(shine+.043*wet);
}
