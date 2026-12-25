# Native Windows tools

From the repository root in Windows PowerShell 5.1, run the inventory first:

```powershell
.\windows\check.ps1
.\windows\check.ps1 -AsObject | Where-Object Status -eq Missing
```

This is a report, not a pass/fail gate. It runs version probes on **trusted** local executables and reads metadata. It does not install software, start Chrome, run npm, read a project checkout or change PATH. Review paths before sharing output. Use a clean shell without startup hooks or tool tracing.

[tools.psd1](tools.psd1) defines preferred versions and directories under `%LOCALAPPDATA%\dotfiles\tools`. Targets are layout choices, not exact pins or proof of compatibility. The inventory prefers these directories, then absolute local PATH entries in order, ignoring Store redirects and common temporary/cache directories. Chrome also checks standard install locations. A missing row means absent from that search, not absent everywhere. A failed or unverified probe is not a missing executable.

## Optional setup

```powershell
.\windows\setup.ps1          # preview directories only
.\windows\setup.ps1 -Apply   # create directories and prepend to this process PATH
```

Run in the shell that needs the tools. Only the directories persist. Supply trusted distributions separately, keeping their supporting files together. For example, the Node folder should contain `node.exe` alongside any bundled launchers. Repeat setup to use the directories in a new shell. Close the shell to discard PATH changes; remove only empty directories you no longer need. Neither script changes profiles, persistent environment variables or machine settings.

## Reading the results

- **Build:** Python 3.12 and 3.14 are candidates. A standard-library build still needs its own inputs and configuration and may write output.
- **Additional checks:** Git 2.45+ must accept `--no-lazy-fetch`; history availability is separate. Python checks PyYAML and pypdf distribution metadata in the interpreter's `purelib` without loading site hooks or importing packages. User-site and custom import paths are excluded. Metadata does not prove imports work.
- **Coverage:** verify both Poppler commands, not just an Xpdf text extractor. Node must resolve on the child PATH and support `--test`. Chrome file metadata does not verify an isolated browser launcher or browser coverage.
- **Full suite:** keep Unix-dependent validation on macOS. Native Windows cannot satisfy the audited suite's file locking (`fcntl`), user lookup (`pwd`), resource controls (`resource`) or fixed `/usr/bin/git` path by installing missing packages. This is not a limitation of all Python tests.
- **Release only:** npm and npx versions come from adjacent npm package metadata. Neither is required to build or test. No release runs here.

Run `.\tests\windows.test.ps1` with Git for Windows on PATH for disposable checks using invented inputs. These do not validate any downstream project.
