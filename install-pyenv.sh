#!/bin/bash

RED='\033[0;31m' # Red color (errors)
GREEN='\033[0;32m' # Green color (success)
ORANGE='\033[38;5;214m' # Orange color (warning)
NC='\033[0m'     # Reset to normal colors

if [ -d "$HOME/.pyenv" ]; then
    echo -e "${GREEN} pyenv is already installed at $HOME/.pyenv. ${NC}"
    exit 0
fi

echo -e "${ORANGE} pyenv is not installed, installing build dependencies and pyenv to $HOME/.pyenv. ${NC}"
sudo dnf install -y git curl gcc make zlib-devel bzip2 bzip2-devel \
    readline-devel sqlite sqlite-devel openssl-devel xz-devel \
    libffi-devel tk-devel || exit 1

curl -fsSL https://pyenv.run | bash

if [ ! -d "$HOME/.pyenv" ]; then
    echo -e "${RED} failed to install pyenv to $HOME/.pyenv. ${NC}" >&2
    exit 1
fi

echo -e "${GREEN} pyenv installed successfully at $HOME/.pyenv. ${NC}"
