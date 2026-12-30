#pragma once
#include <string>
#include <vector>
// Maße in Vielfachen des Tastenrasters. Die Zwischenräume belegen nur
// Platz, die leere Beschriftung der Leertaste erzeugt eine echte Kappe.
namespace Tasten {
struct Key {
 std::wstring name;
 float u=1.f;
 Key(const wchar_t* a,float w=1.f):name(a),u(w){}
};
const std::vector<std::vector<Key>> rows={
 {L"Esc",{L"",1},L"F1",L"F2",L"F3",L"F4",{L"",.5f},L"F5",L"F6",L"F7",L"F8",{L"",.5f},L"F9",L"F10",L"F11",L"F12",{L"",.5f},L"Druck",L"Roll",L"Pause"},
 {L"^",L"1",L"2",L"3",L"4",L"5",L"6",L"7",L"8",L"9",L"0",L"ß",L"´",{L"←",2},{L"",.5f},L"Einfg",L"Pos1",L"Bild+"},
 {{L"Tab",1.5f},L"Q",L"W",L"E",L"R",L"T",L"Z",L"U",L"I",L"O",L"P",L"Ü",L"+",{L"↵",1.5f},{L"",.5f},L"Entf",L"Ende",L"Bild-"},
 {{L"Fest",1.75f},L"A",L"S",L"D",L"F",L"G",L"H",L"J",L"K",L"L",L"Ö",L"Ä",L"#",{L" ",1.25f}},
 {{L"⇧",1.25f},L"<",L"Y",L"X",L"C",L"V",L"B",L"N",L"M",L",",L".",L"-",{L"⇧",2.75f},{L"",1.5f},L"↑"},
 {{L"Strg",1.25f},{L"Fn",1.25f},{L"Alt",1.25f},{L" ",6.25f},{L"Alt Gr",1.25f},{L"Fn",1.25f},{L"Menü",1.25f},{L"Strg",1.25f},{L"",.5f},L"←",L"↓",L"→"}
};
constexpr float w=18.5f,h=6.5f;
template<class F> void each(F f){
 for(unsigned r=0;r<rows.size();r++){
  float u=0;
  for(const Key& k:rows[r]){
   if(!k.name.empty())f(u,r==0?0.f:r+.5f,k.u,k.name);
   u+=k.u;
  }
 }
}
}
