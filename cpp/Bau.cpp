#include "Viertel.hpp"
#include "Raumlicht.hpp"
#include "Lichter.hpp"
#include "Moebel.hpp"
#include "Fernsicht.hpp"
#include "Lichtplan.hpp"
#include "Fernwagen.hpp"
#include "Belag.hpp"
#include "Personen.hpp"
#include "Ausruestung.hpp"
#include "Klang.hpp"
#include "Spielgeraete.hpp"

int main(){
 model("botschaft");
 rotunda();reception();forecourt();
 streets();foliage();district();vehicles();
 people();handset();details();EG::build();
 model("laternen");
 for(float x:{4.57f,6.43f})panel({x,2.822f,12.5f},X*.943,Y*.886,C(1,.72,.44,.17),"schein");
 panel({7,.052,2.28},X*11.6,-Z*8.01,C(.98,.65,.31,.288),"lichtkegel");
 panel({17.74,.055,12.22},X*9.19,-Z*9.85,C(.87,.75,.43,.215),"lichtkegel");
 panel({1.54f,1.29f,12.521f},X*5.1,Y*3.67,C(.99,.74,.36,.19),"lichtkegel");
 Stadtgruen::build();
 Moebel::build();
 Lichtplan::build();
 Belag::bake();
 Raumlicht::compute();
 Fernsicht::build();
 Fernwagen::build();
 saveWorld("art/stadt.nord");
 Klang::clips();
}
