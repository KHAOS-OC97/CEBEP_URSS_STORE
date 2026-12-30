# CEBEP URSS Alt+Tab x64

Esta integração adapta o projeto Whisk (Arunjay Agrawal, licença MIT) para **Windows x64 nativo (Intel/AMD)** e oferece instalação, abertura, desinstalação e código-fonte no cartão Essenciais da CEBEP Store.

## Build e validação

O workflow `.github/workflows/compilar-alttab-x64.yml`:

- Executa em runner Windows 2025 x64 com MSVC.
- Fixa um commit upstream para builds reproduzíveis.
- Converte apenas a cópia de build do manifesto ARM64 para AMD64.
- Configura o linker MSVC x64 e o CRT estático.
- Executa testes `whisk-core` para `x86_64-pc-windows-msvc`.
- Compila Whisk e o helper de testes Windows.
- Verifica MZ, assinatura PE, máquina `0x8664` e PE32+.
- Executa `--version`, `--dump-windows` e um teste de inicialização/encerramento em modo demo.
- Valida a sintaxe dos scripts PowerShell da CEBEP.
- Gera ZIP, licença MIT, aviso de terceiros e checksum SHA-256.
- Publica uma prerelease na tag fixa `alttab-x64-latest` somente quando o workflow é iniciado manualmente na branch `main`.

## Instalação na CEBEP Store

O módulo `CEBEP-Whisk.ps1` é carregado pelo script principal. Na aba **Essenciais**, o cartão **CEBEP URSS ALT+TAB** oferece:

- **Instalar:** consulta a prerelease fixa, baixa ZIP e checksum, valida SHA-256 e PE x64 antes de instalar em `%LOCALAPPDATA%\CEBEP\URSS-ALT-TAB`.
- **Abrir:** inicia a aplicação se ela ainda não estiver em execução.
- **Desinstalar:** envia o comando de encerramento, remove o processo da instalação, o atalho do menu Iniciar e os arquivos instalados.
- **Código-fonte:** abre esta documentação e o repositório.

A instalação não exige administrador. A build é recusada em Windows ARM64; o pacote é destinado a Windows 10/11 x64 em Intel/AMD.

## Estado de compatibilidade

Um build nativo x64 e smoke tests não garantem funcionamento perfeito em todos os computadores. Antes de chamar a versão de estável, testar em hardware real: hook global Alt+Tab, alternância e ativação de janelas, prévias DWM, vários monitores, jogos em tela cheia, desktop remoto, suspensão/retorno, bandeja e encerramento.

A primeira publicação é uma **prerelease de validação**. O upstream declara que o aplicativo está em fase inicial e foi validado pelo autor em hardware ARM64; a porta x64 ainda precisa de validação em máquinas Intel/AMD.

## Licença

Whisk por Arunjay Agrawal, MIT. A licença original e o aviso de terceiros acompanham cada pacote. O CEBEP não reivindica autoria do projeto upstream.
