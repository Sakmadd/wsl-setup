# 🛠️ WSL Dev Setup

Setup otomatis WSL development environment di Windows — dari nol hingga siap coding dalam dua perintah.

## ⚡ Quick Start

### Step 1 — Windows (PowerShell sebagai Administrator)

```powershell
irm https://raw.githubusercontent.com/USERNAME/dev-setup/main/1_windows_setup.ps1 | iex
```

Restart PC setelah selesai. Ubuntu akan meminta username & password saat pertama kali terbuka.

---

### Step 2 — Ubuntu (setelah restart)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/USERNAME/dev-setup/main/2_ubuntu_setup.sh)
```

Script akan menanyakan beberapa input lalu menginstall semuanya secara otomatis.

---

## 📦 Yang Diinstall

### Windows
| Komponen | Keterangan |
|---|---|
| WSL2 + Ubuntu | Linux environment di Windows |
| Windows Terminal | Terminal modern dengan Ubuntu sebagai default |
| Shortcut `Ctrl+Alt+T` | Buka terminal dari mana saja |

### Ubuntu
| Komponen | Versi |
|---|---|
| Node.js | LTS (via nvm) |
| Java | 21 Temurin (via SDKMAN) |
| Docker | CE + Compose Plugin |
| Oh My Posh | Tema M365Princess |

### Docker Containers (auto-start)
| Service | Port |
|---|---|
| MySQL | 3306 |
| PostgreSQL | 5432 |
| Redis | 6379 |
| RabbitMQ | 5672 (UI: 15672) |

---

## 💬 Input yang Diminta

Script 2 akan menanyakan secara interaktif:

- Nama & email untuk Git config
- Password MySQL, PostgreSQL, dan RabbitMQ
- Konfirmasi tambah SSH key ke GitHub (public key ditampilkan di terminal)

---

## 🔤 Nerd Font (Opsional tapi Recommended)

Untuk menampilkan icon prompt dengan benar, install **CaskaydiaCove NF**:

1. Download di [nerdfonts.com](https://www.nerdfonts.com/font-downloads)
2. Extract → klik kanan `.ttf` → **Install**
3. Restart Windows Terminal

---

## 📁 Struktur Setelah Setup

```
~
├── .ssh/
│   ├── github          ← private key
│   └── github.pub      ← public key (didaftarkan ke GitHub)
├── .config/
│   └── ohmyposh/
│       └── theme.json  ← tema M365Princess
├── .nvm/               ← Node.js version manager
├── .sdkman/            ← Java version manager
└── projects/
    └── infra/
        └── docker-compose.yml  ← MySQL, PostgreSQL, Redis, RabbitMQ
```

---

## 🔁 Re-run

Script aman dijalankan ulang — setiap langkah dicek dulu sebelum dieksekusi, tidak akan duplikat instalasi yang sudah ada.