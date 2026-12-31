shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 sonnenseite;
#include "res://code/Spiegelarm.gdshaderinc"
void vertex(){
 if(abs(UV.x)>.1)klappen(VERTEX,NORMAL,UV);
 // Nur die Tiefe im Schattenatlas ändert sich. Die Projektion auf die
 // Straße bleibt unter der Sonne an der Position der Reifenkontakte.
 VERTEX-=.159*(sonnenseite*mat3(MODEL_MATRIX));
}
