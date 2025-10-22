You can build this with Swift Package Manager.

```bash
swift build -c release
```

You'll end up with the binary in `.build/arm64-apple-macosx/release`.

# Issues

The preferences window opens behind other ones. This is apparently a known problem with `MenuBarExtra` and `SettingsLink` and I cannot be bothered to figure it out.
