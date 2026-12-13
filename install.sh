#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QS_SOURCE="$REPO_DIR/config/quickshell"
QS_TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
NIRI_SRC="$REPO_DIR/config/niri/shell.kdl"
NIRI_TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/niri/shell.kdl"
MATUGEN_TEMPLATE_SRC="$QS_SOURCE/theme/matugen/colors.qml"
MATUGEN_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/matugen/templates"

DRY_RUN=false
LINK_ONLY=false
NO_BACKUP=false
AUTO_YES=false

log()  { printf "\033[1;34m[info]\033[0m %s\n" "$*"; }
ok()   { printf "\033[1;32m[ok]\033[0m   %s\n" "$*"; }
warn() { printf "\033[1;33m[warn]\033[0m %s\n" "$*"; }
err()  { printf "\033[1;31m[err]\033[0m  %s\n" "$*" >&2; }

usage() {
  cat <<EOF
Uso: ./install.sh [opções]

Opções:
  -y, --yes     Instala dependências sem pedir confirmação
  --link-only   Apenas cria os symlinks (pula verificação/instalação de pacotes)
  --no-backup   Sobrescreve ~/.config/quickshell sem criar backup
  --dry-run     Mostra os passos sem modificar o sistema
  -h, --help    Exibe esta ajuda
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -y|--yes)    AUTO_YES=true; shift ;;
    --link-only) LINK_ONLY=true; shift ;;
    --no-backup) NO_BACKUP=true; shift ;;
    --dry-run)   DRY_RUN=true; shift ;;
    -h|--help)   usage; exit 0 ;;
    *) err "Opção desconhecida: $1"; usage; exit 1 ;;
  esac
done

run_cmd() {
  if $DRY_RUN; then
    printf "\033[0;36m[dry-run]\033[0m %s\n" "$*"
  else
    "$@"
  fi
}

detect_distro() {
  if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    echo "${ID:-unknown}"
  else
    echo "unknown"
  fi
}

confirm_install() {
  local prompt_msg="$1"
  if $AUTO_YES; then
    return 0
  fi
  printf "%s [S/n] " "$prompt_msg"
  read -r reply
  [[ -z "$reply" || "$reply" =~ ^[SsYy]$ ]]
}

map_package() {
  local distro="$1"
  local cmd="$2"
  case "$distro:$cmd" in
    pika:wl-copy|debian:wl-copy|ubuntu:wl-copy|fedora:wl-copy|arch:wl-copy|cachyos:wl-copy|endeavouros:wl-copy)
      echo "wl-clipboard" ;;
    pika:wpctl|debian:wpctl|ubuntu:wpctl|fedora:wpctl|arch:wpctl|cachyos:wpctl|endeavouros:wpctl)
      echo "wireplumber" ;;
    pika:pactl|debian:pactl|ubuntu:pactl|fedora:pactl)
      echo "pulseaudio-utils" ;;
    arch:pactl|cachyos:pactl|endeavouros:pactl)
      echo "libpulse" ;;
    pika:notify-send|debian:notify-send|ubuntu:notify-send)
      echo "libnotify-bin" ;;
    fedora:notify-send|arch:notify-send|cachyos:notify-send|endeavouros:notify-send)
      echo "libnotify" ;;
    arch:python3|cachyos:python3|endeavouros:python3)
      echo "python" ;;
    *)
      echo "$cmd" ;;
  esac
}

install_packages() {
  local distro="$1"
  shift
  local missing=("$@")
  local pkgs=()

  for item in "${missing[@]}"; do
    pkgs+=("$(map_package "$distro" "$item")")
  done

  case "$distro" in
    pika|debian|ubuntu)
      log "Pacotes a instalar via apt: ${pkgs[*]}"
      if confirm_install "Deseja iniciar a instalação das dependências agora?"; then
        if ! run_cmd sudo apt-get update || ! run_cmd sudo apt-get install -y "${pkgs[@]}"; then
          warn "Alguns pacotes não puderam ser instalados via apt. Continuando com os symlinks..."
        else
          ok "Dependências instaladas."
        fi
      else
        warn "Instalação de pacotes pulada pelo usuário."
      fi
      ;;
    arch|cachyos|endeavouros)
      local aur_helper=""
      if command -v paru >/dev/null 2>&1; then
        aur_helper="paru"
      elif command -v yay >/dev/null 2>&1; then
        aur_helper="yay"
      fi

      if [[ -n "$aur_helper" ]]; then
        log "Pacotes a instalar via $aur_helper: ${pkgs[*]}"
        if confirm_install "Deseja iniciar a instalação das dependências agora?"; then
          if ! run_cmd "$aur_helper" -S --needed "${pkgs[@]}"; then
            warn "Alguns pacotes não puderam ser instalados via $aur_helper. Continuando com os symlinks..."
          else
            ok "Dependências instaladas."
          fi
        fi
      else
        warn "Nenhum helper AUR (paru/yay) encontrado. Instale manualmente: ${pkgs[*]}"
      fi
      ;;
    fedora)
      log "Pacotes a instalar via dnf: ${pkgs[*]}"
      if confirm_install "Deseja iniciar a instalação das dependências agora?"; then
        if ! run_cmd sudo dnf install -y "${pkgs[@]}"; then
          warn "Alguns pacotes não puderam ser instalados via dnf. Continuando com os symlinks..."
        else
          ok "Dependências instaladas."
        fi
      fi
      ;;
    *)
      warn "Distro '$distro' não suportada para instalação automática. Instale manualmente: ${pkgs[*]}"
      ;;
  esac
}

