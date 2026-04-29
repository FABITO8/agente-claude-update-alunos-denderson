#!/bin/bash
# ============================================
# backup-config.sh
# Backup completo do ~/.claude/ + .env do agente
# Antes de qualquer alteracao
# ============================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

TIMESTAMP=$(date +'%Y%m%d-%H%M%S')
BACKUP_DIR="/root/claude-agent-backup-$TIMESTAMP"

# User real (mesmo via sudo)
TARGET_USER="${SUDO_USER:-$(whoami)}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
CLAUDE_DIR="$TARGET_HOME/.claude"

mkdir -p "$BACKUP_DIR"

if [ ! -d "$CLAUDE_DIR" ]; then
  echo -e "${RED}[ERRO]${NC} $CLAUDE_DIR nao encontrado." >&2
  exit 1
fi

echo -e "${GREEN}[INFO]${NC} Fazendo backup de $CLAUDE_DIR pra $BACKUP_DIR..."

# 1. ~/.claude/ inteiro (skills, agents, settings, history, knowledge, memory)
cp -rp "$CLAUDE_DIR" "$BACKUP_DIR/.claude"
echo "  ~/.claude/ salvo"

# 2. CLAUDE.md (system prompt do agente — pode estar em varios lugares)
for path in \
  "$TARGET_HOME/.claude/CLAUDE.md" \
  "$TARGET_HOME/CLAUDE.md" \
  "/opt/naia-agent/CLAUDE.md"; do
  if [ -f "$path" ]; then
    cp -p "$path" "$BACKUP_DIR/CLAUDE.md.$(echo "$path" | tr '/' '_')"
    echo "  CLAUDE.md de $path salvo"
  fi
done

# 3. .env do agente (varios lugares possiveis)
for env_path in \
  "/opt/naia-agent/.env" \
  "$TARGET_HOME/.naia/.env" \
  "$TARGET_HOME/.naia-agent/.env"; do
  if [ -f "$env_path" ]; then
    cp -p "$env_path" "$BACKUP_DIR/$(echo "$env_path" | tr '/' '_').env"
    echo "  .env de $env_path salvo"
  fi
done

# 4. Diretorio /opt/naia-agent/ (codigo + memory + knowledge)
if [ -d /opt/naia-agent ]; then
  cp -rp /opt/naia-agent "$BACKUP_DIR/opt-naia-agent"
  echo "  /opt/naia-agent/ salvo"
fi

# 5. Versao
CLAUDE_VER="unknown"
if command -v claude &> /dev/null; then
  CLAUDE_VER=$(claude --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "unknown")
fi
echo "$CLAUDE_VER" > "$BACKUP_DIR/version.txt"

# 6. Metadata
cat > "$BACKUP_DIR/metadata.json" <<EOF
{
  "timestamp": "$TIMESTAMP",
  "claude_home": "$CLAUDE_DIR",
  "claude_code_version": "$CLAUDE_VER",
  "hostname": "$(hostname)",
  "target_user": "$TARGET_USER",
  "backup_size_mb": $(du -sm "$BACKUP_DIR" | cut -f1)
}
EOF

# 7. Salvar caminho do backup mais recente (pra rollback usar)
echo "$BACKUP_DIR" > /root/.claude-agent-last-backup

echo -e "${GREEN}[OK]${NC} Backup completo em $BACKUP_DIR"
echo -e "${GREEN}[OK]${NC} Tamanho: $(du -sh "$BACKUP_DIR" | cut -f1)"

# Output final pra script chamador capturar
echo "$BACKUP_DIR"
