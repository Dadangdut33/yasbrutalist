from pathlib import Path

root = Path(SPECPATH).parent
shell = "yasbrutalist/shell"
data = [(str(root / folder), shell + "/" + folder) for folder in ("shell", "layouts", "themes", "widgets")]
data += [(str(root / f), shell) for f in ("manifest.json", "changelog.json", "config.yaml")]
data += [(str(root / ".github/FUNDING.yml"), shell + "/.github"),
         (str(root / "yasbrutalist/control.ps1"), "yasbrutalist")]
data += [(str(root / "scripts" / script), "yasbrutalist/tools")
         for script in ("bar-health.ps1", "kill-bar.ps1", "restart-bar.ps1")]
a = Analysis([str(root / "installer/entry.py")], pathex=[str(root)], datas=data)
pyz = PYZ(a.pure)

def program(name, console):
    return EXE(pyz, a.scripts, [], exclude_binaries=True, name=name, console=console,
               icon=str(root / "build/manager.ico"), upx=False)

gui = program("Yasbrutalist Manager", False)
cli = program("yasbrutalist", True)
bundle = COLLECT(gui, cli, a.binaries, a.datas, upx=False, name="Yasbrutalist")
