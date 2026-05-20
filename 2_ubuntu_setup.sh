#!/bin/bash
# ============================================================
#  WSL Development Setup - Ubuntu (Script 2 of 2)
#  Jalankan di dalam Ubuntu setelah WSL ready
# ============================================================

set -e

# ── Colors ───────────────────────────────────────────────────
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

step()  { echo -e "\n${CYAN}==> $1${NC}"; }
ok()    { echo -e "${GREEN}    [OK] $1${NC}"; }
warn()  { echo -e "${YELLOW}    [!]  $1${NC}"; }
error() { echo -e "${RED}    [ERR] $1${NC}"; exit 1; }

echo -e "${CYAN}
  ██╗    ██╗███████╗██╗      ███████╗███████╗████████╗██╗   ██╗██████╗ 
  ██║    ██║██╔════╝██║      ██╔════╝██╔════╝╚══██╔══╝██║   ██║██╔══██╗
  ██║ █╗ ██║███████╗██║      ███████╗█████╗     ██║   ██║   ██║██████╔╝
  ██║███╗██║╚════██║██║      ╚════██║██╔══╝     ██║   ██║   ██║██╔═══╝ 
  ╚███╔███╔╝███████║███████╗ ███████║███████╗   ██║   ╚██████╔╝██║     
   ╚══╝╚══╝ ╚══════╝╚══════╝ ╚══════╝╚══════╝   ╚═╝    ╚═════╝ ╚═╝     

  Dev Environment Setup — Step 2: Ubuntu
${NC}"

# ── Input: Git Config ────────────────────────────────────────
step "Konfigurasi Git"
read -p "    Masukkan nama Git kamu: " GIT_NAME
read -p "    Masukkan email Git kamu: " GIT_EMAIL

# ── Input: Docker DB Passwords ───────────────────────────────
step "Konfigurasi Database Passwords"
read -sp "    MySQL root password: " MYSQL_PASS; echo
read -sp "    PostgreSQL password: " PG_PASS; echo
read -sp "    RabbitMQ admin password: " RABBIT_PASS; echo

echo ""
warn "Konfigurasi yang akan diinstall:"
echo "      Git       : $GIT_NAME <$GIT_EMAIL>"
echo "      Tools     : nvm, Node.js LTS, SDKMAN, Java 21, Docker, Oh My Posh"
echo "      Containers: MySQL, PostgreSQL, Redis, RabbitMQ"
read -p "    Lanjutkan? (y/n): " CONFIRM
[[ "$CONFIRM" != "y" ]] && { warn "Dibatalkan."; exit 0; }

# ── 1. Update System ─────────────────────────────────────────
step "Update system packages..."
sudo apt update -y && sudo apt upgrade -y
sudo apt install -y build-essential curl git unzip zip wget ca-certificates gnupg lsb-release
ok "System updated"

# ── 2. Git Config ────────────────────────────────────────────
step "Mengkonfigurasi Git..."
git config --global user.name "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch main
ok "Git dikonfigurasi"

# ── 3. SSH Key ───────────────────────────────────────────────
step "Setup SSH Key untuk GitHub..."
SSH_KEY="$HOME/.ssh/github"
if [[ ! -f "$SSH_KEY" ]]; then
    mkdir -p ~/.ssh && chmod 700 ~/.ssh
    ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f "$SSH_KEY" -N ""
    ok "SSH key dibuat"
else
    warn "SSH key sudah ada, skip."
fi

# Tambahkan SSH config
SSH_CONFIG="$HOME/.ssh/config"
if ! grep -q "github.com" "$SSH_CONFIG" 2>/dev/null; then
    cat >> "$SSH_CONFIG" <<EOF

Host github.com
  IdentityFile ~/.ssh/github
  User git
EOF
    chmod 600 "$SSH_CONFIG"
fi

echo ""
echo -e "${YELLOW}    ========================================================${NC}"
echo -e "${YELLOW}    Public key kamu (copy ke GitHub Settings > SSH Keys):${NC}"
echo ""
cat "${SSH_KEY}.pub"
echo ""
echo -e "${YELLOW}    Link: https://github.com/settings/ssh/new${NC}"
echo -e "${YELLOW}    ========================================================${NC}"
read -p "    Tekan ENTER setelah kamu menambahkan key ke GitHub..."

# Verifikasi
echo "    Verifikasi koneksi GitHub..."
ssh_result=$(ssh -T git@github.com -o StrictHostKeyChecking=accept-new 2>&1 || true)
if echo "$ssh_result" | grep -q "successfully authenticated"; then
    ok "GitHub SSH terhubung!"
else
    warn "Koneksi belum terverifikasi. Lanjutkan manual: ssh -T git@github.com"
fi

# ── 4. nvm + Node.js ─────────────────────────────────────────
step "Menginstall nvm + Node.js LTS..."
if [[ ! -d "$HOME/.nvm" ]]; then
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
    ok "nvm terinstall"
