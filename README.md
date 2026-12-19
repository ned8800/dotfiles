# dotfiles
dotfiles repo

# 1. Install chezmoi + git
sudo dnf install -y chezmoi git

# 2. Clone the dotfiles repo into ~/.local/share/chezmoi
chezmoi init https://github.com/ned8800/dotfiles.git

# 3. Apply dotfiles (runs run_after_refresh-plasma.sh automatically)
chezmoi apply

# 4. Reload shell so .bashrc / PATH changes take effect
exec bash -l
One-liner:
sudo dnf install -y chezmoi git && chezmoi init --apply https://github.com/ned8800/dotfiles.git && exec bash -l
Future syncs: chezmoi update.
