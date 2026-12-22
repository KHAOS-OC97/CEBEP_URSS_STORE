/* Extrai o app embutido para %LOCALAPPDATA% e o abre sem console. */
typedef unsigned short W; typedef unsigned int D; typedef void* H;
#define API __attribute__((ms_abi))
extern API D (*imp_GetEnvironmentVariableW)(const W*,W*,D);
extern API int (*imp_CreateDirectoryW)(const W*,H);
extern API H (*imp_CreateFileW)(const W*,D,D,H,D,D,H);
extern API int (*imp_WriteFile)(H,const void*,D,D*,H);
extern API int (*imp_CloseHandle)(H);
extern API D (*imp_GetLastError)(void);
extern API D (*imp_GetTickCount)(void);
extern char pay_ps[],len_ps[],pay_ico[],len_ico[];
extern API D (*imp_GetSystemDirectoryW)(W*,D);
extern API int (*imp_CreateProcessW)(const W*,W*,H,H,int,D,H,const W*,H,H);
extern API void (*imp_ExitProcess)(D);
extern API int (*imp_MessageBoxW)(H,const W*,const W*,D);
static void cat(W*d,const W*s){while(*d)d++;while((*d++=*s++));}
static W dir[1024],script[1100],icon[1100],ps[600],cmd[2048];
static struct { D cb; char pad[100]; } si; static H pi[3];
static void fail(const W*m){imp_MessageBoxW(0,m,u"CEBEP",16); imp_ExitProcess(1);}
static int save(const W*path,const char*data,D len){
  H f=imp_CreateFileW(path,0x40000000,1,0,2,0x80,0); D w=0;
  if(f==(H)-1) return 0;
  int ok=imp_WriteFile(f,data,len,&w,0) && w==len;
  imp_CloseHandle(f); return ok;
}
static void num(W*d,D v){ W t[12]; int i=11; t[i]=0; do{t[--i]=u'0'+v%10; v/=10;}while(v); cat(d,t+i); }
void start(void){
  __asm__("and $-16,%rsp");
  D n=imp_GetEnvironmentVariableW(u"LOCALAPPDATA",dir,800);
  if(!n || n>=800) fail(u"LOCALAPPDATA não encontrado.");
  cat(dir,u"\\CEBEP-URSS-Store-app"); imp_CreateDirectoryW(dir,0);
  cat(script,dir); cat(script,u"\\CEBEP-URSS-Store.ps1");
  if(!save(script,pay_ps,(D)(unsigned long long)len_ps)){
    /* arquivo preso ou somente leitura: usa um nome novo */
    script[0]=0; cat(script,dir); cat(script,u"\\CEBEP-"); num(script,imp_GetTickCount()); cat(script,u".ps1");
    if(!save(script,pay_ps,(D)(unsigned long long)len_ps)){
      static W msg[300]; D code=imp_GetLastError();
      cat(msg,u"Não foi possível extrair o aplicativo (erro "); num(msg,code); cat(msg,u"). Verifique se o antivírus bloqueou o arquivo em %LOCALAPPDATA%\\CEBEP-URSS-Store-app."); fail(msg);
    }
  }
  /* o ícone pode estar em uso por outra janela aberta: não é erro */
  cat(icon,dir); cat(icon,u"\\assets"); imp_CreateDirectoryW(icon,0); cat(icon,u"\\icon.ico"); save(icon,pay_ico,(D)(unsigned long long)len_ico);
  imp_GetSystemDirectoryW(ps,400); cat(ps,u"\\WindowsPowerShell\\v1.0\\powershell.exe");
  cat(cmd,u"\""); cat(cmd,ps); cat(cmd,u"\" -NoProfile -ExecutionPolicy Bypass -STA -File \""); cat(cmd,script); cat(cmd,u"\"");
  si.cb=104;
  if(!imp_CreateProcessW(ps,cmd,0,0,0,0x08000000,0,0,&si,pi)){imp_MessageBoxW(0,u"Não foi possível iniciar o PowerShell.",u"CEBEP",16); imp_ExitProcess(1);}
  imp_ExitProcess(0);
}
