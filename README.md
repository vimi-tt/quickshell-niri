# quickshell-niri

> **Aviso:** Este repositório contém **apenas a minha configuração pessoal** de desktop para **Quickshell (Qt6/QML)** + **Niri**. O projeto está **em desenvolvimento** e foi **testado apenas em Debian**.

Shell Wayland customizado para o compositor **Niri**, com visual **Material Design 3 (Material You)**, **Dynamic Island**, **Dock**, **Launcher**, **Lock Screen**, **Session Overlay**, **Wallpaper Picker** e **Settings**.

## O que está implementado

- **Material 3 Dinâmico:** Paleta gerada via `matugen` a partir do wallpaper ([theme/Colors.qml](config/quickshell/theme/Colors.qml), [theme/Tokens.qml](config/quickshell/theme/Tokens.qml) e template em [theme/matugen/colors.qml](config/quickshell/theme/matugen/colors.qml)).
- **Dynamic Island (`modules/island/`):**
  - Estado compacto, hover e expansão para Control Center e Notificações
  - Live Activities (MPRIS, visualizador `cava`, gravação de tela e downloads em `~/Downloads`)
  - OSD integrado e toasts
  - System Tray (`IslandTrayBar` / `IslandTrayMenu`)
- **Dock (`modules/dock/`):**
  - Apps fixados e janelas abertas via IPC do Niri, com popups de janela
- **Launcher (`modules/launcher/`):**
  - Busca de aplicativos (com resolução de ícones via `scripts/icon-index.py`)
  - Histórico do clipboard (`cliphist`)
  - Modo de ações rápidas
- **Notificações (`modules/notifications/`):** Overlay de notificações, histórico e modo Não Perturbe (DND)
- **Wallpaper (`modules/wallpaper/`):** Camada de wallpaper e seletor visual (`WallpaperPicker`) com integração `matugen`
- **Lock Screen & Sessão (`modules/lock/`, `modules/session/`):** Tela de bloqueio integrada e menu de sessão/energia
- **Configurações & Monitores (`modules/settings/`):** Janela de configurações do shell e gerenciamento de monitores (`Displays.qml`, modo clamshell e persistência em `~/.config/niri/outputs.kdl`)
- **Integração com Niri (`config/niri/shell.kdl`):**
  - `spawn-at-startup "qs"` e `include optional=true "outputs.kdl"`
  - Eventos de tampa (`lid-close` / `lid-open`) via `qs ipc call displays`
  - Layout, bordas, sombras, cantos arredondados e animações
  - Atalhos IPC: `Mod+Space` (Launcher), `Mod+V` (Clipboard), `Mod+I` (Dynamic Island), `Mod+Comma` (Settings), `Super+Alt+W` (Wallpapers), `Super+Alt+P` (Sessão), além de `F13` (opcional, para toque único na Super via `keyd`)

## Estrutura

```text
quickshell-niri/
├── install.sh                       # Instalador (symlinks, backup, checagem de dependências)
├── uninstall.sh                     # Remove symlinks criados e informa backups existentes
└── config/
    ├── niri/
    │   └── shell.kdl                # Snippet para incluir em ~/.config/niri/config.kdl
    └── quickshell/
        ├── shell.qml                # Entrypoint e handlers IPC
        ├── assets/fonts/            # Fonte Phosphor Icons
        ├── components/              # Componentes M3 reutilizáveis
        ├── modules/                 # dock, island, launcher, lock, notifications, session, settings, wallpaper
        ├── scripts/                 # icon-index.py
        ├── services/                # Niri, Apps, Audio, Brightness, Cava, Clipboard, Displays, Notifications, Settings, System, Trash, Wallpaper, Activities
        └── theme/                   # Colors.qml, Tokens.qml e template matugen
```

## Dependências

- **Principais:** `quickshell`, `niri`, `matugen`, `cava`, `brightnessctl`, `wireplumber` (`wpctl`), `wl-clipboard` (`wl-copy`), `python3`
- **Opcionais (recursos extras):** `cliphist` (histórico do clipboard), `network-manager` (`nmcli`), `power-profiles-daemon` (`powerprofilesctl`), `wlsunset` (luz noturna), `wl-screenrec` ou `wf-recorder` (gravação de tela), `keyd` (opcional para mapear toque único da Super em `F13`)

## Instalação

> Testado apenas em **Debian**. Faça backup das suas configurações antes de rodar em outro ambiente.

```bash
git clone https://github.com/SEU_USUARIO/quickshell-niri.git
cd quickshell-niri
chmod +x install.sh uninstall.sh
./install.sh
```

Depois, adicione ao seu `~/.config/niri/config.kdl`:

```kdl
include "shell.kdl"
```

Opções do instalador:

- `./install.sh -y` — instala dependências ausentes sem pedir confirmação
- `./install.sh --link-only` — cria apenas os symlinks (pula verificação/instalação de pacotes)
- `./install.sh --no-backup` — sobrescreve `~/.config/quickshell` sem criar backup
- `./install.sh --dry-run` — mostra os passos sem modificar o sistema
- `./install.sh --help` — exibe todas as opções