check_dependencies() {
  local missing=()
  local cmds=(niri matugen cava brightnessctl wpctl wl-copy grim wtype pactl notify-send python3)

  if ! command -v qs >/dev/null 2>&1 && ! command -v quickshell >/dev/null 2>&1; then
    missing+=("quickshell")
  fi

  for cmd in "${cmds[@]}"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -eq 0 ]]; then
    ok "Todas as dependências principais foram encontradas."
    return 0
  fi

  warn "Dependências ausentes no PATH: ${missing[*]}"
  local distro
  distro="$(detect_distro)"
  log "Distro detectada: $distro"

  install_packages "$distro" "${missing[@]}"
}

check_optional_dependencies() {
  local optional_cmds=(cliphist nmcli powerprofilesctl wlsunset)
  local missing_opt=()

  for cmd in "${optional_cmds[@]}"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      missing_opt+=("$cmd")
    fi
  done

  if ! command -v wl-screenrec >/dev/null 2>&1 && ! command -v wf-recorder >/dev/null 2>&1; then
    missing_opt+=("wl-screenrec/wf-recorder")
  fi

  if [[ ${#missing_opt[@]} -gt 0 ]]; then
    warn "Dependências opcionais ausentes (recursos extras): ${missing_opt[*]}"
  fi

  if [[ -r /etc/pam.d/login ]]; then
    ok "Serviço PAM 'login' encontrado em /etc/pam.d/login."
  elif [[ -r /etc/pam.d/system-auth || -r /etc/pam.d/common-auth || -r /etc/pam.d/swaylock ]]; then
    warn "Serviço PAM '/etc/pam.d/login' ausente; fallback PAM do sistema encontrado."
  else
    warn "Nenhum serviço PAM utilizável encontrado em /etc/pam.d (esperado: login). A tela de bloqueio não será ativada."
  fi
}

setup_symlinks() {
  run_cmd mkdir -p "$(dirname "$QS_TARGET")"

  if [[ -L "$QS_TARGET" ]]; then
    local current_target
    current_target="$(readlink -f "$QS_TARGET")"
    if [[ "$current_target" == "$QS_SOURCE" ]]; then
      ok "Symlink já aponta para $QS_SOURCE"
    else
      warn "Symlink existente aponta para $current_target"
      run_cmd rm -f "$QS_TARGET"
      run_cmd ln -s "$QS_SOURCE" "$QS_TARGET"
      ok "Symlink atualizado: $QS_TARGET -> $QS_SOURCE"
    fi
  elif [[ -e "$QS_TARGET" ]]; then
    if ! $NO_BACKUP; then
      local backup="${QS_TARGET}.bak.$(date +%Y%m%d-%H%M%S)"
      warn "Diretório existente encontrado. Fazendo backup em: $backup"
      run_cmd mv "$QS_TARGET" "$backup"
    else
      run_cmd rm -rf "$QS_TARGET"
    fi
    run_cmd ln -s "$QS_SOURCE" "$QS_TARGET"
    ok "Symlink criado: $QS_TARGET -> $QS_SOURCE"
  else
    run_cmd ln -s "$QS_SOURCE" "$QS_TARGET"
    ok "Symlink criado: $QS_TARGET -> $QS_SOURCE"
  fi

  if [[ -f "$MATUGEN_TEMPLATE_SRC" ]]; then
    run_cmd mkdir -p "$MATUGEN_DIR"
    run_cmd ln -sf "$MATUGEN_TEMPLATE_SRC" "$MATUGEN_DIR/quickshell-colors.qml"
    ok "Template do matugen linkado em $MATUGEN_DIR/quickshell-colors.qml"
  fi

  if [[ -f "$NIRI_SRC" ]]; then
    run_cmd mkdir -p "$(dirname "$NIRI_TARGET")"
    if [[ -L "$NIRI_TARGET" ]] && [[ "$(readlink -f "$NIRI_TARGET")" == "$NIRI_SRC" ]]; then
      ok "Symlink do Niri já aponta para $NIRI_SRC"
    else
      if [[ -e "$NIRI_TARGET" || -L "$NIRI_TARGET" ]]; then
        if ! $NO_BACKUP; then
          local niri_backup="${NIRI_TARGET}.bak.$(date +%Y%m%d-%H%M%S)"
          warn "Arquivo existente encontrado em $NIRI_TARGET. Fazendo backup em: $niri_backup"
          run_cmd mv "$NIRI_TARGET" "$niri_backup"
        else
          run_cmd rm -f "$NIRI_TARGET"
        fi
      fi
      run_cmd ln -s "$NIRI_SRC" "$NIRI_TARGET"
      ok "Snippet do Niri linkado em $NIRI_TARGET"
    fi
  fi
}

main() {
  log "Iniciando instalação do quickshell-niri (configuração pessoal — testada apenas em Debian)..."
  if ! $LINK_ONLY; then
    check_dependencies
    check_optional_dependencies
  fi
  setup_symlinks

  echo ""
  ok "Configuração concluída!"
  log "Próximos passos:"
  echo "  1. Inclua 'include \"shell.kdl\"' no seu ~/.config/niri/config.kdl"
  echo "     (já inclui autostart do qs e atalho Mod+Space para o Launcher)"
  echo "  2. Teste o shell com: qs"
}

main
