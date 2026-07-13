# OCX Bar

OCX Bar is a native macOS menu bar companion for [opencodex](https://github.com/lidge-jun/opencodex). It discovers an existing `ocx` installation and provides quick service controls plus native views for providers, models, usage, logs, and maintenance.

OCX Bar does **not** bundle, replace, or uninstall opencodex. `ocx` remains the source of truth for `~/.opencodex`, authentication, services, and Codex integration.

## Requirements

- macOS 14 or newer
- opencodex 2.7.8 or newer

```sh
npm install -g @bitkyc08/opencodex
```

## Build and run

The project uses Swift Package Manager and works with the Command Line Tools.

```sh
./script/build_and_run.sh
./script/build_and_run.sh --verify
./script/test.sh

# Also exercise the installed ocx and its health endpoint
OCX_INTEGRATION_TEST=1 ./script/test.sh
```

The app looks for `ocx` in this order:

1. A path selected in OCX Bar
2. `command -v ocx` from the login shell
3. `/opt/homebrew/bin/ocx`
4. `/usr/local/bin/ocx`

It never edits `~/.opencodex` directly. Read operations use the local management API advertised by `ocx status --json`; operational changes use the installed `ocx` executable or its management API.

## Release artifacts

GitHub Actions runs the dependency-free self-test harness, builds arm64 and x86_64 binaries, combines them into a Universal app, and creates a DMG. Tagged builds can be Developer ID signed and notarized when the repository signing secrets are configured; otherwise the artifact is ad-hoc signed for development.

## License

MIT. OCX Bar is an independent companion project and is not part of opencodex.
