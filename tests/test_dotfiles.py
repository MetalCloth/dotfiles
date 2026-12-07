import contextlib
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import tempfile

repo = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('dotfiles', repo / 'scripts/dotfiles.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

# High-confidence patterns and literal credential assignments are caught.
assert m.findings(('export API_KEY="sk-' + 'a' * 36 + '"').encode())
assert m.findings(b'password = "' + b'THISISAREALPASSWORD' + b'"')
assert not m.findings(b'api_key = "${API_KEY}"')
assert not m.allowed(Path('.env.local'))
assert not m.allowed(Path('app/node_modules/file.js'))

# Selection follows safe theme links but rejects secrets and external links.
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    (home / 'theme').mkdir()
    (home / 'theme/style.conf').write_text('color=blue\n')
    (home / 'config').symlink_to(home / 'theme', target_is_directory=True)
    (home / 'theme/private.conf').write_text('password = "' + 'THISISAREALPASSWORD' + '"')
    (home / 'theme/outside').symlink_to('/etc/passwd')
    (home / 'theme/cycle').symlink_to(home / 'theme', target_is_directory=True)
    files, skipped = {}, []
    m.collect(home, Path('config'), files, skipped)
    assert set(files) == {'config/style.conf'}
    assert {x['reason'] for x in skipped} == {'possible secret', 'link outside home', 'symlink cycle'}

# Recover the actual snapshot into an empty home; compare every byte and mode.
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    manifest = json.loads((repo / 'manifest.json').read_text())
    with contextlib.redirect_stdout(io.StringIO()):
        m.restore(repo, home)
    assert not list(home.iterdir()), 'Preview must not write files'
    original = b'original shell config\n'
    (home / '.bashrc').write_bytes(original)
    with contextlib.redirect_stdout(io.StringIO()):
        m.restore(repo, home, apply=True)
    backups = list((home / '.local/state/dotfiles/restore-backups').glob('*/.bashrc'))
    assert len(backups) == 1 and backups[0].read_bytes() == original
    for rel, info in manifest.items():
        dest = home / rel
        assert hashlib.sha256(dest.read_bytes()).hexdigest() == info['sha256'], rel
        assert dest.stat().st_mode & 0o777 == info['mode'], rel

# Preflight rejects linked parents before overwriting any destination.
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    (home / 'elsewhere').mkdir()
    (home / '.config').symlink_to(home / 'elsewhere', target_is_directory=True)
    (home / '.bashrc').write_bytes(b'keep me')
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            m.restore(repo, home, apply=True)
    except SystemExit as exc:
        assert 'Symlinked parent' in str(exc)
    else:
        raise AssertionError('Expected symlink refusal')
    assert (home / '.bashrc').read_bytes() == b'keep me'
    assert not list((home / 'elsewhere').iterdir())

print(f'PASS: secret detection, safe selection, dry run, {len(manifest)} restored files, permissions, overwrite backup, symlink preflight.')
