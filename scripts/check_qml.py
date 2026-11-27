#!/usr/bin/env python3
"""Static QML lint, layer boundary, and design-token guard for MARATHON Tactical."""

import os
import re
import shutil
import subprocess
import sys
import sysconfig
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parent.parent
HEX_RE = re.compile(r'["\']#[0-9A-Fa-f]{6,8}["\']')
QUICKSHELL_RE = re.compile(r"\bimport\s+Quickshell\b")
MOCK_IMPORT_RE = re.compile(r"preview[/\\]mocks|preview\.mocks")
SHELL_EXEC_RE = re.compile(r"\bsh\s+-c\b")
QT5_VERSION_RE = re.compile(r"\b(?:1\.0|5\.\d+)\b")


def _run_probe(cmd: list[str], timeout: float = 5.0) -> str | None:
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if res.returncode != 0:
        return None
    return (res.stdout + "\n" + res.stderr).strip()


def _qt6_dirs() -> tuple[list[Path], Path | None]:
    dirs: list[Path] = []
    qml_import_dir: Path | None = None

    qtpaths_candidates = [
        shutil.which("qtpaths6"),
        "/usr/lib/qt6/bin/qtpaths6",
        "/usr/lib64/qt6/bin/qtpaths6",
    ]
    for qp in qtpaths_candidates:
        if not qp or not Path(qp).is_file():
            continue
        for prop in ("QT_HOST_BINS", "QT_INSTALL_BINS"):
            out = _run_probe([qp, "--query", prop])
            if out:
                p = Path(out.splitlines()[0].strip())
                if p.is_dir() and p not in dirs:
                    dirs.append(p)
        qml_out = _run_probe([qp, "--query", "QT_INSTALL_QML"])
        if qml_out and qml_import_dir is None:
            p = Path(qml_out.splitlines()[0].strip())
            if p.is_dir():
                qml_import_dir = p

    for std_bin in (Path("/usr/lib/qt6/bin"), Path("/usr/lib64/qt6/bin"), Path("/usr/libexec/qt6")):
        if std_bin.is_dir() and std_bin not in dirs:
            dirs.append(std_bin)

    if qml_import_dir is None:
        for std_qml in (Path("/usr/lib/qt6/qml"), Path("/usr/lib64/qt6/qml")):
            if std_qml.is_dir():
                qml_import_dir = std_qml
                break

    for scheme in ("nt_user", "posix_user", "nt", "posix_prefix"):
        p = sysconfig.get_path("scripts", scheme)
        if p:
            path = Path(p)
            if path.is_dir() and path not in dirs:
                dirs.append(path)
    py_scripts = Path(sys.executable).parent / "Scripts"
    if py_scripts.is_dir() and py_scripts not in dirs:
        dirs.append(py_scripts)

    return dirs, qml_import_dir


def _is_qt6_tool(candidate: str) -> bool:
    name = Path(candidate).name.lower()
    if "pyside6" in name or name.endswith("6") or name.endswith("6.exe"):
        return True
    out = _run_probe([candidate, "--version"])
    if out is None:
        return True
    if QT5_VERSION_RE.search(out):
        return False
    return True


def find_qt_tool(*names: str) -> str | None:
    qt6_dirs, _ = _qt6_dirs()
    preferred = [n for n in names if "pyside6" in n.lower() or "6" in Path(n).stem.lower()]
    generic = [n for n in names if n not in preferred]

    # 1. Explicit Qt6 / PySide6 binary names in PATH and candidate dirs
    for name in preferred:
        found = shutil.which(name)
        if found:
            return found
        for base in qt6_dirs:
            cand = base / name
            if cand.is_file():
                return str(cand)

    # 2. Generic names inside explicit Qt6 / Python script directories BEFORE generic PATH
    #    (avoids picking up Qt5 /usr/bin/qmllint when Qt6 tools reside in /usr/lib/qt6/bin).
    for base in qt6_dirs:
        for name in generic:
            cand = base / name
            if cand.is_file() and _is_qt6_tool(str(cand)):
                return str(cand)

    for name in generic:
        found = shutil.which(name)
        if found and _is_qt6_tool(found):
            return found

    return None


