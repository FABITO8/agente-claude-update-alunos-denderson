#!/bin/bash
# ============================================
# detect-version.sh
# Detecta versao do Claude Code CLI na VPS
# ============================================

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

VERSION=""
INSTALL_PATH=""

# Tentativa 1: claude --version
if command -v claude &> /dev/null; then
  VERSION=$(claude --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "")
  INSTALL_PATH=$(command -v claude)
fi

# Tentativa 2: ler ~/.claude/version
if [ -z "$VERSION" ] && [ -f "$HOME/.claude/version" ]; then
  VERSION=$(cat "$HOME/.claude/version" | tr -d '[:space:]')
  INSTALL_PATH="$HOME/.claude"
fi

# Tentativa 3: existencia do diretorio ~/.claude (sem versao)
if [ -z "$VERSION" ] && [ -d "$HOME/.claude" ]; then
  VERSION="unknown-no-version-file"
  INSTALL_PATH="$HOME/.claude"
fi

if [ -z "$VERSION" ]; then
  echo -e "${YELLOW}[AVISO]${NC} Claude Code CLI nao detectado. Instale antes (npm i -g @anthropic-ai/claude-code)." >&2
  echo "VERSION=not-installed"
  echo "INSTALL_PATH=none"
  exit 1
fi

# Verificar compatibilidade (Claude Code 2.x)
COMPATIBLE=false
case "$VERSION" in
  2.*) COMPATIBLE=true ;;
  unknown*) COMPATIBLE=true ;;  # tenta upgrade mesmo assim
  1.*) COMPATIBLE=false ;;
  *) COMPATIBLE=false ;;
esac

# Status do servico (systemd)
SERVICE_STATUS="inativo"
if systemctl is-active --quiet naia-agent 2>/dev/null; then
  SERVICE_STATUS="ativo (systemd)"
fi

# Status do tmux (caso o setup use supervise.sh + tmux)
TMUX_STATUS="nao detectado"
TMUX_OWNER=""
for u in naia "${SUDO_USER:-naia}" "$(whoami)"; do
  if sudo -u "$u" tmux has-session -t naia 2>/dev/null; then
    TMUX_STATUS="ativa"
    TMUX_OWNER="$u"
    break
  fi
done

echo -e "${GREEN}[OK]${NC} Claude Code detectado:"
echo "  Versao: $VERSION"
echo "  Binario: $INSTALL_PATH"
echo "  Servico systemd: $SERVICE_STATUS"
echo "  Sessao tmux 'naia': $TMUX_STATUS${TMUX_OWNER:+ (user $TMUX_OWNER)}"
echo "  Compativel: $COMPATIBLE"

# Exporta pras outras scripts
echo "VERSION=$VERSION"
echo "INSTALL_PATH=$INSTALL_PATH"
echo "SERVICE_STATUS=$SERVICE_STATUS"
echo "TMUX_STATUS=$TMUX_STATUS"
echo "COMPATIBLE=$COMPATIBLE"

if [ "$COMPATIBLE" = "false" ]; then
  echo -e "${YELLOW}[AVISO]${NC} Versao $VERSION pode nao ser compativel (Claude 2.x recomendado). Veja docs/COMPATIBILIDADE.md" >&2
  exit 2
fi

exit 0
