#!/usr/bin/env python3
"""Snapshot selected customizations; never collect the whole home directory."""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent.parent
FILES = '''.bashrc .bash_profile .bash_logout .profile .zshrc .Xresources .gtkrc-2.0
.config/starship.toml .config/mimeapps.list .config/user-dirs.dirs
.config/Code/User/settings.json .config/Code/User/keybindings.json
.config/opencode/opencode.jsonc .config/opencode/tui.json
.config/zed/settings.json .codex/AGENTS.md .agents/AGENTS.md
.claude/CLAUDE.md'''.split()
TREES = '''.config/hypr .config/caelestia .config/quickshell .config/fish
.config/foot .config/kitty .config/rofi .config/fuzzel .config/mako .config/dunst
.config/btop .config/fastfetch .config/yazi .config/ncdu .config/nala
.config/gtk-3.0 .config/gtk-4.0 .config/uwsm .config/i3 .config/cava
.config/Thunar .config/xfce4 .config/xsettingsd .config/qtengine
.config/controller-mode .config/antimicrox .config/pipewire
.config/systemd/user .config/autostart .config/Code/User/snippets
.config/zed/themes .config/spicetify/Themes .config/opencode/skills
.local/share/applications .local/share/caelestia .icons
.codex/skills .codex/rules .agents/skills .claude/commands
Nala controller-mode usb-watch'''.split()
SKIP_DIRS = {'.git', '.system', 'node_modules', '.venv', 'venv', 'build', 'dist',
             '__pycache__', '.cache', '.pytest_cache', 'cache', 'logs', 'History'}
SKIP_NAMES = {'fish_variables', 'mimeinfo.cache', 'intent.cache', '.DS_Store',
              'auth.json', 'credentials.json', 'secrets.json', '.env', '.npmrc'}
SKIP_SUFFIXES = {'.bak', '.pyc', '.pyo', '.log', '.sqlite', '.db', '.lock', '.AppImage',
                 '.exe', '.dll', '.so', '.o', '.a', '.zip', '.tar', '.gz', '.pkg'}
PATTERNS = [
    re.compile(r'-----BEGIN (?:OPENSSH |RSA |EC |DSA )?PRIVATE KEY-----'),
    re.compile(r'\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{35,})\b'),
    re.compile(r'\b(?:AKIA|ASIA)[A-Z0-9]{16}\b'),
    re.compile(r'\bsk-(?:proj-|ant-)?[A-Za-z0-9_-]{24,}\b'),
    re.compile(r'\bxox[baprs]-[A-Za-z0-9-]{20,}\b'),
    re.compile(r'\beyJ[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\b'),
    re.compile(r'https?://[^\s/:]+:[^\s/@]+@'),
]
ASSIGNMENT = re.compile(
    r'''(?ix)(?<![\w.-])(?:[\w.-]{0,64}(?:api[_-]?key|access[_-]?token|auth[_-]?token|client[_-]?secret|password|passwd|private[_-]?key)[\w.-]{0,64})["']?\s*[:=]\s*["']([^"'\n]{8,})["']''')


def findings(data):
    """Return line numbers only, so credentials never enter logs."""
    text = data.decode('utf-8', errors='replace')
    hits = []
    for n, line in enumerate(text.splitlines(), 1):
        if any(p.search(line) for p in PATTERNS):
            hits.append(n)
        for match in ASSIGNMENT.finditer(line):
            value = match[1]
            if re.fullmatch(r'readonly property string connectionParamPassword: \x22password\x22', line.strip()):
                continue
            if not (any(x in value.lower() for x in ['example', 'placeholder', 'your_', 'your-', 'changeme'])
                    or any(x in value for x in ['$', '<', '>', '{', '}', '\\', ' '])
                    ):
                hits.append(n)
    return sorted(set(hits))


def allowed(path):
    return (not any(p in SKIP_DIRS for p in path.parts)
            and path.name not in SKIP_NAMES
            and not path.name.startswith('.env')
            and '.bak' not in path.name
            and path.suffix not in SKIP_SUFFIXES)


