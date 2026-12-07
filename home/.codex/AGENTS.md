## Software installation locations

- Install and download applications and shared tools into permanent user-wide locations, accessible across all Codex tasks.
- Never store application binaries, installers, shared runtimes, or application configuration inside a Codex task/conversation directory unless the user explicitly requests a project-local installation.
- Prefer `~/.local/opt/<app>` for portable applications, `~/.local/bin` for launchers, `~/.local/share/applications` for desktop entries, and standard application data/cache directories for persistent state.
