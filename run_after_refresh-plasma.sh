#!/bin/bash

RED='\033[0;31m' # Red color (errors)
GREEN='\033[0;32m' # Green color (success)
CYAN='\033[0;36m' #Cyan color (comments)
WHITE='\033[0;37m' # White color (actions)
ORANGE='\033[38;5;214m' # Orange color (warning)
NC='\033[0m'     # Reset to normal colors

# Print a message framed by separator lines in the same color as the message
print_msg() {
    local color="$1"
    shift
    local dash eq
    dash=$(printf '%*s' 80 '' | tr ' ' '-')
    echo -e "${color}${dash}${NC}"
    echo -e "${color}$*${NC}"
    echo -e "${color}${dash}${NC}"
}

# Make pipx-installed apps (konsave) available in this shell immediately
export PATH="$HOME/.local/bin:$PATH"

# Замена openh264 отключена в скрипте — запустите вручную при необходимости
# "$HOME/.local/bin/scripts/fedora-cisco-403-mitigation.sh"
print_msg "$CYAN" "to replace openh264 codec manually run: $HOME/.local/bin/scripts/fedora-cisco-403-mitigation.sh"

# Resolve KDE utilities regardless of Plasma version (5, 6, 7, ...)
first_cmd() {
    local c
    for c in "$@"; do
        command -v "$c" >/dev/null 2>&1 && { printf '%s\n' "$c"; return 0; }
    done
    return 1
}

KDE_QUIT=$(first_cmd kquitapp7 kquitapp6 kquitapp5 kquitapp)
KDE_START=$(first_cmd kstart7 kstart6 kstart kstart5)
KDE_QDBUS=$(first_cmd qdbus-qt7 qdbus7 qdbus-qt6 qdbus6 qdbus-qt5 qdbus5 qdbus)


# Перезапуск подсистемы клавиатуры Plasma для применения раскладок клавиатуры
# Проверяем наличие KDE_QUIT/KDE_START (утилиты Plasma), иначе пропускаем шаг
if [ -n "$KDE_QUIT" ] && [ -n "$KDE_START" ]; then
    "$KDE_QUIT" kaccess 2>/dev/null && sleep 1 && "$KDE_START" kaccess 2>/dev/null && sleep 1
else
    print_msg "$ORANGE" "kquitapp/kstart is missing, skipping kaccess restart."
fi


# применяем настройки виджетов kde
# скачиваем konsave если его нет
if ! command -v konsave &>/dev/null; then
    print_msg "$ORANGE" "konsave is not installed, installing pipx and konsave to the system."

    command -v pipx &>/dev/null || sudo dnf install pipx -y
    if command -v pipx &>/dev/null; then
        pipx install konsave
        pipx inject konsave setuptools >/dev/null 2>&1 || true
    fi
fi

PROFILES_DIR="$HOME/.config/konsave/profiles"
DUAL="kde_plasma_initial_profile_dual_monitor"
MONO="kde_plasma_initial_profile_mono_monitor"

# Импортируем профиль из dotfiles: на новой машине создаёт пресет,
# на существующей — переимпортирует обновлённый .knsv
import_profile() {
    local name="$1"
    local file="$HOME/dotfiles/$name.knsv"
    local out rc

    if [ ! -f "$file" ]; then
        print_msg "$RED" "Missing profile file: $file"
        return 1
    fi

    print_msg "$WHITE" "Importing konsave profile: $name..."

    # konsave -i отказывается перезаписывать существующий профиль
    rm -rf "${PROFILES_DIR:?}/$name"

    out=$(konsave -i "$file" 2>&1)
    rc=$?

    # konsave возвращает 0 даже при ошибке, а каталог профиля создаётся
    # до распаковки export/ — проверяем код возврата, каталог и маркер успеха
    if [ "$rc" -ne 0 ] || [ ! -d "$PROFILES_DIR/$name" ] || \
       ! grep -q "Profile successfully imported" <<<"$out"; then
        print_msg "$RED" "Failed to import konsave profile: $name"$'\n'"${out}"$'\n'"See ~/.cache/konsave_log.txt for details."
        return 1
    fi

    print_msg "$WHITE" "konsave profile $name imported."
}