else
    warn "nvm sudah ada, skip."
fi

export NVM_DIR="$HOME/.nvm"
source "$NVM_DIR/nvm.sh"
nvm install --lts
nvm use --lts
ok "Node.js $(node --version) terinstall"

# ── 5. SDKMAN + Java 21 ──────────────────────────────────────
step "Menginstall SDKMAN + Java 21..."
if [[ ! -d "$HOME/.sdkman" ]]; then
    curl -s "https://get.sdkman.io" | bash
    ok "SDKMAN terinstall"
else
    warn "SDKMAN sudah ada, skip."
fi

source "$HOME/.sdkman/bin/sdkman-init.sh"
sdk install java 21.0.3-tem || warn "Java 21.0.3-tem sudah ada atau gagal, coba: sdk list java | grep tem"
sdk default java 21.0.3-tem 2>/dev/null || true
ok "Java $(java -version 2>&1 | head -1) terinstall"

# ── 6. Docker ────────────────────────────────────────────────
step "Menginstall Docker..."
if ! command -v docker &>/dev/null; then
    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    sudo apt update -y
    sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    sudo usermod -aG docker "$USER"
    ok "Docker terinstall"
else
    warn "Docker sudah ada, skip."
fi

# ── 7. Docker Compose File ───────────────────────────────────
step "Membuat docker-compose.yml..."
mkdir -p ~/projects/infra
cat > ~/projects/infra/docker-compose.yml <<EOF
services:
  mysql:
    image: mysql:lts
    container_name: mysql
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_PASS}
      MYSQL_DATABASE: devdb
    ports:
      - "3306:3306"
    volumes:
      - mysql_data:/var/lib/mysql

  postgres:
    image: postgres:17
    container_name: postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${PG_PASS}
      POSTGRES_DB: devdb
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data

  redis:
    image: redis:7
    container_name: redis
    restart: unless-stopped
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data

  rabbitmq:
    image: rabbitmq:4-management
    container_name: rabbitmq
    restart: unless-stopped
    environment:
      RABBITMQ_DEFAULT_USER: admin
      RABBITMQ_DEFAULT_PASS: ${RABBIT_PASS}
    ports:
      - "5672:5672"
      - "15672:15672"
    volumes:
      - rabbitmq_data:/var/lib/rabbitmq

volumes:
  mysql_data:
  postgres_data:
  redis_data:
  rabbitmq_data:
EOF
ok "docker-compose.yml dibuat di ~/projects/infra/"

# ── 8. Oh My Posh ────────────────────────────────────────────
step "Menginstall Oh My Posh..."
if ! command -v oh-my-posh &>/dev/null; then
    curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin
    ok "Oh My Posh terinstall"
else
    warn "Oh My Posh sudah ada, skip."
fi

mkdir -p ~/.config/ohmyposh
curl -fsSL "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/M365Princess.omp.json" \
    -o ~/.config/ohmyposh/theme.json
ok "Tema M365Princess didownload"

# ── 9. Configure .bashrc ─────────────────────────────────────
step "Mengkonfigurasi .bashrc..."

# Hapus entry lama kalau ada
sed -i '/# == WSL DEV SETUP ==/,/# == END WSL DEV SETUP ==/d' ~/.bashrc

cat >> ~/.bashrc <<'BASHRC'

# == WSL DEV SETUP ==
# nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"

# SDKMAN
export SDKMAN_DIR="$HOME/.sdkman"
[[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"

# PATH
export PATH=$PATH:~/.local/bin

# Auto-start containers
cd ~/projects/infra && docker compose up -d > /dev/null 2>&1 &

# Oh My Posh
eval "$(oh-my-posh init bash --config ~/.config/ohmyposh/theme.json)"
# == END WSL DEV SETUP ==
BASHRC

ok ".bashrc dikonfigurasi"

# ── 10. Start Containers ─────────────────────────────────────
step "Menjalankan Docker containers..."
newgrp docker <<NEWGRP
cd ~/projects/infra
docker compose up -d
NEWGRP
ok "Containers berjalan"

# ── Done ─────────────────────────────────────────────────────
echo -e "${GREEN}
  ✅ Setup selesai! Summary:

     Git        : $GIT_NAME <$GIT_EMAIL>
     Node.js    : $(node --version 2>/dev/null || echo 'restart terminal')
     Java       : 21.0.3 Temurin
     Docker     : $(docker --version 2>/dev/null | cut -d' ' -f3 | tr -d ',')
     Containers : MySQL :3306 | PostgreSQL :5432 | Redis :6379 | RabbitMQ :5672
     Prompt     : Oh My Posh (M365Princess)

  ⚡ Tutup dan buka ulang terminal untuk menerapkan semua perubahan.
  
  Install Nerd Font di Windows untuk icon yang sempurna:
  https://www.nerdfonts.com/font-downloads (CaskaydiaCove NF)
${NC}"