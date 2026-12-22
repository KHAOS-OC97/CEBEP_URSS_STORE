# CEBEP | URSS Store

Utilitário para Windows 10/11 x64: runtimes para jogos, limpeza, monitoramento e ferramentas.
Interface em português, English e русский (parte das mensagens e descrições ainda está só em português).

*Windows utility: game runtimes, cleanup, monitoring and tools.*

## Usar
Baixe `CEBEP-URSS-Store.exe` em **Releases**. Ele não é assinado, então o SmartScreen pode avisar.
O idioma é trocado em **Ferramentas** e vale na próxima abertura.

## Compilar (Linux ou WSL)
```bash
sudo apt install gcc binutils python3-pil fonts-dejavu-core
python3 build.py
```
- `CEBEP-URSS-Store.ps1`: o aplicativo (UTF-8 com BOM)
- `src/launcher.c`: extrai o script para `%LOCALAPPDATA%` e o executa
- `build.py`: gera o ícone e o EXE

## Avisos
- Projeto em desenvolvimento, sem testes completos no Windows. Use por sua conta e risco.
- Trocar DLLs em jogos pode quebrá-los ou levar a banimento por anti-cheat.
- Fontes dos componentes em `FONTES.txt`. Cada componente tem sua própria licença.
- Sem vínculo com Microsoft, NVIDIA, AMD, Intel ou Rockstar.

## Segurança e atualizações
Veja `SEGURANCA.md` e `assinar.ps1`.
