shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 sonnenseite;
#include "res://code/Spiegelarm.gdshaderinc"
uniform vec2 offen=vec2(.0);
void vertex(){
 if(UV.y<.0){
  // Bei geöffneter Tür zeichnet Tuerschatten den vollständigen
  // Außenspiegel. Das vereinfachte Gehäuse darf nicht stehen bleiben.
  if((UV.x<.0?offen.x:offen.y)>.005)VERTEX=vec3(.0);
  else if(UV.y<-.3)klappen(VERTEX,NORMAL,UV);
 }
 // Nur die Tiefe im Schattenatlas ändert sich. Die Projektion auf die
 // Straße bleibt unter der Sonne an der Position der Reifenkontakte.
 VERTEX-=.159*(sonnenseite*mat3(MODEL_MATRIX));
}
