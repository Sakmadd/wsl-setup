#!/bin/bash
# ============================================================
#  WSL Development Setup - Ubuntu (Script 2 of 2)
#  Jalankan di dalam Ubuntu setelah WSL ready
# ============================================================

# ── Colors ───────────────────────────────────────────────────
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

step()    { echo -e "\n${CYAN}==> $1${NC}"; }
ok()      { echo -e "${GREEN}    [OK] $1${NC}"; }
warn()    { echo -e "${YELLOW}    [!]  $1${NC}"; }
fail()    { echo -e "${RED}    [FAIL] $1${NC}"; }
skipped() { echo -e "${YELLOW}    [SKIP] $1 — sudah terinstall${NC}"; }

# ── Error Tracking ───────────────────────────────────────────
ERRORS=()
track_error() { ERRORS+=("$1"); }

# ── Safe Runner ──────────────────────────────────────────────
# Jalankan command, tangkap error tanpa hentikan script
run() {
    local label="$1"; shift
    if "$@" >> /tmp/wsl-setup.log 2>&1; then
        ok "$label"
    else
        fail "$label"
        track_error "$label"
        warn "Detail error: cat /tmp/wsl-setup.log"
    fi
}

echo -e "${CYAN}
  ██╗    ██╗███████╗██╗      ███████╗███████╗████████╗██╗   ██╗██████╗ 
  ██║    ██║██╔════╝██║      ██╔════╝██╔════╝╚══██╔══╝██║   ██║██╔══██╗
  ██║ █╗ ██║███████╗██║      ███████╗█████╗     ██║   ██║   ██║██████╔╝
  ██║███╗██║╚════██║██║      ╚════██║██╔══╝     ██║   ██║   ██║██╔═══╝ 
  ╚███╔███╔╝███████║███████╗ ███████║███████╗   ██║   ╚██████╔╝██║     
   ╚══╝╚══╝ ╚══════╝╚══════╝ ╚══════╝╚══════╝   ╚═╝    ╚═════╝ ╚═╝     

  Dev Environment Setup — Step 2: Ubuntu
${NC}"

# Bersihkan log lama
> /tmp/wsl-setup.log

# ── Input: Git Config ────────────────────────────────────────
step "Konfigurasi Git"
while [[ -z "$GIT_NAME" ]]; do
    read -p "    Masukkan nama Git kamu: " GIT_NAME
done
while [[ -z "$GIT_EMAIL" ]]; do
    read -p "    Masukkan email Git kamu: " GIT_EMAIL
    if [[ ! "$GIT_EMAIL" =~ ^[^@]+@[^@]+\.[^@]+$ ]]; then
        warn "Format email tidak valid, coba lagi."
        GIT_EMAIL=""
    fi
done

