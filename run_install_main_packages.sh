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
    dash="<$(printf '%*s' 78 '' | tr ' ' '-')>"
    echo -e "${color}${dash}${NC}"
    echo -e "${color}$*${NC}"
    echo -e "${color}${dash}${NC}"
}

# Make pipx-installed apps (konsave) available in this shell immediately
export PATH="$HOME/.local/bin:$PATH"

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
