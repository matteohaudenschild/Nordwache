#pragma once
// Lichtleiter und Prismen in der gemeinsamen Optik-Textur. Eine Seite
// enthält Grundfarbe und Schlusslicht. Die zweite Seite trennt die Quellen
// für Bremslicht, Blinker und Rückfahrlicht. A steuert den Reliefversatz.
namespace Hecklicht {
using namespace Leuchten;
struct XY{float x,y;};
struct Material{Glas lens,beams;};
float capsule(XY p,XY a,XY b,float width){
 float dx=(b.x-a.x)*width,dy=b.y-a.y;
 float u=(p.x-a.x)*width,v=p.y-a.y;
 float f=sat((u*dx+v*dy)/(dx*dx+dy*dy));
 return sqrt(sq(u-f*dx)+sq(v-f*dy));
}
float path(XY p,float w,std::initializer_list<XY> pts){
 float d=9.f;
 XY a=*pts.begin();
 for(auto i=pts.begin()+1;i!=pts.end();++i){
  d=min(d,capsule(p,a,*i,w));
  a=*i;
 }
 return d;
}
float panel(XY p,float w,float l,float t,float r,float b,float bevel=.034f){
 float x=w*(abs(p.x-.5f*(r+l))-.5f*(r-l))+bevel;
 float y=abs(p.y-.5f*(t+b))-.5f*(b-t)+bevel;
 return sqrt(sq(max(0.f,x))+sq(max(0.f,y)))+min(0.f,max(x,y))-bevel;
}
float fillet(float d,float h){return fade((h+.0055f-d)*90.91f);}
float segment(float d,float r,float x,float y,float nx){
 float u=abs(unit(x*nx)-.5f);
 float v=abs(unit(y*11)-.5f);
 float cell=fade((.48f-u)*39.f)*fade((.497f-v)*32.f);
 return fillet(d,r)*(.56f+.43f*cell)*(1.f-.26f*(u+v));
}
float linear_rgb(float light){
 return light<.0031308f?12.92f*light:1.055f*pow(sat(light),1.f/2.4f)-.055f;
}
Material optic(float x,float y,int model){
 float w=model==4?5.8f:2.55f;
 XY p{x,y};
 float main=9.f,accent=9.f,brake=9.f,indicator=9.f,reverse=9.f,trim=9.f;
 float radius=.042f;
 // Hinten liegen die Leiter auf dem Konturverlauf des jeweiligen Modells.
 switch(model){
 case 0:
 case 5:{
  main=path(p,w,{{.116f,.246f},{.71f,.204f},{.809f,.227f},{.873f,.361f},{.886f,.678f},{.854f,.739f},{.314f,.789f}});
  accent=path(p,w,{{.249f,.668f},{.799f,.61f},{.817f,.554f}});
  indicator=panel(p,w,.385f,.355f,.797f,.515f);
  reverse=panel(p,w,.138f,.375f,.371f,.539f);
  brake=path(p,w,{{.068f,.28f},{.08f,.655f},{.117f,.767f},{.249f,.777f}});
  if(model==5){
   accent=path(p,w,{{.259f,.659f},{.41f,.642f},{.495f,.703f},{.821f,.615f}});
   radius=.047f;
  }
  trim=panel(p,w,.111f,.328f,.815f,.567f);
  break;
 }
 case 1:{
  p.y+=.057f*(p.x-.5f);
  main=path(p,w,{{.068f,.215f},{.825f,.187f},{.87f,.245f},{.871f,.782f},{.833f,.842f},{.275f,.801f}});
  accent=path(p,w,{{.307f,.694f},{.733f,.685f},{.803f,.584f},{.803f,.369f}});
  indicator=panel(p,w,.323f,.321f,.75f,.516f);
  reverse=panel(p,w,.064f,.321f,.29f,.516f);
  trim=panel(p,w,.047f,.302f,.76f,.551f);
  brake=panel(p,w,.057f,.625f,.233f,.864f,.053f);
  radius=.051f;
  break;
 }
 case 2:{
  main=path(p,w,{{.069f,.265f},{.731f,.188f},{.84f,.286f},{.799f,.37f},{.508f,.421f}});
  accent=path(p,w,{{.071f,.789f},{.684f,.732f},{.783f,.598f}});
  indicator=panel(p,w,.343f,.482f,.711f,.618f);
  reverse=panel(p,w,.068f,.496f,.308f,.641f);
  brake=path(p,w,{{.114f,.16f},{.514f,.132f},{.614f,.099f}});
  trim=panel(p,w,.043f,.441f,.739f,.693f);
  radius=.037f;
  break;
 }
 case 3:{
  main=path(p,w,{{.115f,.169f},{.795f,.167f},{.845f,.212f},{.845f,.704f},{.801f,.786f},{.676f,.779f},{.615f,.712f},{.615f,.558f}});
  accent=path(p,w,{{.084f,.328f},{.084f,.735f},{.112f,.781f},{.51f,.778f},{.548f,.686f},{.54f,.574f}});
  indicator=panel(p,w,.393f,.294f,.763f,.464f);
  reverse=panel(p,w,.153f,.294f,.35f,.464f);
  brake=min(panel(p,w,.172f,.56f,.448f,.682f),panel(p,w,.693f,.523f,.768f,.673f));
  trim=panel(p,w,.123f,.268f,.78f,.497f);
  radius=.054f;
  break;
 }
 default:{
  main=path(p,w,{{.192f,.193f},{.778f,.177f},{.8f,.315f},{.8f,.731f},{.779f,.831f},{.194f,.828f}});
  accent=path(p,w,{{.501f,.693f},{.737f,.678f},{.751f,.601f},{.751f,.406f},{.738f,.345f},{.502f,.334f}});
  indicator=panel(p,w,.052f,.129f,.145f,.887f,.084f);
  reverse=panel(p,w,.851f,.134f,.958f,.87f,.065f);
  brake=panel(p,w,.223f,.333f,.453f,.69f,.067f);
  trim=panel(p,w,.18f,.095f,.817f,.908f);
  radius=.064f;
 }
 }
 float h=panel(p,w,.029f,.05f,.947f,.945f,.135f);
 float xdim=w*p.x,ypos=p.y;
 float inner=fillet(main,radius);
 float second=fillet(accent,radius*.644f);
 float led=fillet(main,radius*.648f);
 float pathEdge=fillet(main,radius+.025f)-fillet(main,radius+.005f);
 float lowEdge=fillet(accent,radius*.77f+.017f)-fillet(accent,radius*.77f);
 float border=fillet(h,.0f);
 float gasket=fillet(abs(h-.011f),.018f);
 float polished=fillet(abs(trim),.012f);
 float signal=fillet(indicator,.0f);
 float white=fillet(reverse,.0f);
 float reflector=fillet(brake,model==0||model==5?.061f:(model==2?.031f:.0f));
 float shell=max(inner,second);
 float clear=signal+white;
 // Prismatische Rückstrahler mit alternierenden Facetten. Das Raster
 // wird bei Entfernung über die gemeinsamen Mip-Ebenen weich.
 float row=unit(ypos*18.f);
 float column=unit(xdim*20.f+floor(ypos*18.f)*.5f);
 float prism=sat(1.f-abs(column-.5f)*1.51f-abs(row-.5f)*1.69f);
 float flare=prism*prism*(.61f+.39f*sin(31.f*xdim));
 float rib=.37f+.54f*unit(ypos*55.f)+.09f*unit(xdim*113.f);
 float stripe=.63f+.37f*cos(95.f*xdim+1.6f*ypos);
 float dimple=.75f+.25f*cos(235.f*xdim);
 float cat=gauss((ypos-.531f)*3.58f)+.484f*gauss((ypos-.164f)*13.2f);
 float louvre=.617f+.292f*cos(18.f*ypos+.933f)+.091f*unit(28.f*xdim);
 float base=.127f+.247f*louvre+.112f*cat+.104f*prism+.038f*rib;
 float spec=.009f+.044f*flare+.013f*rib;
 base*=1.f-.481f*fillet(abs(trim),.043f);
 base*=1.f-.79f*max(pathEdge,lowEdge);
 base=base*(1-shell)+(.68f+.191f*dimple+.106f*led)*shell;
 base+=.14f*reflector*prism;
 float copper=.351f+cos(14.f*ypos)*.13f+.069f*rib+.212f*flare;
 float refract=max(.0f,1.f-min(main,accent)*6.27f);
 float luster=.056f*gauss((h+.025f)*88.f)+.134f*polished*stripe+.086f*pathEdge*rib;
 float body=border*(1-.66f*gasket);
 float a=body*(base*(1-clear)+.011f)+.073f;
 float silver=(.067f+.176f*unit(xdim*8.f)+.491f*copper+.264f*prism)*(.67f+.33f*louvre);
 float amber=.081f+.168f*prism+.129f*stripe;
 spec+=luster+.023f*shell*stripe;
 float r=a+(silver+.01f)*clear+amber*signal;
 float g=.029f+spec*.84f+.041f*shell+.035f*flare+.851f*silver*clear+.338f*amber*signal;
 float b=.047f+.86f*spec+.017f*shell+.027f*flare+.826f*silver*clear;
 float tail=sat(.006f*body+.035f*refract+.635f*inner+.268f*led+.48f*second)*(.791f+.209f*dimple);
 float turn=segment(indicator,.0f,xdim,ypos,11.f);
 float back=segment(reverse,.0f,xdim,ypos,13.f);
 float brakePower=sat(.234f*tail+.761f*reflector*(.712f+.54f*prism)+.309f*second+.359f*inner);
 float layer=sat(.55f*body-.29f*shell+.273f*clear-.344f*polished+.069f*prism);
 return {{r,g,b,tail},{linear_rgb(brakePower),linear_rgb(turn),linear_rgb(back),layer}};
}
}