# ── Input: Docker DB Passwords ───────────────────────────────
step "Konfigurasi Database Passwords"
while [[ -z "$MYSQL_PASS" ]]; do
    read -sp "    MySQL root password (min 6 karakter): " MYSQL_PASS; echo
    [[ ${#MYSQL_PASS} -lt 6 ]] && { warn "Password terlalu pendek."; MYSQL_PASS=""; }
done
while [[ -z "$PG_PASS" ]]; do
    read -sp "    PostgreSQL password (min 6 karakter): " PG_PASS; echo
    [[ ${#PG_PASS} -lt 6 ]] && { warn "Password terlalu pendek."; PG_PASS=""; }
done
while [[ -z "$RABBIT_PASS" ]]; do
    read -sp "    RabbitMQ admin password (min 6 karakter): " RABBIT_PASS; echo
    [[ ${#RABBIT_PASS} -lt 6 ]] && { warn "Password terlalu pendek."; RABBIT_PASS=""; }
done

echo ""
echo -e "${CYAN}    Konfigurasi yang akan diinstall:${NC}"
echo "      Git       : $GIT_NAME <$GIT_EMAIL>"
echo "      Tools     : nvm, Node.js LTS, SDKMAN, Java 21, Docker, Oh My Posh"
echo "      Dev Tools : fzf, lazydocker, lazygit, make"
echo "      Containers: MySQL, PostgreSQL, Redis, RabbitMQ"
echo ""
read -p "    Lanjutkan? (y/n): " CONFIRM
[[ "$CONFIRM" != "y" ]] && { warn "Dibatalkan."; exit 0; }

# ── 1. Update System ─────────────────────────────────────────
step "Update system packages..."
if sudo apt update -y >> /tmp/wsl-setup.log 2>&1 && \
   sudo apt upgrade -y >> /tmp/wsl-setup.log 2>&1 && \
   sudo apt install -y build-essential curl git unzip zip wget ca-certificates gnupg lsb-release make >> /tmp/wsl-setup.log 2>&1; then
    ok "System updated"
else
    fail "System update gagal"
    track_error "apt update/upgrade"
fi

# ── 2. Git Config ────────────────────────────────────────────
step "Mengkonfigurasi Git..."
run "Git user.name" git config --global user.name "$GIT_NAME"
run "Git user.email" git config --global user.email "$GIT_EMAIL"
run "Git default branch" git config --global init.defaultBranch main

# ── 3. SSH Key ───────────────────────────────────────────────
step "Setup SSH Key untuk GitHub..."
SSH_KEY="$HOME/.ssh/github"
SSH_CONFIG="$HOME/.ssh/config"

mkdir -p ~/.ssh && chmod 700 ~/.ssh

if [[ ! -f "$SSH_KEY" ]]; then
    if ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f "$SSH_KEY" -N "" >> /tmp/wsl-setup.log 2>&1; then
        ok "SSH key dibuat"
    else
        fail "SSH key gagal dibuat"
        track_error "SSH key generation"
    fi
else
    skipped "SSH key"
fi

if ! grep -q "github.com" "$SSH_CONFIG" 2>/dev/null; then
    cat >> "$SSH_CONFIG" <<EOF

Host github.com
  IdentityFile ~/.ssh/github
  User git
EOF
    chmod 600 "$SSH_CONFIG"
fi

if [[ -f "${SSH_KEY}.pub" ]]; then
    echo ""
    echo -e "${YELLOW}    ========================================================${NC}"
    echo -e "${YELLOW}    Public key kamu (copy ke GitHub Settings > SSH Keys):${NC}"
    echo ""
    cat "${SSH_KEY}.pub"
    echo ""
    echo -e "${YELLOW}    Link: https://github.com/settings/ssh/new${NC}"
    echo -e "${YELLOW}    ========================================================${NC}"
    read -p "    Tekan ENTER setelah kamu menambahkan key ke GitHub..."

    ssh_result=$(ssh -T git@github.com -o StrictHostKeyChecking=accept-new 2>&1 || true)
    if echo "$ssh_result" | grep -q "successfully authenticated"; then
        ok "GitHub SSH terhubung!"
    else
        warn "SSH belum terverifikasi. Cek manual: ssh -T git@github.com"
    fi
fi

# ── 4. nvm + Node.js ─────────────────────────────────────────
step "Menginstall nvm + Node.js LTS..."
if [[ ! -d "$HOME/.nvm" ]]; then
    if curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash >> /tmp/wsl-setup.log 2>&1; then
        ok "nvm terinstall"
    else
        fail "nvm gagal diinstall"
        track_error "nvm install"
    fi
else
    skipped "nvm"
fi

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"

if command -v nvm &>/dev/null; then
    nvm install --lts >> /tmp/wsl-setup.log 2>&1 && nvm use --lts >> /tmp/wsl-setup.log 2>&1
    ok "Node.js $(node --version 2>/dev/null) terinstall"
else
    fail "nvm tidak ditemukan setelah install"
    track_error "nvm not found post-install"
fi

# ── 5. SDKMAN + Java 21 ──────────────────────────────────────
step "Menginstall SDKMAN + Java 21..."
if [[ ! -d "$HOME/.sdkman" ]]; then
    if curl -s "https://get.sdkman.io" | bash >> /tmp/wsl-setup.log 2>&1; then
        ok "SDKMAN terinstall"
    else
        fail "SDKMAN gagal diinstall"
        track_error "SDKMAN install"
    fi
else
    skipped "SDKMAN"
fi

if [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]]; then
    source "$HOME/.sdkman/bin/sdkman-init.sh"

    # Auto-detect versi Java 21 Temurin terbaru
    JAVA_VERSION=$(sdk list java 2>/dev/null | grep -E "^\s.*21\.[0-9].*tem" | head -1 | awk '{print $NF}' || echo "")

    if [[ -n "$JAVA_VERSION" ]]; then
        sdk install java "$JAVA_VERSION" >> /tmp/wsl-setup.log 2>&1 || true
        sdk default java "$JAVA_VERSION" >> /tmp/wsl-setup.log 2>&1 || true
        ok "Java $JAVA_VERSION terinstall"
    else
        warn "Tidak bisa auto-detect Java 21 Temurin. Install manual: sdk list java | grep tem"
        track_error "Java auto-detect gagal"
    fi
else
    fail "SDKMAN init tidak ditemukan"
    track_error "SDKMAN init"
fi

# ── 6. Docker ────────────────────────────────────────────────
step "Menginstall Docker..."
if ! command -v docker &>/dev/null; then
    {
        sudo install -m 0755 -d /etc/apt/keyrings
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
        sudo chmod a+r /etc/apt/keyrings/docker.gpg
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
        sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
        sudo apt update -y
        sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
        sudo usermod -aG docker "$USER"
    } >> /tmp/wsl-setup.log 2>&1 && ok "Docker terinstall" || { fail "Docker gagal diinstall"; track_error "Docker install"; }
else
    skipped "Docker"
fi

# ── 7. Docker Compose File ───────────────────────────────────
step "Membuat docker-compose.yml..."
mkdir -p ~/projects/infra

# Jangan overwrite kalau sudah ada
if [[ ! -f ~/projects/infra/docker-compose.yml ]]; then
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
else
    skipped "docker-compose.yml (sudah ada, tidak ditimpa)"
fi

# ── 8. Oh My Posh ────────────────────────────────────────────
step "Menginstall Oh My Posh..."
mkdir -p ~/.local/bin
if ! command -v oh-my-posh &>/dev/null; then
    if curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin >> /tmp/wsl-setup.log 2>&1; then
        ok "Oh My Posh terinstall"
    else
        fail "Oh My Posh gagal diinstall"
        track_error "Oh My Posh install"
    fi
else
    skipped "Oh My Posh"
fi

mkdir -p ~/.config/ohmyposh
if curl -fsSL "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/M365Princess.omp.json" \
    -o ~/.config/ohmyposh/theme.json >> /tmp/wsl-setup.log 2>&1; then
    ok "Tema M365Princess didownload"
else
    fail "Tema gagal didownload"
    track_error "Oh My Posh theme download"
fi

# ── 9. Dev Tools ─────────────────────────────────────────────
step "Menginstall dev tools..."

# fzf
if ! command -v fzf &>/dev/null; then
    if [[ ! -d "$HOME/.fzf" ]]; then
        git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf >> /tmp/wsl-setup.log 2>&1
    fi
    if ~/.fzf/install --all --no-fish >> /tmp/wsl-setup.log 2>&1; then
        ok "fzf terinstall"
    else
        fail "fzf gagal diinstall"
        track_error "fzf install"
    fi
else
    skipped "fzf"
fi

# lazydocker
if ! command -v lazydocker &>/dev/null; then
    if curl -s https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh | bash >> /tmp/wsl-setup.log 2>&1; then
        ok "lazydocker terinstall"
    else
        fail "lazydocker gagal diinstall"
        track_error "lazydocker install"
    fi
else
    skipped "lazydocker"
fi

# lazygit
if ! command -v lazygit &>/dev/null; then
    LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" \
        | grep '"tag_name"' | sed 's/.*"v\([^"]*\)".*/\1/' 2>/dev/null || echo "")

    if [[ -n "$LAZYGIT_VERSION" ]]; then
        {
            curl -Lo /tmp/lazygit.tar.gz \
                "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
            tar -xf /tmp/lazygit.tar.gz -C /tmp lazygit
            sudo install /tmp/lazygit /usr/local/bin
            rm -f /tmp/lazygit.tar.gz /tmp/lazygit
        } >> /tmp/wsl-setup.log 2>&1 && ok "lazygit v$LAZYGIT_VERSION terinstall" || { fail "lazygit gagal diinstall"; track_error "lazygit install"; }
    else
        fail "Tidak bisa fetch lazygit version dari GitHub API"
        track_error "lazygit version fetch"
    fi
else
    skipped "lazygit"
fi

# ── 10. VS Code Extensions ───────────────────────────────────
step "Mengecek VS Code..."
if command -v code &>/dev/null; then
    EXTENSIONS=(
        "ms-vscode-remote.remote-wsl"
        "ms-vscode.vscode-typescript-next"
        "esbenp.prettier-vscode"
        "dbaeumer.vscode-eslint"
        "vscjava.vscode-java-pack"
    )
    for ext in "${EXTENSIONS[@]}"; do
        if code --install-extension "$ext" >> /tmp/wsl-setup.log 2>&1; then
            ok "Extension: $ext"
        else
            warn "Extension gagal: $ext"
        fi
    done
else
    warn "VS Code belum terinstall di Windows."
    echo -e "${YELLOW}    Install di: https://code.visualstudio.com/download${NC}"
    echo -e "${YELLOW}    Jalankan ulang script ini setelah VS Code terinstall untuk install extensions.${NC}"
fi

# ── 11. Configure .bashrc ────────────────────────────────────
step "Mengkonfigurasi .bashrc..."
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
if command -v docker &>/dev/null && [[ -f ~/projects/infra/docker-compose.yml ]]; then
    cd ~/projects/infra && docker compose up -d > /dev/null 2>&1 &
fi

# Oh My Posh
if command -v oh-my-posh &>/dev/null; then
    eval "$(oh-my-posh init bash --config ~/.config/ohmyposh/theme.json)"
fi
# == END WSL DEV SETUP ==
BASHRC

ok ".bashrc dikonfigurasi"

# ── 12. Start Containers ─────────────────────────────────────
step "Menjalankan Docker containers..."
if command -v docker &>/dev/null; then
    # Gunakan sg supaya tidak perlu newgrp
    if sg docker -c "cd ~/projects/infra && docker compose up -d" >> /tmp/wsl-setup.log 2>&1; then
        ok "Containers berjalan"
    else
        warn "Containers belum bisa dijalankan sekarang."
        warn "Tutup dan buka ulang terminal, lalu jalankan: cd ~/projects/infra && docker compose up -d"
    fi
else
    warn "Docker tidak tersedia, skip start containers."
fi

# ── Summary ──────────────────────────────────────────────────
echo ""
echo -e "${GREEN}  ✅ Setup selesai!${NC}"
echo ""
echo -e "     Git        : $GIT_NAME <$GIT_EMAIL>"
echo -e "     Node.js    : $(node --version 2>/dev/null || echo 'restart terminal')"
echo -e "     Java       : $(java -version 2>&1 | head -1 | awk -F'"' '{print $2}' || echo 'restart terminal')"
echo -e "     Docker     : $(docker --version 2>/dev/null | cut -d' ' -f3 | tr -d ',' || echo 'not found')"
echo -e "     Containers : MySQL :3306 | PostgreSQL :5432 | Redis :6379 | RabbitMQ :5672"
echo -e "     Prompt     : Oh My Posh (M365Princess)"
echo -e "     Dev Tools  : fzf (Ctrl+R), lazydocker, lazygit, make"

# Tampilkan error summary kalau ada
if [[ ${#ERRORS[@]} -gt 0 ]]; then
    echo ""
    echo -e "${YELLOW}  ⚠️  Beberapa langkah gagal dan perlu dicek manual:${NC}"
    for err in "${ERRORS[@]}"; do
        echo -e "${RED}     - $err${NC}"
    done
    echo -e "${YELLOW}  Detail error: cat /tmp/wsl-setup.log${NC}"
else
    echo ""
    echo -e "${GREEN}  Semua langkah berhasil tanpa error!${NC}"
fi

echo ""
echo -e "  ⚡ Tutup dan buka ulang terminal untuk menerapkan semua perubahan."
echo -e "  🔤 Install Nerd Font: https://www.nerdfonts.com/font-downloads (CaskaydiaCove NF)"
echo ""