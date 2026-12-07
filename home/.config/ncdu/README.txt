ncdu Disk Explorer

ncdu [directory]       Your usual terminal, with the improved ncdu defaults.
ncdu-view [directory]  Dedicated midnight-themed window; defaults to Home.

Arrow keys / hjkl  Navigate
s / n / C         Sort by size / name / item count
m / M             Show modification times / sort by latest modification
i                 Inspect size, ownership, permissions and timestamps
g / c             Cycle usage bars / toggle item counts
r                 Refresh the current directory
?                 Built-in help
q                 Quit
d                 Confirm, then send the selection to the desktop Trash

Restore deleted items using your file manager's Trash. If Trash is unavailable,
the deletion fails; there is no fallback to permanent removal. Trashed items
still consume disk space until you empty Trash.

Hidden files, caches and Git directories remain included in disk totals.
Linux virtual kernel filesystems are excluded. Normal mount points are included
unless --one-file-system is supplied (the System Disk launcher uses it).

Use --ignore-config for stock ncdu behavior. Command-line options override the
saved defaults. Four scan threads are configured. Themed launchers use Foot;
no terminal-wide or desktop theme changes are made.
