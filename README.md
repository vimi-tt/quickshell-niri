# quickshell-niri

> **Aviso:** Este repositório contém **apenas a minha configuração pessoal** de desktop para **Quickshell (Qt6/QML)** + **Niri**. O projeto está **em desenvolvimento** e foi **testado apenas em Debian**.

Shell Wayland customizado para o compositor **Niri**, com identidade visual **ObsidianUI** (superfícies escuras monocromáticas, bordas hairline de `1px`, alto contraste e tipografia limpa) e suporte opcional a paleta dinâmica via `matugen`.

## O que está implementado

- **Identidade Visual ObsidianUI + Matugen:** Tokens de design em [theme/Tokens.qml](config/quickshell/theme/Tokens.qml), paleta reativa em [theme/Colors.qml](config/quickshell/theme/Colors.qml) e template `matugen` em [theme/matugen/colors.qml](config/quickshell/theme/matugen/colors.qml).
- **Dynamic Island (`modules/island/`):**
  - Estados compacto, hover e expandido (Control Center e Notificações)
  - Live Activities: player MPRIS, letras (`Lyrics.qml`), visualizador `cava`, timers (`Timers.qml`), gravação de tela e downloads em `~/Downloads`
  - OSD de áudio/brilho, KeyLock OSD (`scripts/keylock-watch.py`), toasts de sistema e integração KDE Connect (`KdeConnect.qml`)
  - System Tray (`IslandTrayBar` / `IslandTrayMenu`)
- **Top Bar & Global Menu (`modules/globalmenu/`):**
  - Pílulas laterais com máscara de entrada para não interferir na Dynamic Island central
  - Menu global contextual por janela (`GlobalMenuBar`, `PopupMenu`) e menu do sistema (`SystemMenu`)
- **Dock (`modules/dock/`):**
  - Apps fixados (`dock-pinned.json`), janelas abertas via IPC do Niri, popups de janela, utilitários e lixeira (`Trash.qml`)
  - Ocultação automática/inteligente (incluindo supressão em jogos/tela cheia)
- **Spotlight Launcher (`modules/launcher/`):**
  - Busca de aplicativos com resolução de ícones via `scripts/icon-index.py`
  - Calculadora inline (`SpotlightCalc.js`) e seletor de emojis (`SpotlightEmojiData.js`)
  - Histórico do clipboard (`cliphist`) e modo de ações rápidas
- **Screenshot Overlay (`modules/screenshot/`):**
  - Captura interativa por região (`Print`) ou monitor inteiro (`Ctrl+Print`)
- **Notificações (`modules/notifications/`):** Overlay de notificações, histórico e modo Não Perturbe (DND)
- **Wallpaper (`modules/wallpaper/`):** Camada de wallpaper e seletor visual (`WallpaperPicker`) com integração `matugen`
- **Lock Screen & Sessão (`modules/lock/`, `modules/session/`):** Tela de bloqueio integrada e menu de sessão/energia
- **Configurações & Monitores (`modules/settings/`):** Janela de configurações do shell e gerenciamento de monitores (`Displays.qml`, modo clamshell e persistência em `~/.config/niri/outputs.kdl`)
- **Integração com Niri (`config/niri/shell.kdl`):**
  - `spawn-at-startup "qs"`, `include optional=true "outputs.kdl"` e `debug { disable-direct-scanout }`
  - Eventos de tampa (`lid-close` / `lid-open`) via `qs ipc call displays`
  - Bordas `1px`, sombras, cantos `12px`, animações spring e switcher `recent-windows`
  - Atalhos IPC: `F13` (toque único na Super via `keyd`, Spotlight), `Mod+V` (Clipboard), `Mod+I` (Dynamic Island), `Mod+Comma` (Settings), `Super+Alt+W` (Wallpapers), `Super+Alt+P` (Sessão), `Print` (Captura de região) e `Ctrl+Print` (Captura de tela)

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
        ├── dock-pinned.json         # Aplicativos fixados na Dock
        ├── assets/
        │   ├── fonts/               # Fonte Phosphor Icons
        │   └── icons/               # Ícones do Global Menu e Notch
        ├── components/              # Componentes reutilizáveis (M3Icon, M3QuickTile, M3StateLayer)
        ├── modules/                 # dock, globalmenu, island, launcher, lock, notifications, screenshot, session, settings, wallpaper
        ├── scripts/                 # icon-index.py, keylock-watch.py
        ├── services/                # Activities, Apps, Audio, Brightness, Cava, Clipboard, Displays, GlobalMenu, KdeConnect, KeyLocks, Lyrics, Niri, Notifications, Settings, System, Timers, Trash, Wallpaper
        └── theme/                   # Colors.qml, Tokens.qml e template matugen
```

## Comandos IPC (`qs ipc call ...`)

- `launcher` (`toggle`, `open`, `clipboard`, `actions`, `close`)
- `island` (`toggle`, `open`, `close`, `toggleRecord`, `testToast`)
- `globalmenu` (`toggle`, `enable`, `disable`)
- `screenshot` (`open`, `toggle`, `region`, `screen`, `close`)
- `settings` / `wallpaper` / `session` (`toggle`, `open`, `close`, além de `wallpaper random`)
- `lock` (`lock`)
- `displays` (`refresh`, `lidClosed`, `lidOpened`, `preset`)
- `notifications` (`toggleDnd`, `clearAll`, `test`)

## Dependências

- **Principais:** `quickshell`, `niri`, `matugen`, `cava`, `brightnessctl`, `wireplumber` (`wpctl`), `wl-clipboard` (`wl-copy`), `python3`
- **Opcionais (recursos extras):** `cliphist` (histórico do clipboard), `network-manager` (`nmcli`), `power-profiles-daemon` (`powerprofilesctl`), `wlsunset` (luz noturna), `wl-screenrec` ou `wf-recorder` (gravação de tela), `keyd` (mapear toque único da Super em `F13`)

## Instalação

> Testado apenas em **Debian**. Faça backup das suas configurações antes de rodar em outro ambiente.

```bash
git clone https://github.com/vimi-tt/quickshell-niri.git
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
