#!/bin/bash
# ============================================
# Claude Code Agent Upgrade — alunos.denderson
# Atualiza agente Claude Code (Tmux) pra versao Naia/Avalanche
# Idempotente: pode rodar varias vezes sem quebrar
# ============================================

set -e

# Cores
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log() {
  echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a /var/log/claude-agent-upgrade.log
}

warn() {
  echo -e "${YELLOW}[AVISO]${NC} $1" | tee -a /var/log/claude-agent-upgrade.log
}

err() {
  echo -e "${RED}[ERRO]${NC} $1" | tee -a /var/log/claude-agent-upgrade.log
  exit 1
}

# Configuracao
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
SKILLS=("gerar-proposta-comercial" "gerar-landing-page" "analisar-instagram-bmad" "criar-subagente")

mkdir -p /var/log
touch /var/log/claude-agent-upgrade.log

log "=========================================="
log "Claude Agent Upgrade pra Naia/Avalanche"
log "=========================================="

# Pre-checks
if [ "$(id -u)" -ne 0 ]; then
  err "Esse script precisa rodar como root (ou via sudo)."
fi

if ! command -v claude &> /dev/null; then
  err "Claude Code CLI nao encontrado. Instale antes (npm i -g @anthropic-ai/claude-code) ou use o setup completo de zero."
fi

# Passo 1: Detectar versao
log "Passo 1/5: Detectando versao atual do Claude Code..."
bash "$SCRIPT_DIR/detect-version.sh" || err "Falha ao detectar versao"

# Passo 2: Backup
log "Passo 2/5: Fazendo backup completo do ~/.claude/..."
BACKUP_PATH=$(bash "$SCRIPT_DIR/backup-config.sh" | tail -1)
log "Backup salvo em: $BACKUP_PATH"

# Passo 3: Aplicar skills (idempotente)
log "Passo 3/5: Instalando ${#SKILLS[@]} skills novas..."
for skill in "${SKILLS[@]}"; do
  log "  Instalando skill: $skill"
  bash "$SCRIPT_DIR/install-skill.sh" "$skill" || warn "Skill $skill ja existia ou falhou. Continuando..."
done

# Passo 4: Restart do agente
log "Passo 4/5: Reiniciando o agente Claude..."
if systemctl list-units --type=service --no-pager 2>/dev/null | grep -q naia-agent; then
  systemctl restart naia-agent.service
  log "  naia-agent.service reiniciado via systemctl"
elif sudo -u "${SUDO_USER:-naia}" tmux has-session -t naia 2>/dev/null; then
  sudo -u "${SUDO_USER:-naia}" tmux kill-session -t naia
  log "  tmux session 'naia' encerrada (supervise.sh sobe de novo em segundos)"
else
  warn "Nem systemd nem tmux 'naia' encontrados. Reinicie o agente manualmente."
fi
sleep 5

# Passo 5: Validar
log "Passo 5/5: Validando upgrade..."
bash "$SCRIPT_DIR/validate.sh" || warn "Validacao retornou avisos. Verificar manualmente."

log "=========================================="
log "Upgrade concluido com sucesso."
log "Backup em: $BACKUP_PATH"
log "Skills instaladas em ~/.claude/skills/: ${SKILLS[*]}"
log "Pra rollback: bash $SCRIPT_DIR/rollback.sh"
log "=========================================="
