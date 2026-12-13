#!/usr/bin/env python3
"""Build standalone desktop launchers with the standard Python 3 library."""

import base64
import textwrap
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
PAYLOAD_MARKER = "__FOCUS_GRID_HTML__"

# Run ordinary PowerShell commands directly. Data from the filesystem is passed
# through environment variables and never interpolated into PowerShell source.
WINDOWS_INSTALL = r"""
$ErrorActionPreference = 'Stop';
$folder = Join-Path $env:LOCALAPPDATA 'FocusGrid';
[IO.Directory]::CreateDirectory($folder) | Out-Null;
$target = Join-Path $folder 'index.html';
$launcher = [IO.File]::ReadAllText($env:FOCUS_GRID_LAUNCHER);
$marker = '__FOCUS_GRID_HTML__';
$data = [Convert]::FromBase64String($launcher.Substring($launcher.LastIndexOf($marker) + $marker.Length));
$temp = Join-Path $folder ([IO.Path]::GetRandomFileName());
try {
    [IO.File]::WriteAllBytes($temp, $data);
    if ([IO.File]::Exists($target)) {
        [IO.File]::Replace($temp, $target, [System.Management.Automation.Language.NullString]::Value);
    } else {
        try { [IO.File]::Move($temp, $target) }
        catch [IO.IOException] {
            if (![IO.File]::Exists($target)) { throw };
            [IO.File]::Replace($temp, $target, [System.Management.Automation.Language.NullString]::Value);
        }
    }
} finally {
    if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
};
$browsers = @('Microsoft\Edge\Application\msedge.exe','Google\Chrome\Application\chrome.exe');
foreach ($relative in $browsers) {
    foreach ($root in @(${env:ProgramFiles(x86)},$env:ProgramFiles,$env:LOCALAPPDATA)) {
        if (!$root) { continue };
        $browser = Join-Path $root $relative;
        if ([IO.File]::Exists($browser)) {
            $url = ([Uri]::new($target)).AbsoluteUri;
            Start-Process -FilePath $browser -ArgumentList ('--app=' + $url);
            exit 0;
        }
    }
};
Start-Process -FilePath $target;
"""

WINDOWS_START = r"""@echo off
setlocal DisableDelayedExpansion
set "FOCUS_GRID_LAUNCHER=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "{command}"
if errorlevel 1 (
  echo.
  echo Focus Grid could not start. Review the error above.
  pause
  exit /b 1
)
exit /b 0
"""

MAC_START = r'''#!/bin/bash
set -eu
umask 077
folder="$HOME/Library/Application Support/FocusGrid"
target="$folder/index.html"
/bin/mkdir -p "$folder"
temp=$(/usr/bin/mktemp "$folder/.index.XXXXXXXX")
trap '/bin/rm -f "$temp"' EXIT
/usr/bin/base64 -D > "$temp" <<'__FOCUS_GRID_HTML__'
'''

MAC_END = r'''
/bin/mv -f "$temp" "$target"

# Turn the local path into a file URL, including Unicode and URL delimiters.
file_url() {
    local LC_ALL=C
    local path="$1" i ch byte
    printf 'file://'
    for ((i=0; i<${#path}; i++)); do
        ch=${path:i:1}
        case "$ch" in
            [a-zA-Z0-9/._~-]) printf '%s' "$ch" ;;
            *)
                printf -v byte '%d' "'$ch"
                printf '%%%02X' "$(( byte & 255 ))"
                ;;
        esac
    done
}

for name in "Google Chrome" "Microsoft Edge"; do
    for directory in "/Applications" "$HOME/Applications"; do
        binary="$directory/$name.app/Contents/MacOS/$name"
        if [[ -x "$binary" ]]; then
            /usr/bin/nohup "$binary" "--app=$(file_url "$target")" </dev/null >/dev/null 2>&1 &
            exit 0
        fi
    done
done
/usr/bin/open "$target"
'''


def write_launchers(html: bytes, destination: Path) -> None:
    """Create a downloadable Windows file and Finder-friendly macOS archive."""
    destination.mkdir(parents=True, exist_ok=True)
    payload = "\n".join(textwrap.wrap(base64.b64encode(html).decode("ascii"), 76))

    powershell = " ".join(line.strip() for line in WINDOWS_INSTALL.splitlines()).strip()
    head = WINDOWS_START.format(command=powershell)
    windows = f"{head}{PAYLOAD_MARKER}\n{payload}\n"
    (destination / "FocusGrid.cmd").write_bytes(windows.replace("\n", "\r\n").encode("ascii"))

    mac = f"{MAC_START}{payload}\n{PAYLOAD_MARKER}\n{MAC_END}".encode("utf-8")
    mac_path = destination / "FocusGrid.command"
    mac_path.write_bytes(mac)
    mac_path.chmod(0o755)

    # Raw browser downloads lose executable permissions. Finder restores them
    # from ZIP metadata. A fixed archive timestamp keeps rebuilds reproducible.
    entry = ZipInfo(mac_path.name, (2024, 1, 1, 0, 0, 0))
    entry.create_system = 3
    entry.external_attr = 0o100755 << 16
    entry.compress_type = ZIP_DEFLATED
    with ZipFile(destination / "FocusGrid-macOS.zip", "w") as archive:
        archive.writestr(entry, mac)


if __name__ == "__main__":
    write_launchers((ROOT / "src/index.html").read_bytes(), ROOT / "dist")
