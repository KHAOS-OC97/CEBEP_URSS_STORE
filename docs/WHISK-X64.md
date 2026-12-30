# CEBEP URSS Alt+Tab x64

This build workflow packages the upstream Whisk project for **native Windows x64 (Intel/AMD)**.

## What the workflow does

- Builds on a Windows Server 2022 x64 GitHub-hosted runner with the MSVC x64 linker.
- Checks out a pinned upstream Whisk commit so builds are reproducible.
- Changes only the temporary build copy of the Windows application manifest from ARM64 to AMD64.
- Runs the `whisk-core` tests on the x64 Windows runner.
- Builds the Windows application for `x86_64-pc-windows-msvc`.
- Verifies the resulting PE machine type is `0x8664` and runs the executable's `--version` smoke test.
- Packages the executable and the original MIT license notice.

## Build and download

The workflow is `.github/workflows/compilar-alttab-x64.yml`.

- A pull request runs the build and uploads a test artifact.
- After the workflow is merged into `main`, open **Actions → CEBEP Alt+Tab x64 → Run workflow** to build and publish a GitHub Release.
- The release contains `CEBEP_URSS_ALT+TAB-x64.zip` and its SHA-256 checksum.

## Compatibility status

The x64 build is compiled natively for Windows x64 and is not an ARM binary or an emulated ARM process. The upstream project describes itself as a Windows 11 application. A successful CI build and smoke test do not replace testing the global Alt+Tab hook, window activation, live previews, multiple monitors, games, remote desktop, sleep/resume, and tray behavior on physical Intel/AMD Windows PCs. Treat the first x64 release as a test build until those checks have been completed.

The upstream implementation is by Arunjay Agrawal and remains under the MIT License. The full upstream license is included in every package.
