shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D farbe : source_color,repeat_disable,filter_linear_mipmap;
uniform float spaet=0.;
uniform float regen=0.;
uniform float abstand=18.64;
uniform float limit=151.;
varying vec2 erste;
varying vec2 zweite;
varying float anteil;
varying float licht;
varying float horizontal;
varying vec3 herbst;
void vertex(){
 vec3 anchor=MODEL_MATRIX[3].xyz;
 float variation=fract(sin(dot(anchor.xz,vec2(.713,.483)))*978.269);
 herbst=mix(vec3(.909,.945,1.048),vec3(1.25,1.035,.909),smoothstep(.11,.976,variation));
 vec3 aim=CAMERA_POSITION_WORLD-anchor;
 vec2 v=normalize(aim.xz+vec2(.0001));
 vec3 r=vec3(v.y,0.,-v.x);
 vec3 d=vec3(v.x,0.,v.y);
 float sx=length(MODEL_MATRIX[0].xyz);
 float sy=length(MODEL_MATRIX[1].xyz);
 float x=dot(normalize(MODEL_MATRIX[0].xz),v);
 float z=dot(normalize(MODEL_MATRIX[2].xz),v);
 float rotation=mod(atan(x,z)*(8./TAU)+8.,8.);
 float a=floor(rotation);
 float b=mod(a+1.,8.);
 vec2 uv=clamp(UV,vec2(.006),vec2(.994));
 erste=(uv+vec2(mod(a,4.),floor(a*.25)))*vec2(.25,.5);
 zweite=(uv+vec2(mod(b,4.),floor(b*.25)))*vec2(.25,.5);
 anteil=smoothstep(.22,.78,fract(rotation));
 float dist=length(aim-vec3(.0,5.64*sy,.0));
 float vis=step(abstand-.045,dist)*(1.-step(limit,dist));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*sx*vis,0.),vec4(.0,sy*vis,.0,.0),vec4(d,.0),vec4(anchor,1.));
 licht=.5+.5*dot(vec2(-.839,.512),v);
 horizontal=dot(vec3(-.839,0.,.512),r);
}
void fragment(){
 vec4 f;
 if(anteil<=.0)f=texture(farbe,erste);
 else if(anteil>=1.)f=texture(farbe,zweite);
 else{
  vec4 a=texture(farbe,erste);
  vec4 b=texture(farbe,zweite);
  f=mix(a,b,anteil);
  f.rgb=(a.rgb*a.a*(1.-anteil)+b.rgb*b.a*anteil)/max(.003,f.a);
 }
 ALPHA=f.a;
 ALPHA_SCISSOR_THRESHOLD=.32;
 float h=smoothstep(.0,.844,1.-UV.y);
 float scatter=clamp(licht+.711*horizontal*(UV.x-.5),0.,1.);
 vec3 day=vec3(.568,.636,.758)+vec3(.407,.379,.32)*scatter;
 vec3 dusk=vec3(.28,.306,.382)+vec3(.162,.143,.098)*(1.-scatter);
 vec3 c=f.rgb;
 ALBEDO=herbst*c*mix(day,dusk,spaet)*(.845+.166*h)*(1.-.118*regen);
}
