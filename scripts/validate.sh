#!/bin/bash
# ============================================
# validate.sh
# Valida que upgrade aplicou corretamente:
# - claude --version OK
# - 4 skills presentes em ~/.claude/skills/
# - cada SKILL.md tem frontmatter
# - servico systemd OU tmux session ativos
# ============================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

EXIT_CODE=0

# User real
TARGET_USER="${SUDO_USER:-$(whoami)}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
CLAUDE_DIR="$TARGET_HOME/.claude"

if [ ! -d "$CLAUDE_DIR" ]; then
  echo -e "${RED}[ERRO]${NC} $CLAUDE_DIR nao encontrado." >&2
  exit 1
fi

# 1. claude --version
echo -e "${YELLOW}[1/4]${NC} Rodando claude --version..."
if command -v claude &> /dev/null; then
  VER=$(claude --version 2>/dev/null | head -1 || echo "?")
  echo -e "${GREEN}  [OK]${NC} $VER"
else
  echo -e "${RED}  [ERRO]${NC} claude nao encontrado no PATH."
  EXIT_CODE=1
fi

# 2. Skills presentes em ~/.claude/skills/
echo -e "${YELLOW}[2/4]${NC} Verificando skills em $CLAUDE_DIR/skills/..."
EXPECTED_SKILLS=("gerar-proposta-comercial" "gerar-landing-page" "analisar-instagram-bmad" "criar-subagente")
for skill in "${EXPECTED_SKILLS[@]}"; do
  if [ -d "$CLAUDE_DIR/skills/$skill" ]; then
    echo -e "${GREEN}  [OK]${NC} $skill presente"
  else
    echo -e "${RED}  [ERRO]${NC} $skill FALTA"
    EXIT_CODE=1
  fi
done

# 3. Cada SKILL.md tem frontmatter YAML valido
echo -e "${YELLOW}[3/4]${NC} Verificando frontmatter dos SKILL.md..."
for skill in "${EXPECTED_SKILLS[@]}"; do
  SKILL_MD="$CLAUDE_DIR/skills/$skill/SKILL.md"
  if [ ! -f "$SKILL_MD" ]; then
    echo -e "${RED}  [ERRO]${NC} $SKILL_MD nao existe"
    EXIT_CODE=1
    continue
  fi
  if head -1 "$SKILL_MD" | grep -q '^---$'; then
    if grep -q '^name:' "$SKILL_MD" && grep -q '^description:' "$SKILL_MD"; then
      echo -e "${GREEN}  [OK]${NC} $skill: frontmatter OK"
    else
      echo -e "${YELLOW}  [AVISO]${NC} $skill: frontmatter sem name/description"
    fi
  else
    echo -e "${RED}  [ERRO]${NC} $skill: SKILL.md sem frontmatter (nao vai ativar)"
    EXIT_CODE=1
  fi
done

# 4. Status do agente (systemd OU tmux)
echo -e "${YELLOW}[4/4]${NC} Verificando agente em execucao..."
SERVICE_OK=false
if systemctl list-units --type=service --no-pager 2>/dev/null | grep -q naia-agent; then
  if systemctl is-active --quiet naia-agent.service; then
    UPTIME=$(systemctl show naia-agent.service -p ActiveEnterTimestamp --value | xargs -I {} date -d "{}" +'%H:%M:%S' 2>/dev/null || echo "ok")
    echo -e "${GREEN}  [OK]${NC} naia-agent.service ativo (since $UPTIME)"
    SERVICE_OK=true
  else
    echo -e "${YELLOW}  [AVISO]${NC} naia-agent.service inativo. Pode estar sob tmux."
  fi
fi

if ! $SERVICE_OK; then
  if sudo -u "$TARGET_USER" tmux has-session -t naia 2>/dev/null; then
    echo -e "${GREEN}  [OK]${NC} tmux session 'naia' ativa (user $TARGET_USER)"
    SERVICE_OK=true
  fi
fi

if ! $SERVICE_OK; then
  echo -e "${RED}  [ERRO]${NC} Nem systemd nem tmux 'naia' detectados. Reinicie o agente."
  EXIT_CODE=1
fi

# Resumo
echo
if [ $EXIT_CODE -eq 0 ]; then
  echo -e "${GREEN}========================================${NC}"
  echo -e "${GREEN}[VALIDACAO OK]${NC} Upgrade aplicado com sucesso."
  echo -e "${GREEN}========================================${NC}"
else
  echo -e "${YELLOW}========================================${NC}"
  echo -e "${YELLOW}[VALIDACAO COM AVISOS]${NC} Alguns checks falharam."
  echo -e "${YELLOW}Veja os avisos acima e consulte docs/TROUBLESHOOTING.md${NC}"
  echo -e "${YELLOW}========================================${NC}"
fi

exit $EXIT_CODE
