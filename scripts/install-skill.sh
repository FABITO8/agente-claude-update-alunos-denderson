#!/bin/bash
# ============================================
# install-skill.sh
# Instala uma skill do Claude Code em ~/.claude/skills/
# Idempotente: pula se ja existir; atualiza se diff
# Uso: bash install-skill.sh <nome-da-skill>
# ============================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

SKILL_NAME="${1:-}"

if [ -z "$SKILL_NAME" ]; then
  echo -e "${RED}[ERRO]${NC} Uso: $0 <nome-da-skill>" >&2
  exit 1
fi

# Detectar HOME do user real (mesmo quando rodando via sudo)
TARGET_USER="${SUDO_USER:-$(whoami)}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
CLAUDE_DIR="$TARGET_HOME/.claude"

if [ ! -d "$CLAUDE_DIR" ]; then
  echo -e "${RED}[ERRO]${NC} $CLAUDE_DIR nao encontrado. Claude Code nao instalado nesse user." >&2
  exit 1
fi

# Onde estao as skills fontes
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
SKILL_SOURCE="$REPO_ROOT/skills/$SKILL_NAME"
SKILL_DEST="$CLAUDE_DIR/skills/$SKILL_NAME"

if [ ! -d "$SKILL_SOURCE" ]; then
  echo -e "${YELLOW}[AVISO]${NC} Skill fonte nao encontrada em $SKILL_SOURCE."
  echo -e "${YELLOW}[AVISO]${NC} Pulando instalacao de $SKILL_NAME."
  exit 0
fi

# Garantir que diretorio skills/ existe
mkdir -p "$CLAUDE_DIR/skills"
chown -R "$TARGET_USER":"$TARGET_USER" "$CLAUDE_DIR/skills" 2>/dev/null || true

# Idempotencia: se ja existe e diff vazio, pula
if [ -d "$SKILL_DEST" ]; then
  if diff -rq "$SKILL_SOURCE" "$SKILL_DEST" > /dev/null 2>&1; then
    echo -e "${GREEN}[OK]${NC} Skill $SKILL_NAME ja esta na versao mais recente em $SKILL_DEST."
    exit 0
  else
    echo -e "${YELLOW}[INFO]${NC} Skill $SKILL_NAME tem diferencas. Atualizando..."
    rm -rf "$SKILL_DEST"
  fi
fi

# Copiar
cp -rp "$SKILL_SOURCE" "$SKILL_DEST"
chown -R "$TARGET_USER":"$TARGET_USER" "$SKILL_DEST" 2>/dev/null || true
echo -e "${GREEN}[OK]${NC} Skill $SKILL_NAME copiada pra $SKILL_DEST"

# Claude Code descobre skills automaticamente lendo ~/.claude/skills/*/SKILL.md
# Nao tem JSON central que precise editar. So precisa garantir que o SKILL.md
# tem o frontmatter correto (name + description).
if [ ! -f "$SKILL_DEST/SKILL.md" ]; then
  echo -e "${YELLOW}[AVISO]${NC} $SKILL_DEST/SKILL.md nao encontrado. Skill pode nao ativar." >&2
fi

echo -e "${GREEN}[OK]${NC} Skill $SKILL_NAME instalada. Vai ativar quando o agente reler o ~/.claude/skills/."
exit 0
