# dotfiles
dotfiles repo

## 1. Install chezmoi + git
```bash
sudo dnf install -y chezmoi git
```

## 2. Clone the dotfiles repo into `~/.local/share/chezmoi`
```bash
chezmoi init https://github.com/ned8800/dotfiles.git
```

## 3. Apply dotfiles (runs `run_after_refresh-plasma.sh` automatically)
```bash
chezmoi apply
```

## 4. Reload shell so `.bashrc` / `PATH` changes take effect
```bash
exec bash -l
```

### One-liner:
```bash
sudo dnf install -y chezmoi git && chezmoi init --apply https://github.com/ned8800/dotfiles.git && exec bash -l
```

Future syncs: `chezmoi update`.