def main() -> int:
    core_qml: list[Path] = []
    for folder in ("ui", "preview"):
        d = REPO_ROOT / folder
        if d.is_dir():
            core_qml.extend(sorted(d.rglob("*.qml")))

    shell_qml: list[Path] = []
    root_shell = REPO_ROOT / "shell.qml"
    if root_shell.is_file():
        shell_qml.append(root_shell)
    shell_dir = REPO_ROOT / "shell"
    if shell_dir.is_dir():
        shell_qml.extend(sorted(shell_dir.rglob("*.qml")))
    all_qml = core_qml + shell_qml

    if not all_qml:
        print("ERROR: No QML files found.", file=sys.stderr)
        return 1

    violations: list[str] = []

    for qml in all_qml:
        rel = qml.relative_to(REPO_ROOT).as_posix()
        text = qml.read_text(encoding="utf-8")

        if rel.startswith("ui/"):
            if QUICKSHELL_RE.search(text):
                violations.append(f"{rel}: forbidden Quickshell import inside ui/")
            if MOCK_IMPORT_RE.search(text):
                violations.append(f"{rel}: forbidden preview/mocks import inside ui/")
            if not rel.startswith("ui/tokens/"):
                for match in HEX_RE.finditer(text):
                    violations.append(f"{rel}: hardcoded hex literal {match.group(0)} outside ui/tokens/")

        if rel == "shell.qml" or rel.startswith("shell/"):
            if MOCK_IMPORT_RE.search(text):
                violations.append(f"{rel}: forbidden preview/mocks import inside shell/")
            for match in HEX_RE.finditer(text):
                violations.append(f"{rel}: hardcoded hex literal {match.group(0)} in shell/ (use Tokens)")

        if rel == "preview/Main.qml":
            for match in HEX_RE.finditer(text):
                violations.append(f"{rel}: hardcoded hex literal {match.group(0)} in preview/Main.qml")

        if SHELL_EXEC_RE.search(text):
            violations.append(f"{rel}: forbidden 'sh -c' invocation")

    if violations:
        print("ARCHITECTURAL / TOKEN VIOLATIONS:", file=sys.stderr)
        for v in violations:
            print("  -", v, file=sys.stderr)
        return 2

    print(
        f"Layer & token check PASS ({len(all_qml)} QML files checked: "
        f"{len(core_qml)} ui/preview + {len(shell_qml)} shell, 0 violations)."
    )

    qmllint = find_qt_tool("pyside6-qmllint", "pyside6-qmllint.exe", "qmllint6", "qmllint")
    if not qmllint:
        print("WARNING: Qt6 qmllint not found; lint step skipped.", file=sys.stderr)
        return 0

    _, qt_qml_dir = _qt6_dirs()
    lint_targets = list(core_qml)
    sddm_qml = REPO_ROOT / "system" / "sddm" / "marathon-tactical" / "Main.qml"
    if sddm_qml.is_file():
        lint_targets.append(sddm_qml)
    has_quickshell = shutil.which("quickshell") is not None or shutil.which("qs") is not None
    if has_quickshell and shell_qml:
        lint_targets.extend(shell_qml)

    cmd = [qmllint, "-I", str(REPO_ROOT)]
    if has_quickshell and qt_qml_dir and qt_qml_dir.is_dir():
        cmd.extend(["-I", str(qt_qml_dir)])
    cmd.extend(str(p) for p in lint_targets)

    lint_env = dict(os.environ)
    if os.name != "nt":
        # Qt6 qmllint may initialize QCoreApplication/platform metadata cleanly without display
        lint_env.setdefault("QT_QPA_PLATFORM", "offscreen")

    res = subprocess.run(cmd, capture_output=True, text=True, env=lint_env)
    if res.stdout.strip():
        print(res.stdout.strip())
    if res.stderr.strip():
        print(res.stderr.strip(), file=sys.stderr)
    if res.returncode != 0:
        print(f"ERROR: qmllint exited with code {res.returncode}", file=sys.stderr)
        return res.returncode

    combined_lint = res.stdout + "\n" + res.stderr
    fatal_tags = ("[duplicate-property-binding]", "[non-list-property]", "[missing-property]", "[syntax]")
    fatal_hits = [ln for ln in combined_lint.splitlines() if any(tag in ln for tag in fatal_tags)]
    if fatal_hits:
        print("ERROR: critical qmllint diagnostics detected:", file=sys.stderr)
        for hit in fatal_hits:
            print("  -", hit, file=sys.stderr)
        return 3

    print(f"qmllint PASS ({qmllint}, {len(lint_targets)} files, 0 critical errors).")

    if shell_qml and not has_quickshell:
        qmlformat = find_qt_tool("pyside6-qmlformat", "pyside6-qmlformat.exe", "qmlformat6", "qmlformat")
        if qmlformat:
            fmt_cmd = [qmlformat, "--dry-run", *[str(p) for p in shell_qml]]
            fmt_res = subprocess.run(fmt_cmd, capture_output=True, text=True)
            if fmt_res.returncode != 0:
                if fmt_res.stdout.strip():
                    print(fmt_res.stdout.strip())
                if fmt_res.stderr.strip():
                    print(fmt_res.stderr.strip(), file=sys.stderr)
                return fmt_res.returncode
            print(f"QML syntax PASS ({qmlformat} --dry-run, {len(shell_qml)} shell/ files, 0 syntax errors).")
        print("NOTE: shell/ Quickshell-module type & runtime verification: NOT RUN — requires CachyOS.")

    return 0


if __name__ == "__main__":
    sys.exit(main())
