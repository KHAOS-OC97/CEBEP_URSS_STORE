"""Gera assets e o EXE. Requer: Python 3, Pillow, gcc + GNU binutils (Linux/WSL). Uso: python3 build.py"""
import struct, subprocess, math, os
from PIL import Image, ImageDraw, ImageFont
os.chdir(os.path.dirname(os.path.abspath(__file__)))
RED,DARK,GOLD,IVORY=(151,25,39),(20,9,12),(214,170,92),(244,239,232)
def font(s): return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',s)
def star(d,x,y,r,c): d.polygon([(x+(r if i%2==0 else r*.4)*math.sin(i*math.pi/5),y-(r if i%2==0 else r*.4)*math.cos(i*math.pi/5)) for i in range(10)],fill=c)

i=Image.new('RGBA',(256,256),RED+(255,)); d=ImageDraw.Draw(i); d.rectangle((8,8,247,247),outline=GOLD,width=8); star(d,128,136,100,GOLD)
i.save('assets/icon.ico',sizes=[(16,16),(32,32),(48,48),(256,256)])

# ---- PE x64 ----
imports={'kernel32.dll':['GetEnvironmentVariableW','CreateDirectoryW','CreateFileW','WriteFile','CloseHandle','GetLastError','GetTickCount','GetSystemDirectoryW','CreateProcessW','ExitProcess'],'user32.dll':['MessageBoxW']}
BASE=0x140000000; TEXT=0x1000; IDATA=0x3000; BSS=0x4000; RSRC=0x8000
# .idata
desc=20*(len(imports)+1); blob=bytearray(desc); syms={}
def add(x):
    while len(blob)%8: blob.append(0)
    o=len(blob); blob.extend(x); return o
for k,(dll,fns) in enumerate(imports.items()):
    names=[add(b'\0\0'+f.encode()+b'\0') for f in fns]
    tbl=b''.join(struct.pack('<Q',IDATA+n) for n in names)+bytes(8)
    ilt=add(tbl); iat=add(tbl); nm=add(dll.encode()+b'\0')
    struct.pack_into('<5I',blob,20*k,IDATA+ilt,0,0,IDATA+nm,IDATA+iat)
    for j,f in enumerate(fns): syms['imp_'+f]=BASE+IDATA+iat+8*j
# .rsrc: ícone
ico=open('assets/icon.ico','rb').read(); n=struct.unpack_from('<H',ico,4)[0]
icons=[]; grp=struct.pack('<3H',0,1,n)
for k in range(n):
    e=ico[6+16*k:22+16*k]; size,off=struct.unpack_from('<II',e,8)
    icons.append((k+1,ico[off:off+size])); grp+=e[:12]+struct.pack('<H',k+1)
tree={3:dict(icons),14:{1:grp}}
rs=bytearray()
def node(x):
    o=len(rs)
    if isinstance(x,bytes):
        rs.extend(struct.pack('<4I',RSRC+o+16,len(x),0,0)+x+bytes(-len(x)%8)); return o
    rs.extend(struct.pack('<IIHHHH',0,0,0,0,0,len(x))+bytes(8*len(x)))
    for j,(key,v) in enumerate(sorted(x.items())):
        c=node(v); struct.pack_into('<II',rs,o+16+8*j,key,c|(0 if isinstance(v,bytes) else 0x80000000))
    return o
node({t:{i:{1046:v} for i,v in m.items()} for t,m in tree.items()})
al=lambda v,a:(v+a-1)//a*a
ps=open('CEBEP-URSS-Store.ps1','rb').read(); PAY=RSRC+al(len(rs),0x1000); pay=ps+ico
syms.update(pay_ps=BASE+PAY,len_ps=len(ps),pay_ico=BASE+PAY+len(ps),len_ico=len(ico))
subprocess.run('gcc -c -Os -ffreestanding -fno-pic -mcmodel=large -fshort-wchar -fno-stack-protector -fno-asynchronous-unwind-tables -fcf-protection=none -mno-red-zone -fno-builtin -fno-tree-loop-distribute-patterns src/launcher.c -o l.o',shell=True,check=True)
open('l.ld','w').write(f'ENTRY(start) SECTIONS {{ . = {BASE+TEXT:#x}; .text : {{ *(.text*) *(.rodata*) }} . = {BASE+BSS:#x}; .bss : {{ *(.data*) *(.bss*) *(COMMON) }} }}')
subprocess.run(['ld','-nostdlib','-T','l.ld','l.o','-o','l.elf']+[f'--defsym={k}={v:#x}' for k,v in syms.items()],check=True)
subprocess.run(['objcopy','-O','binary','-j','.text','l.elf','l.bin'],check=True)
code=open('l.bin','rb').read(); assert len(code)<0x2000
entry=int([l for l in subprocess.check_output(['nm','l.elf'],text=True).splitlines() if l.endswith(' start')][0].split()[0],16)-BASE
secs=[(b'.text',TEXT,code,0x2000,0x60000020),(b'.idata',IDATA,bytes(blob),0x1000,0xC0000040),(b'.bss',BSS,b'',0x4000,0xC0000080),(b'.rsrc',RSRC,bytes(rs),len(rs),0x40000040),(b'.pay',PAY,pay,len(pay),0x40000040)]
raw=0x400; head=b''; body=b''
for name,va,data,vs,fl in secs:
    rl=al(len(data),0x200); head+=struct.pack('<8s6I2HI',name,vs,va,rl,raw if rl else 0,0,0,0,0,fl); body+=data.ljust(rl,b'\0'); raw+=rl
dirs=[(0,0)]*16; dirs[1]=(IDATA,desc); dirs[2]=(RSRC,len(rs))
opt=struct.pack('<HBBIIIIIQIIHHHHHHIIIIHHQQQQII',0x20B,2,42,0x2000,0x2000,0x4000,entry,TEXT,BASE,0x1000,0x200,6,0,0,0,6,0,0,al(PAY+len(pay),0x1000),0x400,0,2,0x8100,0x100000,0x1000,0x100000,0x1000,0,16)+b''.join(struct.pack('<II',*x) for x in dirs)
pe=b'MZ'.ljust(60,b'\0')+struct.pack('<I',64)+b'PE\0\0'+struct.pack('<HHIIIHH',0x8664,len(secs),0,0,0,len(opt),0x23)+opt+head
open('CEBEP-URSS-Store.exe','wb').write(pe.ljust(0x400,b'\0')+body)
for f in ('l.o','l.ld','l.elf','l.bin'): os.remove(f)
