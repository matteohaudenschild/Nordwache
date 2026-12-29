// Fügt der lokalen Kopie der Windows-Exportvorlage Spielsymbol und Versionsinfos hinzu.
// Die unveränderte Godot-Vorlage bleibt getrennt vom Spiel.
#define UNICODE
#define _UNICODE
#include <windows.h>
#include <filesystem>
#include <iostream>
#include <string>
#include <vector>
namespace fs=std::filesystem;
struct Entry{
 LPCWSTR kind;
 std::wstring name;
 WORD code,lang;
 LPCWSTR resource() const {return code?MAKEINTRESOURCE(code):name.c_str();}
};
std::vector<Entry> list;
BOOL CALLBACK language(HMODULE,LPCWSTR type,LPCWSTR name,WORD lang,LONG_PTR){
 if(IS_INTRESOURCE(name))list.push_back({type,L"",LOWORD((ULONG_PTR)name),lang});
 else list.push_back({type,name,0,lang});
 return TRUE;
}
BOOL CALLBACK element(HMODULE module,LPCWSTR type,LPWSTR name,LONG_PTR){
 EnumResourceLanguages(module,type,name,language,0);return TRUE;
}
std::vector<Entry> items(HMODULE module){
 list.clear();
 for(auto kind:{RT_ICON,RT_GROUP_ICON,RT_VERSION})EnumResourceNames(module,kind,element,0);
 return list;
}
int wmain(int argc,wchar_t**argv){
 if(argc!=3)return 1;
 fs::path src=fs::absolute(argv[1]);
 fs::path dir=fs::absolute(argv[2]);
 if(src.filename()!=L"godot.windows.template_release.x86_64.exe" || !fs::exists(src))return 2;
 fs::create_directories(dir);
 auto dst=dir/L"Nordwache.template.exe";
 fs::copy_file(src,dst,fs::copy_options::overwrite_existing);
 auto base=LoadLibraryExW(dst.c_str(),nullptr,LOAD_LIBRARY_AS_DATAFILE);
 if(!base)return 3;
 auto old=items(base);
 FreeLibrary(base);
 HMODULE self=GetModuleHandleW(nullptr);
 auto fresh=items(self);
 if(fresh.size()<3)return 4;
 HANDLE edit=BeginUpdateResourceW(dst.c_str(),FALSE);
 if(!edit)return 5;
 bool ok=true;
 for(auto &e:old)ok&=!!UpdateResourceW(edit,e.kind,e.resource(),e.lang,nullptr,0);
 for(auto &e:fresh){
  HRSRC info=FindResourceExW(self,e.kind,e.resource(),e.lang);
  auto bytes=LockResource(LoadResource(self,info));
  DWORD count=SizeofResource(self,info);
  if(!bytes||!count){ok=false;break;}
  ok&=!!UpdateResourceW(edit,e.kind,e.resource(),e.lang,bytes,count);
 }
 if(!EndUpdateResourceW(edit,ok?FALSE:TRUE) || !ok)return 6;
 std::cout<<"Sicherheit Nord Simulator – Symbol und Versionsangaben fertig.\n";
 return 0;
}
