# rectangled

rectangled is a fork of Ryan Hanson's [Rectangle](https://github.com/rxhanson/Rectangle),
a macOS window manager based on Eric Czarny's Spectacle. It runs as a headless
LaunchAgent, moves and resizes windows with global keyboard shortcuts, and
reads its settings from a TOML file at startup. It builds with Swift Package
Manager and Apple's Command Line Tools.

## Installation

Requires macOS 14 or later and Swift 6. Install Apple's Command Line Tools
with `xcode-select --install` if needed. From the repository directory, run:

```sh
make install-service
```

This installs the executable at `~/.local/bin/rectangled` and registers a
LaunchAgent at `~/Library/LaunchAgents/dev.alejgr.rectangled.plist`. The service
starts when you log in. To customize the install prefix or service label, set
`PREFIX` or `LABEL` and use the same values for subsequent service commands.

In **System Settings → Privacy & Security → Accessibility**, add the installed
executable and grant access. Press **⌘⇧G** in the file picker to enter its path.
Then run `make restart`.

The installer uses ad hoc signing by default. To preserve the executable's
signing identity across rebuilds, create a self-signed Code Signing certificate
in your login keychain. Use the same identity and install path for each update.
[Apple's instructions](https://support.apple.com/guide/keychain-access/kyca8916/mac)

```sh
security find-identity -v -p codesigning
make install-service SIGN_IDENTITY="rectangled Local"
```

To update the executable, run `make install` with the same `SIGN_IDENTITY`,
then run `make restart`.

## Configuration

Defaults apply when there is no configuration file. Copy
[config.example.toml](config.example.toml) to `~/.config/rectangled/config.toml`
to customize settings or shortcuts. If `XDG_CONFIG_HOME` is an absolute path,
rectangled looks for `$XDG_CONFIG_HOME/rectangled/config.toml` first. The example
documents the options and defaults.

Run `make restart` after editing the file. Configuration diagnostics appear
in the service log. To migrate from Rectangle, copy the settings and shortcuts
you want to keep into the TOML file.

## Service and development commands

| Task | Command |
| --- | --- |
| Check service status | `make status` |
| Restart the service | `make restart` |
| Follow the service log | `make logs` |
| Remove the LaunchAgent | `make uninstall-service` |
| Build and test | `make build` and `make test` |
| Regenerate the example configuration | `make example` |
| Check the example configuration | `make check-example` |
| Measure build size and development process resources | `make bench-dev` |
| Measure daemon resources | `make bench` in a graphical session with Accessibility access and the installed service stopped |

To log window action timings, set `RECTANGLED_DEBUG=1` under
`EnvironmentVariables` in the installed plist and reload the LaunchAgent.

[MIT license](LICENSE) · [Third-party notices](NOTICE.md)
