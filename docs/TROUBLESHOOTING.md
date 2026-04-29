# TROUBLESHOOTING — Erros Comuns no Upgrade

Guia de bolso pros erros mais comuns durante o upgrade. Sempre tenta as solucoes na ordem.

## Erro 1: Gateway nao sobe depois do restart

### Sintoma
```bash
systemctl status naia-agent
# Active: failed (Result: exit-code)
```

### Diagnostico
```bash
journalctl -u naia-agent -n 50 --no-pager
```

### Causas mais comuns

**1.1 — JSON invalido em `CLAUDE.md (sistema) e ~/.claude/skills/`**

Output do journalctl contem `SyntaxError: Unexpected token` ou `JSON parse error`.

Solucao:
```bash
# Validar JSON
jq . ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/

# Se nao valida, restaurar do backup
bash scripts/rollback.sh
```

**1.2 — Porta 18789 ja ocupada**

Output: `EADDRINUSE: address already in use`

Solucao:
```bash
# Descobrir quem esta usando
lsof -i :18789

# Matar processo orfao
kill -9 <PID>

# Reiniciar
systemctl restart naia-agent
```

**1.3 — Skill mal formada quebra o load**

Output: `Cannot load skill: <nome>`

Solucao:
```bash
# Editar CLAUDE.md (sistema) e ~/.claude/skills/ e desativar a skill problematica
jq '(.skills.entries[] | select(.name=="<nome>") | .enabled) = false' ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/ > /tmp/x && mv /tmp/x ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
systemctl restart naia-agent
```

## Erro 2: Skill conflita com skill ja instalada

### Sintoma
```
[ERRO] Skill gerar-proposta-comercial ja existe com conteudo diferente
```

### Solucao
O `install-skill.sh` ja resolve isso automaticamente (substitui pela versao mais recente). Mas se ficar inseguro:

```bash
# Backup manual da skill antiga
cp -rp ~/.claude/skills/gerar-proposta-comercial /root/skill-backup-$(date +%s)

# Forcar reinstalacao
rm -rf ~/.claude/skills/gerar-proposta-comercial
bash scripts/install-skill.sh gerar-proposta-comercial
```

## Erro 3: Config corrompido apos edicao

### Sintoma
```bash
jq . ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
# parse error: ... at line N, column M
```

### Solucao
```bash
# Restaurar do backup mais recente
LAST_BACKUP=$(cat ~/.claude-last-backup)
cp $LAST_BACKUP/CLAUDE.md (sistema) e ~/.claude/skills/ ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
systemctl restart naia-agent
```

## Erro 4: SSH cai durante o upgrade

### Sintoma
Conexao SSH morre no meio do `update.sh`.

### Solucao
Reconecta e roda de novo. O script e idempotente. Vai detectar o que ja foi feito e pular.

```bash
ssh root@IP_DA_VPS
cd /tmp/claude-update
bash scripts/update.sh
```

## Erro 5: Espaco em disco insuficiente

### Sintoma
```
No space left on device
```

### Solucao
```bash
df -h /
# Se /root estiver cheio, limpar backups antigos
ls -lh /root/claude-backup-*
# Manter so o ultimo
ls -dt /root/claude-backup-* | tail -n +2 | xargs rm -rf
```

## Erro 6: Skill instalou mas Naia nao reconhece

### Sintoma
Voce manda comando no Telegram, Naia responde mas nao executa a skill nova.

### Causas

**6.1 — Skill nao registrada em CLAUDE.md (sistema) e ~/.claude/skills/**
```bash
jq '.skills.entries[].name' ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
```

Se a skill nao aparecer:
```bash
bash scripts/install-skill.sh <nome-da-skill>
systemctl restart naia-agent
```

**6.2 — Skill desativada**
```bash
jq '.skills.entries[] | select(.name=="<nome>")' ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
# Se .enabled estiver false:
jq '(.skills.entries[] | select(.name=="<nome>") | .enabled) = true' ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/ > /tmp/x && mv /tmp/x ~/.claude/CLAUDE.md (sistema) e ~/.claude/skills/
systemctl restart naia-agent
```

**6.3 — Cache do gateway**
```bash
systemctl stop naia-agent
sleep 2
systemctl start naia-agent
```

## Erro 7: Telegram parou de responder apos upgrade

### Sintoma
Bot Telegram nao responde mais.

### Diagnostico
```bash
# Verificar se gateway esta rodando
systemctl status naia-agent

# Verificar se canal Telegram esta carregado
journalctl -u naia-agent | grep -i telegram | tail -20
```

### Solucao
```bash
# Verificar token do bot ainda esta no .env
grep TELEGRAM ~/.claude/.env

# Se tudo certo, restart
systemctl restart naia-agent

# Se ainda nao funciona, rollback
bash scripts/rollback.sh
```

## Erro 8: jq nao instalado

### Sintoma
```
scripts/install-skill.sh: line 47: jq: command not found
```

### Solucao
```bash
apt-get update && apt-get install -y jq
```

O `update.sh` ja instala isso automaticamente, mas se rodar scripts isolados pode dar.

## Erro 9: Permissoes erradas

### Sintoma
```
Permission denied
```

### Solucao
```bash
# Tem que rodar como root
sudo -i
cd /tmp/claude-update
bash scripts/update.sh
```

## Quando nada funciona

1. Roda rollback: `bash scripts/rollback.sh`
2. Confirma que voltou ao estado anterior: `systemctl status naia-agent`
3. Salva os logs: `journalctl -u naia-agent --since '1 hour ago' > /tmp/logs.txt`
4. Manda os logs + descricao do erro no grupo dos alunos
5. Espera ajuda. Nao tenta reinstalar do zero sem orientacao.

## Logs uteis

| Log | Comando |
|-----|---------|
| Upgrade | `tail -f /var/log/claude-upgrade.log` |
| Gateway | `journalctl -u naia-agent -f` |
| Sistema | `journalctl -xe` |
| Disk | `df -h` |
| Memoria | `free -h` |
| Processos | `top` |