# Считаем количество подключенных мониторов
count_monitors() {
    local n

    # KDE Plasma native (Wayland and X11), Plasma 6
    if command -v kscreen-doctor >/dev/null 2>&1; then
        n=$(kscreen-doctor -o 2>/dev/null \
            | sed 's/\x1b\[[0-9;]*m//g' \
            | grep -cE '^[[:space:]]+enabled[[:space:]]*$')
        [ "${n:-0}" -gt 0 ] && { echo "$n"; return; }
    fi

    # X11 / XWayland
    if command -v xrandr >/dev/null 2>&1; then
        n=$(xrandr --listmonitors 2>/dev/null | awk 'NR>1{c++} END{print c+0}')
        [ "${n:-0}" -gt 0 ] && { echo "$n"; return; }
    fi

    # wlroots Wayland (Sway/Hyprland with wlr-randr installed)
    if command -v wlr-randr >/dev/null 2>&1; then
        n=$(wlr-randr --json 2>/dev/null | grep -c '"enabled":[[:space:]]*true')
        [ "${n:-0}" -gt 0 ] && { echo "$n"; return; }
    fi

    # Last resort: DRM connectors (works even without a display server)
    n=$(grep -l '^connected' /sys/class/drm/card*-*/status 2>/dev/null | wc -l)
    [ "${n:-0}" -gt 0 ] && { echo "$n"; return; }

    echo 1
}

if command -v konsave &>/dev/null; then
    # konsave's import extracts files into ~/.local/share and logs to ~/.cache;
    # make sure those exist on a fresh home
    mkdir -p "$HOME/.local/share" "$HOME/.cache"

    # импортируем конфиг чтобы konsave мог его читать
    print_msg "$WHITE" "applying the KDE saved config files for konsave."

    DUAL_OK=0
    MONO_OK=0
    import_profile "$DUAL" && DUAL_OK=1
    import_profile "$MONO" && MONO_OK=1

    MONITORS=$(count_monitors)
    if [ "$MONITORS" -ge 2 ]; then
        PROFILE="$DUAL"
        PROFILE_OK="$DUAL_OK"
        print_msg "$CYAN" "${MONITORS} monitors have been detected. Using the multi-monitor profile..."
    else
        PROFILE="$MONO"
        PROFILE_OK="$MONO_OK"
        print_msg "$CYAN" "${MONITORS} monitor has been detected. Using the single-monitor profile..."
    fi

    if [ "$PROFILE_OK" -eq 1 ]; then
        out=$(konsave -a "$PROFILE" 2>&1)
        rc=$?
        if [ "$rc" -ne 0 ] || ! grep -q "Profile applied successfully" <<<"$out"; then
            print_msg "$RED" "Failed to apply konsave profile: $PROFILE"$'\n'"${out}"$'\n'"See ~/.cache/konsave_log.txt for details."
        else
            print_msg "$WHITE" "Konsave profile $PROFILE applied."
        fi
    else
        print_msg "$RED" "Profile $PROFILE failed to import; skipping konsave apply."
    fi
else
    print_msg "$RED" "konsave is unavailable; skipping KDE profile apply."
fi

# Перезапускаем плазму, чтобы лоток и панели обновились
# Проверяем наличие KDE_QUIT/KDE_START, иначе перезапуск невозможен
if [ -n "$KDE_QUIT" ] && [ -n "$KDE_START" ]; then
    "$KDE_QUIT" plasmashell && sleep 1 && "$KDE_START" plasmashell && sleep 1
else
    print_msg "$ORANGE" "kquitapp/kstart is missing, skipping Plasma restart."
fi

# Ждём ответа plasmashell по D-Bus, но не дольше 10 попыток (5 секунд)
if [ -n "$KDE_QDBUS" ]; then
    PLASMA_READY=0
    for _ in $(seq 1 10); do
        if "$KDE_QDBUS" org.kde.plasmashell /MainApplication org.freedesktop.DBus.Peer.Ping 2>/dev/null; then
            PLASMA_READY=1
            break
        fi
        print_msg "$CYAN" "waiting for Plasma to reload..."
        sleep 0.5
    done
    if [ "$PLASMA_READY" -eq 1 ]; then
        print_msg "$WHITE" "Plasma successfully reloaded"
    else
        print_msg "$ORANGE" "Plasma did not respond within 5 seconds; continuing anyway."
    fi
