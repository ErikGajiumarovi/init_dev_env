#!/usr/bin/env bash
set -euo pipefail

# ─────────────────────────────────────────────
#  Ubuntu Dev Setup Script
# ─────────────────────────────────────────────

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
log()  { echo -e "${GREEN}[✔]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
die()  { echo -e "${RED}[✘]${NC} $*"; exit 1; }

[[ $EUID -eq 0 ]] && die "Don't run as root. Run as your normal user (sudo will be prompted when needed)."

# ─── APT base ────────────────────────────────
log "Updating apt..."
sudo apt-get update -qq && sudo apt-get upgrade -y -qq

log "Installing build-essential, gcc, git, curl, wget, unzip, zip..."
sudo apt-get install -y -qq \
  build-essential gcc git curl wget unzip zip \
  ca-certificates gnupg lsb-release apt-transport-https \
  software-properties-common

# ─── PHP ─────────────────────────────────────
log "Installing PHP (latest from ondrej/php PPA)..."
sudo add-apt-repository -y ppa:ondrej/php
sudo apt-get update -qq
sudo apt-get install -y -qq php php-cli php-mbstring php-xml php-curl php-zip
php --version

# ─── pyenv ───────────────────────────────────
log "Installing pyenv..."
sudo apt-get install -y -qq \
  libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev \
  libncursesw5-dev xz-utils tk-dev libxml2-dev libxmlsec1-dev libffi-dev liblzma-dev

if [[ ! -d "$HOME/.pyenv" ]]; then
  curl -fsSL https://pyenv.run | bash
else
  warn "pyenv already installed, skipping"
fi

# Add pyenv to shell if not already there
PYENV_INIT='
# pyenv
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
eval "$(pyenv virtualenv-init -)"'

for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$RC" ]] && grep -q 'pyenv init' "$RC" || echo "$PYENV_INIT" >> "$RC"
done

export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)" || true

# ─── fnm (Node version manager) ──────────────
log "Installing fnm (Fast Node Manager)..."
if ! command -v fnm &>/dev/null; then
  curl -fsSL https://fnm.vercel.app/install | bash
else
  warn "fnm already installed, skipping"
fi

FNM_INIT='
# fnm
export PATH="$HOME/.local/share/fnm:$PATH"
eval "$(fnm env --use-on-cd)"'

for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$RC" ]] && grep -q 'fnm env' "$RC" || echo "$FNM_INIT" >> "$RC"
done

export PATH="$HOME/.local/share/fnm:$PATH"
eval "$(fnm env)" || true

# ─── SDKMAN + JDK 17 & 21 ────────────────────
log "Installing SDKMAN..."
if [[ ! -d "$HOME/.sdkman" ]]; then
  curl -s "https://get.sdkman.io" | bash
else
  warn "SDKMAN already installed, skipping"
fi

source "$HOME/.sdkman/bin/sdkman-init.sh"

log "Installing JDK 17 (Temurin)..."
sdk install java 17.0.11-tem || warn "JDK 17 already installed"

log "Installing JDK 21 (Temurin)..."
sdk install java 21.0.3-tem || warn "JDK 21 already installed"

log "Setting JDK 21 as default..."
sdk default java 21.0.3-tem

# Ensure JAVA_HOME points to JDK 21 in shell configs
JAVA_HOME_LINE='export JAVA_HOME="$HOME/.sdkman/candidates/java/current"'
for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$RC" ]] && grep -q 'JAVA_HOME.*sdkman' "$RC" || echo "$JAVA_HOME_LINE" >> "$RC"
done

# ─── Docker ──────────────────────────────────
log "Installing Docker..."
if ! command -v docker &>/dev/null; then
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg

  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu \
    $(lsb_release -cs) stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

  sudo apt-get update -qq
  sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo usermod -aG docker "$USER"
  warn "Added $USER to 'docker' group — re-login required to use Docker without sudo"
else
  warn "Docker already installed, skipping"
fi

# ─── Rustup ──────────────────────────────────
log "Installing Rust via rustup..."
if ! command -v rustup &>/dev/null; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
else
  warn "rustup already installed, running rustup update..."
  rustup update
fi

RUST_INIT='
# Rust
. "$HOME/.cargo/env"'
for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$RC" ]] && grep -q '\.cargo/env' "$RC" || echo "$RUST_INIT" >> "$RC"
done
. "$HOME/.cargo/env" || true

# ─── Codex CLI ───────────────────────────────
log "Installing Codex CLI (requires Node — using fnm to bootstrap)..."
export PATH="$HOME/.local/share/fnm:$PATH"
eval "$(fnm env)" 2>/dev/null || true

if ! command -v node &>/dev/null; then
  fnm install --lts
  fnm use lts-latest
fi

npm install -g @openai/codex || warn "Codex CLI install failed — ensure Node is available and retry"

# ─── Zed editor ──────────────────────────────
log "Installing Zed editor..."
if ! command -v zed &>/dev/null; then
  curl -fsSL https://zed.dev/install.sh | sh
else
  warn "Zed already installed, skipping"
fi

# ─── opencode ────────────────────────────────
log "Installing opencode..."
if ! command -v opencode &>/dev/null; then
  curl -fsSL https://opencode.ai/install | sh
else
  warn "opencode already installed, skipping"
fi

# ─── Done ────────────────────────────────────
echo ""
log "═══════════════════════════════════════════"
log " Setup complete! Summary:"
log "   • build-essential, gcc, git"
log "   • PHP (latest via ondrej/php)"
log "   • pyenv  — Python version manager"
log "   • fnm    — Node version manager"
log "   • SDKMAN + JDK 17 & 21 (default: 21)"
log "   • Docker + Docker Compose plugin"
log "   • Rustup (stable toolchain)"
log "   • Codex CLI"
log "   • Zed editor"
log "   • opencode"
log "═══════════════════════════════════════════"
warn "Run: source ~/.bashrc  (or restart terminal) to apply all PATH changes"
warn "Docker group change requires re-login to take effect"
