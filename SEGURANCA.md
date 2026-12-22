# Segurança
- Atualização: manifesto assinado (RSA 3072 + SHA-512), hash SHA-512 do script, sem aceitar versão igual ou anterior. Verificado ao baixar e a cada abertura.
- Transporte: HTTPS/TLS 1.2 do Windows. DH e PFS vêm do TLS; não há criptografia própria.
- Restrições: sem instalar em raiz de unidade, Windows, rede ou pastas amplas; limpeza só nas pastas listadas. Bloqueios em `bloqueios.log`.
- Limites: não protege contra malware já rodando com o mesmo usuário nem contra roubo da chave privada. Não há login nem perfis de usuário. Outras ações (Downloads, desinstalar, inicialização) dependem de confirmação.
