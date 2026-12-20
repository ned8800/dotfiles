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
sudo dnf install -y chezmoi git && yes | chezmoi init --apply https://github.com/ned8800/dotfiles.git && exec bash -l
```

Future syncs: 
```
chezmoi update
```

## Updating konsave profiles after changing KDE Plasma settings

Save the current KDE config over the existing profile (`-f` overwrites it):

```bash
# dual monitor setup (both monitors connected)
konsave -s kde_plasma_initial_profile_dual_monitor -f

# single monitor setup (only one monitor connected)
konsave -s kde_plasma_initial_profile_mono_monitor -f
```

Export the updated profile(s) into `~/dotfiles` (`-f` overwrites the existing `.knsv`, otherwise konsave creates a new timestamped file):

```bash
konsave -e kde_plasma_initial_profile_dual_monitor -d "$HOME/dotfiles" -f
konsave -e kde_plasma_initial_profile_mono_monitor -d "$HOME/dotfiles" -f
```

Commit and push the updated profiles:

```bash
chezmoi cd
git add dotfiles/kde_plasma_initial_profile_*.knsv
git commit -m "update konsave profiles"
git push
```

On other machines, pull the repo and re-apply:

```bash
chezmoi update
bash ~/.local/share/chezmoi/run_after_refresh-plasma.sh
```

Notes:
- Save the dual profile while both monitors are connected and the mono profile while only one is connected, since konsave captures the monitor layout along with the rest of the KDE config.
- `run_after_refresh-plasma.sh` removes and re-imports the profiles from `~/dotfiles/*.knsv` on each run, so the updated presets are applied automatically.

Future syncs: `chezmoi update`.
