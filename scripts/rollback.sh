#!/bin/bash
# ============================================
# rollback.sh
# Restaura backup mais recente do Claude agent
# 5 passos: stop → restore .claude/ → restore CLAUDE.md → restore .env → start
# ============================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

BACKUP_DIR=""

# Determinar backup
if [ -n "${1:-}" ]; then
  BACKUP_DIR="$1"
elif [ -f /root/.claude-agent-last-backup ]; then
  BACKUP_DIR=$(cat /root/.claude-agent-last-backup)
else
  BACKUP_DIR=$(ls -td /root/claude-agent-backup-* 2>/dev/null | head -1 || echo "")
fi

if [ -z "$BACKUP_DIR" ] || [ ! -d "$BACKUP_DIR" ]; then
  echo -e "${RED}[ERRO]${NC} Nenhum backup encontrado em /root/claude-agent-backup-*" >&2
  echo -e "${RED}[ERRO]${NC} Uso: $0 [caminho-do-backup]" >&2
  exit 1
fi

# User real
TARGET_USER="${SUDO_USER:-$(whoami)}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
CLAUDE_DIR="$TARGET_HOME/.claude"

if [ -f "$BACKUP_DIR/metadata.json" ] && command -v jq &>/dev/null; then
  CLAUDE_DIR=$(jq -r '.claude_home' "$BACKUP_DIR/metadata.json" 2>/dev/null || echo "$CLAUDE_DIR")
fi

echo -e "${GREEN}[INFO]${NC} Rollback usando $BACKUP_DIR"
echo -e "${GREEN}[INFO]${NC} Restaurando pra $CLAUDE_DIR"

# PASSO 1: Parar agente
echo -e "${YELLOW}[1/5]${NC} Parando agente..."
if systemctl list-units --type=service --no-pager 2>/dev/null | grep -q naia-agent; then
  systemctl stop naia-agent.service || true
  sleep 2
fi
sudo -u "$TARGET_USER" tmux kill-session -t naia 2>/dev/null || true

# PASSO 2: Restaurar ~/.claude/
echo -e "${YELLOW}[2/5]${NC} Restaurando ~/.claude/..."
if [ -d "$BACKUP_DIR/.claude" ]; then
  rm -rf "${CLAUDE_DIR}.tmp" 2>/dev/null || true
  mv "$CLAUDE_DIR" "${CLAUDE_DIR}.tmp.$(date +%s)" 2>/dev/null || true
  cp -rp "$BACKUP_DIR/.claude" "$CLAUDE_DIR"
  chown -R "$TARGET_USER":"$TARGET_USER" "$CLAUDE_DIR" 2>/dev/null || true
  echo -e "${GREEN}  [OK]${NC} ~/.claude/ restaurado"
fi

# PASSO 3: Restaurar CLAUDE.md (system prompts)
echo -e "${YELLOW}[3/5]${NC} Restaurando CLAUDE.md (system prompts)..."
for backup_md in "$BACKUP_DIR"/CLAUDE.md.*; do
  [ -f "$backup_md" ] || continue
  orig_path=$(basename "$backup_md" | sed 's/^CLAUDE.md\.//;s/_/\//g')
  cp -p "$backup_md" "$orig_path" && echo -e "${GREEN}  [OK]${NC} $orig_path restaurado" || true
done

# PASSO 4: Restaurar .env
echo -e "${YELLOW}[4/5]${NC} Restaurando .env do agente..."
for env_backup in "$BACKUP_DIR"/_*.env; do
  [ -f "$env_backup" ] || continue
  orig_env=$(basename "$env_backup" .env | tr '_' '/')
  cp -p "$env_backup" "$orig_env" && echo -e "${GREEN}  [OK]${NC} $orig_env restaurado" || true
done

# Restaurar /opt/naia-agent se backup tem
if [ -d "$BACKUP_DIR/opt-naia-agent" ]; then
  rm -rf /opt/naia-agent.preupgrade 2>/dev/null || true
  mv /opt/naia-agent /opt/naia-agent.preupgrade 2>/dev/null || true
  cp -rp "$BACKUP_DIR/opt-naia-agent" /opt/naia-agent
  echo -e "${GREEN}  [OK]${NC} /opt/naia-agent/ restaurado"
fi

# PASSO 5: Subir agente
echo -e "${YELLOW}[5/5]${NC} Subindo agente novamente..."
if systemctl list-units --type=service --no-pager 2>/dev/null | grep -q naia-agent; then
  systemctl start naia-agent.service
  sleep 4
  if systemctl is-active --quiet naia-agent.service; then
    echo -e "${GREEN}  [OK]${NC} naia-agent.service ativo"
  else
    echo -e "${RED}  [ERRO]${NC} servico nao subiu. Veja: journalctl -u naia-agent -n 50" >&2
    exit 1
  fi
else
  echo -e "${YELLOW}  [AVISO]${NC} Nenhum service systemd. Reerga o supervise.sh / tmux manualmente."
fi

echo
echo -e "${GREEN}[OK]${NC} Rollback concluido. Estado restaurado de $BACKUP_DIR"
echo "Pra reaplicar o upgrade: bash scripts/update.sh"