def collect(base, rel, result, skipped, ancestors=()):
    path = base / rel
    if not path.exists() or not allowed(rel):
        return
    real = path.resolve()
    if real in ancestors:
        skipped.append({'path': str(rel), 'reason': 'symlink cycle'})
        return
    # Follow selected theme links, but never traverse into credentials or system data.
    if not real.is_relative_to(base.resolve()):
        skipped.append({'path': str(rel), 'reason': 'link outside home'})
        return
    if path.is_dir():
        for child in sorted(path.iterdir()):
            collect(base, rel / child.name, result, skipped, (*ancestors, real))
    elif path.is_file():
        if path.stat().st_size > 20 * 1024 * 1024:
            skipped.append({'path': str(rel), 'reason': 'over 20 MiB'})
            return
        data = path.read_bytes()
        if data.startswith(b'\x7fELF') or data.startswith(b'MZ'):
            skipped.append({'path': str(rel), 'reason': 'application binary'})
            return
        lines = findings(data)
        if lines:
            skipped.append({'path': str(rel), 'reason': 'possible secret', 'lines': lines})
            return
        result[str(rel)] = (data, path.stat().st_mode & 0o777)


def capture(command):
    try:
        p = subprocess.run(command, capture_output=True, text=True, timeout=30, check=True)
        return p.stdout
    except (OSError, subprocess.SubprocessError):
        return None