else
    print_msg "$ORANGE" "qdbus is missing, cannot verify Plasma reload."
fi


# применяем  обои
print_msg "$WHITE" "applying wallpapers..."
# Проверяем, существует ли утилита для обоев kde plasma в системе
if command -v plasma-apply-wallpaperimage &>/dev/null; then
    # Укажите точный путь к картинке, которая у вас синхронизируется через dotfiles
    # Проверяем, что файл обоев существует, прежде чем применять
    if [ -f "$HOME/Pictures/StarrySur_Mac-3.jpg" ]; then
        plasma-apply-wallpaperimage "$HOME/Pictures/StarrySur_Mac-3.jpg"
    else
        print_msg "$ORANGE" "Wallpaper file is missing, skipping this step"
    fi
else
    print_msg "$ORANGE" "plasma-apply-wallpaperimage is missing, skipping this step"
fi

# kitty
if ! command -v kitty &>/dev/null; then
    print_msg "$ORANGE" "kitty is not installed, installing kitty to the system."
    sudo dnf install kitty -y
fi

# installing fzf
if ! command -v fzf &> /dev/null; then
    print_msg "$ORANGE" "fzf is not installed, installing fzf to the system."
    sudo dnf install fzf -y
fi

# zoxide
if ! command -v zoxide &>/dev/null; then
    print_msg "$ORANGE" "zoxide is not installed, installing zoxide to the system."
    sudo dnf install zoxide -y
fi

# pyenv
# if [ ! -d "$HOME/.pyenv" ]; then
#     print_msg "$ORANGE" "pyenv is not installed, installing pyenv to $HOME/.pyenv."
#     sudo dnf install -y git curl gcc make zlib-devel bzip2 bzip2-devel \
#         readline-devel sqlite sqlite-devel openssl-devel xz-devel \
#         libffi-devel tk-devel
#     curl -fsSL https://pyenv.run | bash
# fi

# Ask whether to install a package; installation is handled by a script in the source directory
ask_install() {
    local package="$1"
    local script_name="$2"
    local answer source_dir script

    if command -v "$package" >/dev/null 2>&1 || [ -d "$HOME/.$package" ]; then
        return 0
    fi

    source_dir=$(chezmoi source-path 2>/dev/null || echo "$HOME/.local/share/chezmoi")
    script="$source_dir/$script_name"

    read -r -p "$package is not installed. Install $package? [y/N]: " answer
    case "$answer" in
        [yY]|[yY][eE][sS])
            if [ -x "$script" ]; then
                "$script"
            else
                print_msg "$RED" "install script not found: $script"
            fi
            ;;
        *)
            print_msg "$CYAN" "Skipping $package installation."
            ;;
    esac
}
ask_install pyenv install-pyenv.sh

# opencode
if [ ! -x "$HOME/.opencode/bin/opencode" ]; then
    print_msg "$ORANGE" "opencode is not installed, installing opencode to $HOME/.opencode."
    curl -fsSL https://opencode.ai/install | bash
fi

# Linuxbrew
if [ ! -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    print_msg "$ORANGE" "Linuxbrew is not installed, installing Homebrew on Linux."
    sudo dnf install -y procps-ng curl file git gcc
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# Optional: Go toolchain
if ! command -v go &>/dev/null; then
    print_msg "$ORANGE" "go is not installed, installing golang to the system."
    sudo dnf install golang -y
fi

# Optional: LM Studio CLI
if [ ! -x "$HOME/.lmstudio/bin/lms" ]; then
    print_msg "$ORANGE" "LM Studio CLI is not installed; install LM Studio and run its 'lms' bootstrap."
fi

print_msg "$GREEN" "KDE settings successfully applied. You are good to go!"
print_msg "$ORANGE" "Old KDE cache is still present. Reboot your system to finalize the changes."
