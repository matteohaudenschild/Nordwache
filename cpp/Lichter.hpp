#pragma once
#include "Auto.hpp"
void bumpers(bool service,C paint) {
 // Front, Tagfahrlicht, Kühlergitter
 for(int s:{-1,1}){
  V a={s*.343,.521,-2.103},b={s*.805,.589,-1.999},c={s*.76,.735,-2.006},d={s*.438,.697,-2.098};
  if(s>0)quad(b,a,d,c,0x1b2c37);else quad(a,b,c,d,0x1b2c37);
  rod(a,b,.027,.028,metal,"stahl");rod(b,c,.027,.026,iron);rod(a,d,.024,.027,metal);
  rod(c,d,.042,.032,0xf5ebd2,"licht");rod(c,b,.031,.024,0xfef1bc,"licht");
  for(int j=0;j<2;j++){
   V q=V(.491*s,.612,-2.075)+V(.154*s,.023,.031)*j;
   tube(q+Z*.009,q-Z*.021,.068,.054,metal,15,"stahl");tube(q-Z*.02,q-Z*.028,.049,.043,0xc6deeb,15,"licht");
   tube(q-Z*.028,q-Z*.032,.031,.023,0xfffcf4,15,"licht");
  }
  V p={s*.62,.317,-2.036};
  ball(p,{.159,.062,.032},black,12,6);
  tube(p,p-Z*.051,.048,.045,metal,14,"stahl");
  tube(p-Z*.044,p-Z*.056,.033,.031,0xe0dfcd,12,"licht");
  rod({s*.485,.227,-2.052},{s*.768,.229,-1.959},.083,.095,paint,"lack");
  // Heckleuchten
  V aa={s*.406,.685,2.036},bb={s*.788,.727,1.982},cc={s*.821,.895,1.958},dd={s*.504,.855,2.034};
  if(s<0)quad(bb,aa,dd,cc,0xa21d2f,"lack");else quad(aa,bb,cc,dd,0xa21d2f,"lack");
  rod(cc,dd,.049,.037,0xdf2538,"licht");rod(bb,cc,.061,.041,red,"licht");rod(bb,aa,.043,.037,0x75192b);
  rod({s*.822,.804,1.913},{s*.866,.899,1.612},.083,.12,0xc42436,"lack");
  rod({s*.503,.785,2.047},{s*.714,.787,2.018},.026,.018,0xeee7d9,"licht");
  rod({s*.561,.307,1.991},{s*.757,.333,1.944},.033,.036,red,"licht");
 }
 quad({.292,.492,-2.061},{-.292,.492,-2.061},{-.41,.665,-2.061},{.41,.665,-2.061},black);
 for(int i=0;i<5;i++)box({0,.519f+.029f*i,-2.063},{.554f+.048f*i,.009,.009},0x435057);
 tube({0,.587,-2.066},{0,.587,-2.084},.075,.064,milk,18,"stahl");
 panel({0,.587,-2.086},-X*.087,Y*.088,white,"lenker");
 quad({.498,.222,-2.066},{-.498,.222,-2.066},{-.435,.39,-2.066},{.435,.39,-2.066},black);
 for(int i=0;i<4;i++)box({0,.251f+.03f*i,-2.069},{.912f-.018f*i,.007,.008},iron);
 rod({-.602,.198,-2.067},{.602,.198,-2.067},.068,.042,0x1b2731);
 box({0,.429,-2.079},{.544,.147,.03},iron);
 panel({0,.43,-2.095},-X*.506,Y*.119,white,service?"kenn":"kenn_zivil");
 box({0,.214,1.965},{1.285,.122,.103},iron);
 box({0,.395,2.009},{.56,.158,.044},steel);
 panel({0,.4,2.034},X*.518,Y*.124,white,service?"kenn":"kenn_zivil");
 if(service){
  quad({-.43,.591,2.008},{.43,.591,2.008},{.561,.884,2.006},{-.561,.884,2.006},petrol,"lack");
  panel({-.186,.733,2.019},X*.521,Y*.214,white,"logo");
 }
 tube({0,.91,1.97},{0,.91,1.994},.048,.043,metal,15,"stahl");
 rod({-.29,.929,1.965},{.29,.929,1.965},.032,.024,black);
}
void cabin(){
 model("cockpit");
 // Sitzposition links bei (-.375,1.17,.142)
 box({0,.282,0},{1.61,.193,3.8},0x172531);
 box({0,.611,-.808},{1.695,.507,.439},0x20323f);
 rod({-.796,.861,-.667},{.796,.861,-.667},.271,.078,0x2d3f50);
 rod({-.806,.836,-.47},{.806,.836,-.47},.047,.042,0x5d727d,"stahl");
 rod({-.784,.852,-.984},{.784,.852,-.984},.221,.067,0x213341);
 for(int s:{-1,1}){
  box({s*.84,.685,0},{.071,.446,2.46},0x1c2a36);
  rod({s*.838,.858,-1.088},{s*.657,1.452,-.126},.111,.131,coal);
  rod({s*.818,.9,-1.09},{s*.679,1.491,-.143},.077,.072,0xb0b6b7);
  rod({s*.843,.849,.29},{s*.673,1.481,.22},.108,.118,iron);
  rod({s*.823,.886,-1.075},{s*.821,.916,1.23},.113,.044,black);
  rod({s*.773,.698,-.266},{s*.771,.728,.41},.115,.079,steel);
  ball({s*.989,.985,-.735},{.139,.083,.061},coal);
  panel({s*.987,.985,-.67},X*.211,Y*.112,white,s>0?"spiegel_r":"spiegel_l");
 }
 quad({.811,.879,-.964},{-.811,.879,-.964},{-.621,.722,-2.022},{.621,.722,-2.022},white,"lack");
 quad({.737,.895,-.959},{-.737,.895,-.959},{-.313,.77,-1.969},{.313,.77,-1.969},petrol,"lack");
 box({0,1.48,.61},{1.45,.099,1.51},iron);
 box({0,1.399,-.643},{.047,.119,.052},iron);
 box({0,1.32,-.642},{.304,.089,.056},coal);
 panel({0,1.32,-.612},X*.277,Y*.072,white,"spiegel");
 box({0,.846,-.434},{.319,.219,.047},black);
 panel({0,.846,-.409},X*.288,Y*.187,white,"display");
 box({-.384,.839,-.455},{.418,.149,.069},black);
 for(float x:{-.465f,-.292f}){
  tube({x,.847,-.433},{x,.847,-.407},.069,.071,0x101b22,20);
  for(int j=0;j<13;j++){
   V e={sin(-2.141f+j*.357f),cos(-2.141f+j*.357f),0};
   V p=V(x,.847,-.403)+e*.057;rod(p,p+e*.008,.0026,.0026,j>10?red:milk,"licht");
  }
  cyl({x,.847,-.407},.006,.008,metal,12);
 }
 for(float x:{-.689f,.311f,.693f}){
  box({x,.788,-.562},{.14,.097,.07},black);
  for(int j=0;j<5;j++)box({x,.76f+j*.014f,-.513},{.127,.005,.021},iron);
 }
 box({0,.587,-.271},{.24,.104,.679},steel);
 ball({.019,.72,-.241},{.046,.05,.05},black);
 tube({.019,.59,-.241},{.019,.7,-.242},.041,.024,metal);
 model("nadel");
 rod({0,-.009,0},{0,.055,0},.0028,.0031,0xf24335,"licht");
 tube({0,0,-.002},{0,0,.003},.006,.006,metal,10,"stahl");
 model("lenkrad");
 for(int j=0;j<36;j++){
  float u=j*tau/36,v=(j+1)*tau/36;
  tube({.188f*sin(u),.188f*cos(u),0},{.188f*sin(v),.188f*cos(v),0},.019,.019,0x142331,9,"base",false);
 }
 for(int s:{-1,1}){
  rod({s*.041,.006,0},{s*.18,.002,0},.033,.053,0x213341);
  rod({s*.057,-.016,.016},{s*.16,-.023,.016},.009,.008,metal,"stahl");
  rod({s*.023,-.038,0},{s*.046,-.175,0},.029,.026,0x424e57);
 }
 box({0,0,.001},{.148,.111,.044},0x172b33);
 panel({0,0,.025},X*.056,Y*.056,white,"lenker");
 for(int s:{-1,1}){
  model(s<0?"hand_l":"hand_r");
  C glove=0x202c36;
  ball({s*.016,-.009,.01},{.038,.052,.04},glove,12,8);
  for(int j=0;j<4;j++){
   V p=Y*(j*.019-.026);
   tube(p+V(s*.028,0,-.002),p+V(s*.013,0,-.032),.011,.010,glove,9);
   tube(p+V(s*.012,0,-.032),p+V(-s*.013,0,-.026),.011,.009,glove,9);
   ball(p+V(s*.028,0,.004),{.012,.013,.024},glove,10,5);
  }
  tube({s*.01,-.023,.024},{-s*.03,.016,.026},.019,.014,glove,11);
  ball({-s*.03,.018,.024},{.015,.019,.016},glove,10,5);
  V a={s*.023,-.023,.031},b={s*.067,-.168,.181},c={s*.129,-.309,.364};
  tube(a,b,.037,.046,glove,12);
  tube(a+(b-a)*.31,b,.049,.061,0x172b43,14);
  tube(a+(b-a)*.39,a+(b-a)*.458,.052,.052,petrol,14);
  tube(a+(b-a)*.65,a+(b-a)*.69,.06,.06,0x97aaa9,14);
  tube(b,c,.061,.084,0x182940,14);
 }

}
void vehicles(){
 wheel();cabin();
 model("wagen");bodywork(true,milk);roofline(milk);bumpers(true,milk);
 spot(0,0,3.48,6.83,.92,.032);spot(0,0,2.77,5.9,.97,.033);
 for(float z:{-1.269f,1.211f})for(float x:{-.795f,.795f})spot(x,z,.774,1.076,.97,.034);
 model("zivil");
 C paint(0x57738b);bodywork(false,paint);roofline(paint);bumpers(false,paint);spot(0,0,3.35,6.7,.84);
 // Nahmodelle für parkende und fahrende Autos, mit unterschiedlichen
 // Dachverläufen und einem gemeinsamen Radsatz im Stadtverkehr.
 const C civilian[]={0x922226,0xcacbc6,0x243751,0x45535d};
 for(int v=0;v<4;v++){
  string key="verkehr"+std::to_string(v);
  model(key);
  C c=civilian[v];
  bodywork(false,c);roofline(c);bumpers(false,c);
  spot(0,0,3.54,6.51,.886,.029);
  spot(0,0,2.77,5.51,.97,.033);
  float raise=v==0?.104:v==3?.15:v==1?-.039:-.062;
  float shorten=v==2?.569:v==0?.277:.044;
  for(auto &[label,group]:*mesh)for(V &point:group.verts){
   float factor=std::clamp((point.y-.903f)*1.69f,0.f,1.f);
   point.y+=factor*raise;
   point.z-=factor*std::clamp(point.z,0.f,1.f)*shorten;
  }
  string stop="parknah"+std::to_string(v);
  scene[stop]=scene[key];model(stop);
  for(float z:{-1.269f,1.211f})for(int s:{-1,1}){
   V p{.782*s,.318,z},a=X*s;
   tube(p-a*.107,p+a*.105,.317,.307,0x171b22,20);
   tube(p+a*.102,p+a*.112,.224,.212,0xabb1b1,20,"stahl");
   tube(p+a*.11,p+a*.118,.167,.168,iron,14);
   for(int i=0;i<5;i++){
    V end{0,sin(i*tau/5)*.198,cos(i*tau/5)*.198};
    rod(p+a*.122,p+a*.119+end,.049,.043,milk,"stahl");
   }
  }
 }
 model("bremslicht");
 for(int s:{-1,1})rod({s*.477,.83,2.027},{s*.758,.868,1.998},.024,.049,0xff6057,"licht");
 box({0,1.42,1.619},{.514,.039,.017},0xff5442,"licht");
}