def snapshot(home, repo):
    result, skipped = {}, []
    for rel in FILES + TREES:
        collect(home, Path(rel), result, skipped)
    # Preserve hand-written launchers, not installed application binaries or entry points.
    for path in sorted((home / '.local/bin').glob('*')):
        if path.is_file() and (not path.is_symlink() or path.name in {'usb-watch', 'zen', 'zen-bin'}):
            if path.open('rb').read(2) == b'#!':
                collect(home, path.relative_to(home), result, skipped)
    # Keep Codex preferences but omit project trust, runtime injection and secret settings.
    config = home / '.codex/config.toml'
    if config.exists():
        section, lines = '', []
        for line in config.read_text().splitlines():
            if line.lstrip().startswith('['):
                section = line.strip().strip('[]')
            if section.startswith(('projects.', 'shell_environment_policy', 'hooks.', 'mcp_servers.node_repl')):
                continue
            if re.search(r'(?i)(token|password|secret|api[_-]?key|credential)', line):
                continue
            lines.append(line)
        data = ('\n'.join(lines).strip() + '\n').encode()
        if findings(data):
            raise SystemExit('Sanitized Codex config still has possible secrets; snapshot stopped.')
        result['.codex/config.toml'] = (data, 0o600)
    # Credential helper setup belongs to the destination machine; save identity/preferences only.
    config = home / '.gitconfig'
    if config.exists():
        include, lines = False, []
        for line in config.read_text().splitlines():
            if line.lstrip().startswith('['):
                include = bool(re.match(r'\[(user|core|init|alias|pull|push|fetch|diff|merge|color)(\s|\])', line))
            if include:
                lines.append(line)
        data = ('\n'.join(lines) + '\n').encode()
        if findings(data):
            raise SystemExit('Git config has possible secrets; snapshot stopped.')
        result['.gitconfig'] = (data, 0o600)
    with tempfile.TemporaryDirectory(prefix='.snapshot-', dir=repo) as tmp:
        stage = Path(tmp) / 'home'
        stage.mkdir()
        manifest = {}
        for rel, (data, mode) in sorted(result.items()):
            dest = stage / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            dest.chmod(mode)
            manifest[rel] = {'sha256': hashlib.sha256(data).hexdigest(), 'mode': mode}
        previous = repo / '.previous-home'
        if previous.exists():
            raise SystemExit('Found .previous-home from an interrupted snapshot; review it first.')
        if (repo / 'home').exists():
            (repo / 'home').rename(previous)
        stage.rename(repo / 'home')
        if previous.exists():
            shutil.rmtree(previous)
    inventory = repo / 'inventory'
    inventory.mkdir(exist_ok=True)
    commands = {'packages-native.txt': ['pacman', '-Qqen'],
                'packages-aur.txt': ['pacman', '-Qqem'],
                'packages-versions.txt': ['pacman', '-Q'],
                'vscode-extensions.txt': ['code', '--list-extensions', '--no-sandbox'],
                'flatpak-apps.txt': ['flatpak', 'list', '--app', '--columns=application']}
    unavailable = []
    for name, cmd in commands.items():
        output = capture(cmd)
        if output is not None:
            (inventory / name).write_text(output)
        else:
            unavailable.append(name)
    if Path('/etc/os-release').exists():
        (inventory / 'os-release').write_bytes(Path('/etc/os-release').read_bytes())
    for name, subpath in [('desktop-interface.dconf', '/org/gnome/desktop/interface/'),
                          ('desktop-keybindings.dconf', '/org/gnome/settings-daemon/plugins/media-keys/')]:
        output = capture(['dconf', 'dump', subpath])
        if output is not None and not findings(output.encode()):
            (inventory / name).write_text(output)
    (repo / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    report = {'captured_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
              'files': len(result), 'bytes': sum(len(v[0]) for v in result.values()),
              'skipped': skipped, 'unavailable_inventory': unavailable}
    (inventory / 'snapshot-report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


def check(repo):
    manifest = json.loads((repo / 'manifest.json').read_text())
    actual = {str(p.relative_to(repo / 'home')) for p in (repo / 'home').rglob('*') if p.is_file()}
    if actual != set(manifest):
        raise SystemExit('Snapshot file list does not match manifest.')
    for rel, info in manifest.items():
        p = repo / 'home' / rel
        if Path(rel).is_absolute() or '..' in Path(rel).parts:
            raise SystemExit('Unsafe path in manifest.')
        if p.is_symlink() or hashlib.sha256(p.read_bytes()).hexdigest() != info['sha256']:
            raise SystemExit(f'Snapshot integrity mismatch: {rel}')
        if findings(p.read_bytes()):
            raise SystemExit(f'Possible secret detected in snapshot: {rel}')
    paths = capture(['git', '-C', str(repo), 'ls-files', '--cached', '--others', '--exclude-standard'])
    candidates = [repo / p for p in paths.splitlines()] if paths else list((repo / 'home').rglob('*'))
    for p in candidates:
        if p.is_file() and findings(p.read_bytes()):
            raise SystemExit(f'Possible secret detected in {p.relative_to(repo)}; check stopped.')
    scanner = shutil.which('gitleaks') or str(Path.home() / '.local/opt/gitleaks/8.30.1/gitleaks')
    if Path(scanner).is_file():
        run = subprocess.run([scanner, 'dir', str(repo), '--config', str(repo / '.gitleaks.toml'),
                              '--redact=100', '--no-banner', '--log-level', 'error'],
                             capture_output=True, timeout=120)
        if run.returncode:
            raise SystemExit('Gitleaks scan failed or found potential secrets. Review with --redact=100 before pushing.')
        print('Gitleaks scan passed.')
    else:
        print('Gitleaks is not installed; using built-in secret-pattern checks.')
    print(f'Integrity and secret-pattern checks passed: {len(manifest)} snapshot files.')


def restore(repo, home, apply=False):
    check(repo)
    manifest = json.loads((repo / 'manifest.json').read_text())
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S.%fZ')
    backup = home / '.local/state/dotfiles/restore-backups' / stamp
    for rel in manifest:
        relative = Path(rel)
        if relative.is_absolute() or '..' in relative.parts:
            raise SystemExit('Unsafe path in manifest.')
        src, dest = repo / 'home' / relative, home / relative
        # Refuse linked parents so a restore cannot write through to unrelated locations.
        if any(p.is_symlink() for p in dest.parents if p != home and home in p.parents):
            raise SystemExit(f'Symlinked parent: {dest}; resolve this link before restoring.')
    for rel, info in manifest.items():
        relative = Path(rel)
        src, dest = repo / 'home' / relative, home / relative
        if not apply:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists() or dest.is_symlink():
            old = backup / relative
            old.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(dest), str(old))
        shutil.copyfile(src, dest)
        dest.chmod(info['mode'])
    print(f'{"Restored" if apply else "Would restore"} {len(manifest)} files to {home}.')
    if apply:
        print(f'Previous files saved under {backup}')
    else:
        print('Preview only. Add --apply to write files. No services are enabled automatically.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['snapshot', 'check', 'restore'])
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    if args.command == 'snapshot':
        snapshot(Path.home(), ROOT)
    elif args.command == 'check':
        check(ROOT)
    else:
        restore(ROOT, Path.home(), args.apply)
