# Agent instructions

## Project

CafeReader — Flutter desktop reading app (Windows-first, Material 3, Riverpod).
Code, comments and UI copy are in English. The repo uses **LF** line endings.

## Definition of done for any code change

1. `flutter analyze <changed files>` — must report `No issues found!`.
2. `flutter build windows --debug --no-pub` — must succeed.
3. **Launch the app in debug mode automatically and tell the user it is open.**
   Do not stop at a successful build.

### Launching debug

```bash
# 1. Kill stale instances first, otherwise the linker fails with LNK1104.
powershell -NoProfile -Command "Get-Process CafeReader -ErrorAction SilentlyContinue | Stop-Process -Force"

# 2. Start the app; redirect to a file inside the workspace so it can be polled.
flutter run -d windows --no-pub > build/run.log 2>&1   # run as a background job
```

- Wait until the log contains `Flutter run key commands.` and
  `A Dart VM Service on Windows is available at: http://...`.
- Report that the window is open and include the VM Service / DevTools URL.
- Keep `flutter run` running afterwards so the user has hot reload; only kill it
  when the user asks, or when you need to rebuild (a running `CafeReader.exe`
  locks the output file).
- Never pipe `flutter run` into `head`/`tail` — the log only shows output after
  the process exits.

## Windows environment pitfalls

- `LINK : fatal error LNK1104: cannot open file ...\CafeReader.exe` — a stale
  `CafeReader.exe` still holds the output. Kill it and rebuild.
- `_createDevFS ... PathAccessException: Creation of temporary directory failed,
  path = 'C:\Users\...\Temp' (errno = 5)` — the workspace (and therefore every
  built exe) carries a `Low Mandatory Level` label, so the app runs at Low
  integrity and cannot write `%TEMP%` or `%APPDATA%`. Repair with:

  ```bash
  icacls "C:\Users\Administrator\Music\flutter\cafereader" /setintegritylevel (OI)(CI)M
  icacls "build/windows/x64/runner/Debug/CafeReader.exe" | grep "Mandatory Label"   # expect Medium
  ```

- The workspace must keep full file access for `flutter run` to work; confined
  modes can re-apply the Low integrity label.
- When rewriting files from scripts on Windows, avoid converting LF to CRLF
  (Python: `open(..., newline='\n')` or write in binary), otherwise the whole
  file shows up as changed in `git diff`.

### `Permission denied` inside the workspace (the sandbox, not ACLs)

Do not read this as a slow build. Symptoms, seen when the session's DSH file
policy is `workspace-write` but the confinement cannot provision its grant:

- Writes *inside* the workspace fail with `Permission denied`, even
  `echo hi > probe.txt`, while `%TEMP%` stays writable. The tool reports
  `[sandbox: file access denied under workspace-write mode]`.
- `flutter analyze`, `flutter build` and `dart format` print nothing for
  minutes and never finish — the tool is blocked writing `.dart_tool/` or
  `build/`, not compiling. Piping them into `tail`/`head` hides that they are
  stuck, so redirect to a log file and poll it instead.
- `tasklist` answers `ERROR: Access denied` and `Get-Process` silently returns
  nothing, because the same confinement also blocks process queries.

Confirm it is the sandbox and not the files before changing anything:

```bash
cd /c/Users/Administrator/Music/flutter/cafereader
echo hi > probe.txt; echo "exit=$?"      # Permission denied => sandbox, not ACLs
```

Then run the `diagnose-windows-sandbox-acl` skill's script **once**, unconfined.
If it prints `VERDICT=NOT_THIS_CLASS` / `SUMMARY FIXED=0` with `writeDac` and
`writeOwner` both `true`, the ACLs are healthy — the signed-in user already has
`FullControl` on the workspace, and the workspace keeps its normal Medium
integrity label. Never "fix" this with `icacls`, `takeown` or by editing ACLs by
hand, and never loop-retry the blocked command. Delete the `-Out` report
directory the script created, since nothing was repaired.

The actual fix belongs to the user: ask them to switch this session to **full
access** (完全权限), then rerun the same command. It completes in seconds
(`flutter build windows --debug` ≈ 15 s) because the Flutter tool also writes
outside the workspace — SDK cache and `%LOCALAPPDATA%` — which
`workspace-write` never allows. Do not escalate per command; the permission
mode is the thing that must change.