#!/bin/bash

RED='\033[0;31m' # Red color (errors)
GREEN='\033[0;32m' # Green color (success)
CYAN='\033[0;36m' #Cyan color (comments)
ORANGE='\033[38;5;214m' # Orange color (warning)
NC='\033[0m'     # Reset to normal colors

# Make pipx-installed apps (konsave) available in this shell immediately
export PATH="$HOME/.local/bin:$PATH"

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
    echo -e "${ORANGE} kquitapp/kstart is missing, skipping kaccess restart. ${NC}"
fi


# применяем настройки виджетов kde
# скачиваем konsave если его нет
if ! command -v konsave &>/dev/null; then
    echo -e "${ORANGE} konsave is not installed, installing pipx and konsave to the system. ${NC}"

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
        echo -e "${RED}Missing profile file: $file${NC}"
        return 1
    fi

    echo -e "${CYAN} Importing konsave profile: $name... ${NC}"

    # konsave -i отказывается перезаписывать существующий профиль
    rm -rf "${PROFILES_DIR:?}/$name"

    out=$(konsave -i "$file" 2>&1)
    rc=$?

    # konsave возвращает 0 даже при ошибке, а каталог профиля создаётся
    # до распаковки export/ — проверяем код возврата, каталог и маркер успеха
    if [ "$rc" -ne 0 ] || [ ! -d "$PROFILES_DIR/$name" ] || \
       ! grep -q "Profile successfully imported" <<<"$out"; then
        echo -e "${RED}Failed to import konsave profile: $name${NC}"
        echo -e "${RED}${out}${NC}"
        echo -e "${RED}See ~/.cache/konsave_log.txt for details.${NC}"
        return 1
    fi

    echo -e "${GREEN} Konsave profile $name imported. ${NC}"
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
    echo -e "${CYAN} applying the KDE saved config files for konsave. ${NC}"

    DUAL_OK=0
    MONO_OK=0
    import_profile "$DUAL" && DUAL_OK=1
    import_profile "$MONO" && MONO_OK=1

    MONITORS=$(count_monitors)
    if [ "$MONITORS" -ge 2 ]; then
        PROFILE="$DUAL"
        PROFILE_OK="$DUAL_OK"
        echo -e "${CYAN} ${MONITORS} monitors have been detected. Using the multi-monitor profile... ${NC}"
    else
        PROFILE="$MONO"
        PROFILE_OK="$MONO_OK"
        echo -e "${CYAN} ${MONITORS} monitor has been detected. Using the single-monitor profile... ${NC}"
    fi

    if [ "$PROFILE_OK" -eq 1 ]; then
        out=$(konsave -a "$PROFILE" 2>&1)
        rc=$?
        if [ "$rc" -ne 0 ] || ! grep -q "Profile applied successfully" <<<"$out"; then
            echo -e "${RED}Failed to apply konsave profile: $PROFILE${NC}"
            echo -e "${RED}${out}${NC}"
            echo -e "${RED}See ~/.cache/konsave_log.txt for details.${NC}"
        else
            echo -e "${GREEN} Konsave profile $PROFILE applied. ${NC}"
        fi
    else
        echo -e "${RED}Profile $PROFILE failed to import; skipping konsave apply.${NC}"
    fi
else
    echo -e "${RED}konsave is unavailable; skipping KDE profile apply.${NC}"
fi

# Перезапускаем плазму, чтобы лоток и панели обновились
# Проверяем наличие KDE_QUIT/KDE_START, иначе перезапуск невозможен
if [ -n "$KDE_QUIT" ] && [ -n "$KDE_START" ]; then
    "$KDE_QUIT" plasmashell && sleep 1 && "$KDE_START" plasmashell && sleep 1
else
    echo -e "${ORANGE} kquitapp/kstart is missing, skipping Plasma restart. ${NC}"
fi

# Ждём ответа plasmashell по D-Bus, но не дольше 10 попыток (5 секунд)
if [ -n "$KDE_QDBUS" ]; then
    PLASMA_READY=0
    for _ in $(seq 1 10); do
        if "$KDE_QDBUS" org.kde.plasmashell /MainApplication org.freedesktop.DBus.Peer.Ping 2>/dev/null; then
            PLASMA_READY=1
            break
        fi
        echo -e "${CYAN} waiting for Plasma to reload... ${NC}"
        sleep 0.5
    done
    if [ "$PLASMA_READY" -eq 1 ]; then
        echo -e "${GREEN} Plasma successfully reloaded ${NC}"
    else
        echo -e "${ORANGE} Plasma did not respond within 5 seconds; continuing anyway. ${NC}"
    fi
else
    echo -e "${ORANGE} qdbus is missing, cannot verify Plasma reload. ${NC}"
fi


# применяем  обои
echo -e "${CYAN} applying wallpapers... ${NC}"
# Проверяем, существует ли утилита для обоев kde plasma в системе
if command -v plasma-apply-wallpaperimage &>/dev/null; then
    # Укажите точный путь к картинке, которая у вас синхронизируется через dotfiles
    # Проверяем, что файл обоев существует, прежде чем применять
    if [ -f "$HOME/Pictures/StarrySur_Mac-3.jpg" ]; then
        plasma-apply-wallpaperimage "$HOME/Pictures/StarrySur_Mac-3.jpg"
    else
        echo -e "${ORANGE} Wallpaper file is missing, skipping this step ${NC}"
    fi
else
    echo -e "${ORANGE} plasma-apply-wallpaperimage is missing, skipping this step ${NC}"
fi

# kitty
if ! command -v kitty &>/dev/null; then
    echo -e "${ORANGE} kitty is not installed, installing kitty to the system. ${NC}"
    sudo dnf install kitty -y
fi

# installing fzf
if ! command -v fzf &> /dev/null; then
    echo -e "${ORANGE} fzf is not installed, installing fzf to the system. ${NC}"
    sudo dnf install fzf -y
fi

# zoxide
if ! command -v zoxide &>/dev/null; then
    echo -e "${ORANGE} zoxide is not installed, installing zoxide to the system. ${NC}"
    sudo dnf install zoxide -y
fi

# pyenv
if [ ! -d "$HOME/.pyenv" ]; then
    echo -e "${ORANGE} pyenv is not installed, installing pyenv to $HOME/.pyenv. ${NC}"
    sudo dnf install -y git curl gcc make zlib-devel bzip2 bzip2-devel \
        readline-devel sqlite sqlite-devel openssl-devel xz-devel \
        libffi-devel tk-devel
    curl -fsSL https://pyenv.run | bash
fi

# opencode
if [ ! -x "$HOME/.opencode/bin/opencode" ]; then
    echo -e "${ORANGE} opencode is not installed, installing opencode to $HOME/.opencode. ${NC}"
    curl -fsSL https://opencode.ai/install | bash
fi

# Linuxbrew
if [ ! -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    echo -e "${ORANGE} Linuxbrew is not installed, installing Homebrew on Linux. ${NC}"
    sudo dnf install -y procps-ng curl file git gcc
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# Optional: Go toolchain
if ! command -v go &>/dev/null; then
    echo -e "${ORANGE} go is not installed, installing golang to the system. ${NC}"
    sudo dnf install golang -y
fi

# Optional: LM Studio CLI
if [ ! -x "$HOME/.lmstudio/bin/lms" ]; then
    echo -e "${ORANGE} LM Studio CLI is not installed; install LM Studio and run its 'lms' bootstrap. ${NC}"
fi

echo -e "${GREEN} KDE settings successfully applied. You are good to go! ${NC}"
echo -e "${RED} Old KDE cache is still present. Reboot your system to finalize the changes. ${NC}"
