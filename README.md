# Puneet's dotfiles and custom tools

Recovery snapshot for an EndeavourOS / Arch Linux desktop.

`home/` mirrors selected paths under `/home/puneet`. It includes Hyprland and
Caelestia/Quickshell, terminal and shell preferences, GTK themes, editor settings,
custom launchers, user service definitions, agent instructions/skills, and sources
for Nala, controller-mode, and usb-watch when present. Symlinked theme settings
are saved as regular files so they survive the loss of their original checkout.

`inventory/` records installed packages, editor extensions, selected desktop
preferences, the snapshot time, and files skipped by safety checks.
`manifest.json` records file hashes and permissions.

## Update the backup

```bash
cd ~/.local/share/dotfiles
python3 scripts/dotfiles.py snapshot
python3 scripts/dotfiles.py check
git diff --stat
git add -f home inventory manifest.json
git diff --cached --stat
git commit -m "Update customization backup"
git push origin main
```

This is a manual snapshot. Later changes are backed up when you run these commands.
Only explicitly selected paths are collected. Review changes before committing;
pattern checks help catch secrets but cannot detect every possible credential.
`check` also runs Gitleaks when available on PATH or at
`~/.local/opt/gitleaks/8.30.1/gitleaks` (installed on the original machine).
Force-adding the selected snapshot preserves files that upstream `.gitignore`
rules might otherwise omit. Never force-add unrelated home directories.

## Recover on a replacement machine

1. Install Git, Python 3.10+, and GitHub CLI using your system package manager.
2. Run `gh auth login` to sign in to the GitHub account with access to this repo.
3. Clone to a permanent user location:

   ```bash
   mkdir -p ~/.local/share
   gh repo clone MetalCloth/dotfiles ~/.local/share/dotfiles
   cd ~/.local/share/dotfiles
   python3 scripts/dotfiles.py check
   python3 scripts/dotfiles.py restore
   python3 scripts/dotfiles.py restore --apply
   ```

The preview writes nothing. Applying the restore saves existing files under
`~/.local/state/dotfiles/restore-backups/<timestamp>/` before copying snapshot files.
Run it before launching desktop apps. If a destination has a symlinked parent,
move that link aside first; the restore refuses to write through it.

4. Review `inventory/packages-native.txt` and `inventory/packages-aur.txt` to
   reinstall the programs you still want. Version lists document the original
   machine; availability can change. Build your custom tools from their saved
   sources and reinstall application binaries separately.
5. Review absolute `/home/puneet` paths and monitor/input settings for the new machine.
   Some launchers and services refer to tools or scripts outside this snapshot.
   Check those paths before enabling the services. No service is enabled by restore.
6. Sign back into applications and reconnect agent plugins/MCP services.
   The Codex configuration omits credentials, project trust, and injected runtime
   settings. Install Codex first so it can create its current runtime configuration;
   merge saved preferences if a new version uses different settings.

Optional desktop settings can be restored after review with:

```bash
dconf load /org/gnome/desktop/interface/ < inventory/desktop-interface.dconf
dconf load /org/gnome/settings-daemon/plugins/media-keys/ < inventory/desktop-keybindings.dconf
```

## Scope

This preserves customization material, not a full disk or personal-data backup.
It excludes passwords, authentication stores, SSH/GPG private keys, browser
profiles/history, chat/session databases, `.env` files, caches, compiled binaries,
virtual environments, and package dependencies. Generated Fish universal variables
are excluded because they can hold secrets; aliases/functions in config files remain.
The script skips suspicious files and records their paths and line numbers without
copying the suspected value. Third-party code retains its original license files.

This repository is public. Review each update for credentials and personal details.
Keep irreplaceable personal files and recovery keys
in a separate backup. Do not run upstream install scripts without reviewing them.

## Verify recovery

Run `python3 tests/test_dotfiles.py` to check secret detection, selection boundaries,
a restore preview, a full temporary restore with byte/permission comparisons,
backups of overwritten files, and refusal to write through linked parent folders.
The test uses temporary directories and does not restore over your real settings.
