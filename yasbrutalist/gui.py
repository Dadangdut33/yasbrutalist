"""Windows manager. All file and process changes go through the CLI commands."""
from __future__ import annotations

import io
import os
import subprocess
import sys
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

from PyQt6.QtCore import QLockFile, QPoint, Qt, QThread, QTimer, QUrl
from PyQt6.QtGui import QColor, QDesktopServices, QIcon, QPainter, QPixmap, QPolygon
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtWidgets import (
    QApplication, QButtonGroup, QFileDialog, QFrame, QHBoxLayout, QHeaderView,
    QLabel, QMainWindow, QMessageBox, QPlainTextEdit, QProgressBar, QPushButton,
    QStackedWidget, QTableWidget, QTableWidgetItem, QVBoxLayout, QWidget,
)

from . import REPO, cli, manager, updates

INK, GOLD, GREEN = "#201e24", "#ffda60", "#a0e4bb"
STYLE = """
QWidget { font: 10pt "Segoe UI"; color: #201e24; }
QMainWindow, QWidget#root { background: #f0ebe0; }
QFrame#card { background: #fffaf1; border: 2px solid #201e24; border-bottom-width: 4px; border-radius: 12px; }
QLabel#brand { font-size: 23px; font-weight: 800; }
QLabel#heading { font-size: 18px; font-weight: 700; }
QLabel#caption { color: #534e56; }
QLabel#pill { background: #ffda60; border: 2px solid #201e24; border-radius: 7px; padding: 4px 10px; font-weight: 700; }
QPushButton { background: #fffaf1; font-weight: 600; padding: 6px 12px;
  border: 2px solid #201e24; border-radius: 8px; border-right-width: 3px; border-bottom-width: 4px; }
QPushButton[tone="primary"], QPushButton:checked { background: #ffda60; }
QPushButton[tone="mint"] { background: #a0e4bb; }
QPushButton[tone="danger"] { background: #ffb4a7; }
QPushButton:hover { background: #aedcff; }
QPushButton:focus { border-color: #345cb7; }
QPushButton:pressed { border-width: 2px; padding: 7px 12px; }
QPushButton:disabled { color: #807b78; background: #efece5; border: 2px solid #aaa6a0; }
QPlainTextEdit, QTableWidget { background: #fffaf1; border: 2px solid #201e24; border-radius: 9px;
 selection-background-color: #aedcff; selection-color: #201e24; }
QPlainTextEdit { padding: 10px; font: 10pt Consolas; }
QHeaderView::section { background: #ded6c7; padding: 7px; font-weight: 700; border: none; }
QProgressBar { border: 0; background: #ded6c7; } QProgressBar::chunk { background: #201e24; }
QMessageBox { background: #f0ebe0; }
"""


def logo():
    pix = QPixmap(128, 128)
    pix.fill(Qt.GlobalColor.transparent)
    p = QPainter(pix)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.setPen(Qt.PenStyle.NoPen)
    for offset, size, color in [(9, 118, INK), (0, 118, INK), (7, 104, GOLD)]:
        p.setBrush(QColor(color))
        p.drawRoundedRect(offset, offset, size, size, 22, 22)
    p.setBrush(QColor(INK))
    p.drawPolygon(QPolygon([QPoint(x, y) for x, y in
                            [(19, 26), (43, 26), (59, 52), (75, 26), (99, 26),
                             (70, 70), (70, 94), (48, 94), (48, 70)]]))
    p.end()
    return pix


def label(text, style="caption", wrap=False):
    item = QLabel(text)
    item.setTextFormat(Qt.TextFormat.PlainText)
    item.setObjectName(style)
    item.setWordWrap(wrap)
    return item


def button(text, fn, tone=""):
    item = QPushButton(text)
    item.setProperty("tone", tone)
    item.setCursor(Qt.CursorShape.PointingHandCursor)
    item.clicked.connect(lambda checked=False: fn())
    return item


def row(layout, *widgets):
    line = QHBoxLayout()
    line.setSpacing(9)
    for widget in widgets:
        if widget is None:
            line.addStretch()
        else:
            line.addWidget(widget)
    layout.addLayout(line)
    return line


def card(layout):
    box = QFrame()
    box.setObjectName("card")
    inner = QVBoxLayout(box)
    inner.setContentsMargins(18, 14, 18, 16)
    inner.setSpacing(10)
    layout.addWidget(box)
    return inner


class Job(QThread):
    """One serial worker, including for hashes, network requests and bar startup."""
    result = None
    failure = ""

    def __init__(self, fn, parent):
        super().__init__(parent)
        self.fn = fn

    def run(self):
        try:
            self.result = self.fn()
        except Exception as exc:
            self.failure = str(exc) or type(exc).__name__


def invoke(argv):
    log = io.StringIO()
    with redirect_stdout(log), redirect_stderr(log):
        code = cli.main(argv)
    text = log.getvalue().strip()
    if code:
        raise RuntimeError(text or f"Command failed ({code})")
    return text


class Manager(QMainWindow):
    def __init__(self, target=None, backups=None, auto_check=None):
        super().__init__()
        self.job = None
        self.update_job = None
        self.auto_check = (os.environ.get("QT_QPA_PLATFORM") != "offscreen") if auto_check is None else bool(auto_check)
        self.auto_checked = False
        self.target = target
        self.backup_root = cli.default_backup_root(backups)
        self.info = {}
        self.saved = []
        self.tag = ""
        self.update_error = ""
        self.launch_after_close = None
        self.output = ""
        self.setWindowTitle("Yasbrutalist Manager")
        self.setWindowIcon(QIcon(logo()))
        self.resize(800, 608)
        self.setMinimumSize(730, 580)
        root = QWidget()
        root.setObjectName("root")
        self.setCentralWidget(root)
        layout = QVBoxLayout(root)
        layout.setContentsMargins(22, 18, 22, 16)
        layout.setSpacing(12)
        icon = QLabel()
        icon.setPixmap(logo().scaledToWidth(44, Qt.TransformationMode.SmoothTransformation))
        self.manager_badge = button("Check updates", self.open_updates_from_badge)
        self.manager_badge.setToolTip("Check whether a newer Yasbrutalist Manager or shell release is available.")
        row(layout, icon, label("Yasbrutalist", "brand"), label("Manager  /  v" + cli.bundled_version()),
            self.manager_badge, None, button("Refresh", self.refresh))
        self.nav = QButtonGroup(self)
        self.pages = QStackedWidget()
        self.tab_buttons = []
        for index, title in enumerate(("Overview", "Backups", "Updates", "Diagnostics")):
            tab = button(title, lambda i=index: self.select_page(i))
            tab.setCheckable(True)
            self.nav.addButton(tab, index)
            self.tab_buttons.append(tab)
        row(layout, *self.tab_buttons)
        self.tab_buttons[0].setChecked(True)
        layout.addWidget(self.pages, 1)
        self.pages.setEnabled(False)
        self.overview()
        self.backups_page()
        self.updates_page()
        self.diagnostics_page()
        self.progress = QProgressBar()
        self.progress.setFixedHeight(3)
        self.progress.setTextVisible(False)
        self.progress.setValue(0)
        layout.addWidget(self.progress)
        self.status = label("Opening…", wrap=True)
        self.details = button("Details", self.show_output)
        self.details.hide()
        row(layout, self.status, None, self.details)
        QTimer.singleShot(0, self.refresh)

    def page(self):
        panel = QWidget()
        layout = QVBoxLayout(panel)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(12)
        self.pages.addWidget(panel)
        return layout

    def overview(self):
        page = self.page()
        shell = card(page)
        self.shell_name = label("Shell", "heading")
        self.file_state = label("", wrap=True)
        self.apply_btn = button("Apply shell", self.apply, "primary")
        self.reset = button("Reset layout", lambda: self.apply(reset=True))
        row(shell, self.shell_name, None, self.apply_btn)
        shell.addWidget(self.file_state)
        row(shell, button("Preview changes", self.preview), button("Back up now", self.backup),
            None, self.reset)
        power = card(page)
        self.state = label("Checking", "pill")
        self.windows = label("")
        row(power, label("YASB", "heading"), self.state, None, self.windows)
        self.controls = {}
        for action in ("start", "reload", "restart", "stop", "kill"):
            self.controls[action] = button("Force quit" if action == "kill" else action.title(),
                                           lambda cmd=action: self.power(cmd),
                                           {"start": "mint", "kill": "danger"}.get(action, ""))
        row(power, *self.controls.values())
        directory = card(page)
        self.path = label("", wrap=True)
        self.path.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        row(directory, label("Configuration", "heading"), None, button("Open folder", lambda: self.open(self.target)),
            button("Choose…", self.choose))
        directory.addWidget(self.path)
        page.addStretch()

    def backups_page(self):
        page = self.page()
        row(page, label("Saved backups", "heading"), None, button("Open folder", lambda: self.open(self.backup_root)),
            button("New backup", self.backup, "primary"))
        self.table = QTableWidget(0, 3)
        self.table.setHorizontalHeaderLabels(["Backup", "Type", "Files"])
        self.table.horizontalHeader().setSectionResizeMode(0, QHeaderView.ResizeMode.Stretch)
        self.table.verticalHeader().hide()
        self.table.setShowGrid(False)
        self.table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)
        self.table.setSelectionMode(QTableWidget.SelectionMode.SingleSelection)
        self.table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
        self.table.itemSelectionChanged.connect(self.selection)
        page.addWidget(self.table, 1)
        self.about_backup = label("", wrap=True)
        page.addWidget(self.about_backup)
        self.restore_btn = button("Restore selected", self.restore, "primary")
        self.browse_btn = button("View files", lambda: self.open(self.selected()["path"]))
        row(page, self.browse_btn, None, self.restore_btn)

    def updates_page(self):
        page = self.page()
        check = card(page)
        self.latest = label("Stable releases", "heading")
        row(check, self.latest, None, button("Check GitHub", self.check, "primary"))
        check.addWidget(label("Checks latest GitHub release for both the shell and this Manager. Downloads are verified against SHA-256 checksums.", wrap=True))
        shell = card(page)
        self.shell_status_pill = label("Not checked", "pill")
        self.shell_update = label("", wrap=True)
        self.install_latest = button("Update shell", self.update_shell, "mint")
        row(shell, label("YASB shell", "heading"), self.shell_status_pill, None, self.install_latest)
        shell.addWidget(self.shell_update)
        app = card(page)
        self.manager_status_pill = label("Not checked", "pill")
        self.manager_update = label("", wrap=True)
        self.upgrade = button("Update manager" if updates.distribution() != "python" else "Get portable manager",
                              self.update_manager, "primary")
        row(app, label("Manager  /  v" + cli.bundled_version() + " (" + updates.distribution().title() + ")", "heading"),
            self.manager_status_pill, None, self.upgrade)
        app.addWidget(self.manager_update)
        row(page, button("View release notes", lambda: QDesktopServices.openUrl(
            QUrl(f"https://github.com/{REPO}/releases/latest"))), None)
        page.addStretch()

    def diagnostics_page(self):
        page = self.page()
        self.tools_summary = label("Open Diagnostics or click Run diagnostics to inspect tools and environment.")
        row(page, label("Tools & environment", "heading"), None,
            button("Run diagnostics", self.run_diagnostics, "primary"))
        page.addWidget(self.tools_summary)
        self.tools_table = QTableWidget(0, 4)
        self.tools_table.setHorizontalHeaderLabels(["Tool", "Type", "Status", "Details"])
        hdr = self.tools_table.horizontalHeader()
        hdr.setSectionResizeMode(0, QHeaderView.ResizeMode.ResizeToContents)
        hdr.setSectionResizeMode(1, QHeaderView.ResizeMode.ResizeToContents)
        hdr.setSectionResizeMode(2, QHeaderView.ResizeMode.ResizeToContents)
        hdr.setSectionResizeMode(3, QHeaderView.ResizeMode.Stretch)
        self.tools_table.verticalHeader().hide()
        self.tools_table.setShowGrid(False)
        self.tools_table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)
        self.tools_table.setSelectionMode(QTableWidget.SelectionMode.SingleSelection)
        self.tools_table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
        page.addWidget(self.tools_table, 3)
        page.addWidget(label("Health report", "heading"))
        self.report = QPlainTextEdit()
        self.report.setReadOnly(True)
        page.addWidget(self.report, 2)
        self.log_btn = button("Open YASB log", lambda: self.open(self.info["log"]))
        row(page, self.log_btn, None, button("Copy report", lambda: QApplication.clipboard().setText(self.report.toPlainText())))

    def select_page(self, index):
        self.pages.setCurrentIndex(index)
        if 0 <= index < len(self.tab_buttons):
            self.tab_buttons[index].setChecked(True)
        if index == 3 and self.info and not self.info.get("tools") and not self.job:
            self.run_diagnostics()

    def render_diagnostics(self, data):
        tools = data.get("tools") or []
        self.tools_table.setRowCount(0)
        if tools:
            ok_n = sum(1 for t in tools if t.get("status") == "ok")
            warn_n = sum(1 for t in tools if t.get("status") == "warn")
            miss_n = sum(1 for t in tools if t.get("status") == "missing")
            parts = [f"{ok_n} Ready"]
            if warn_n:
                parts.append(f"{warn_n} Attention")
            if miss_n:
                parts.append(f"{miss_n} Optional / Missing")
            self.tools_summary.setText("  ·  ".join(parts))
            tones = {"ok": QColor("#a0e4bb"), "warn": QColor("#ffda60"), "missing": QColor("#ffb4a7")}
            labels = {"ok": "Installed", "warn": "Check", "missing": "Missing"}
            for i, item in enumerate(tools):
                self.tools_table.insertRow(i)
                st = item.get("status", "missing")
                tip = "\n".join(p for p in (item.get("detail", ""), item.get("path", ""),
                                            ("Install: " + item["installCmd"]) if st != "ok" and item.get("installCmd") else "") if p)
                values = [item.get("name", ""), item.get("category", "Optional"),
                          labels.get(st, st.title()), item.get("detail", "")]
                for col, val in enumerate(values):
                    cell = QTableWidgetItem(str(val))
                    if tip:
                        cell.setToolTip(tip)
                    if col == 2:
                        cell.setBackground(tones.get(st, QColor("#efece5")))
                        cell.setTextAlignment(Qt.AlignmentFlag.AlignCenter)
                    self.tools_table.setItem(i, col, cell)
        else:
            self.tools_summary.setText("Click Run diagnostics to check installed tools, fonts, and backdrop support.")
        self.report.setPlainText(manager.format_report(data))

    def run_diagnostics(self):
        self.refresh("Diagnostics complete.", include_tools=True)

    def work(self, message, fn, done):
        if self.job:
            return
        self.status.setText(message)
        self.centralWidget().setEnabled(False)
        self.progress.setRange(0, 0)
        job = self.job = Job(fn, self)

        def finish():
            self.job = None
            self.centralWidget().setEnabled(True)
            self.progress.setRange(0, 100)
            self.progress.setValue(0)
            job.deleteLater()
            if job.failure:
                self.status.setText("Operation failed. See details.")
                self.output = job.failure
                self.details.show()
                QMessageBox.warning(self, "Yasbrutalist", job.failure[-1500:])
            else:
                done(job.result)
        job.finished.connect(finish)
        job.start()

    def refresh(self, message="Ready", folder=None, include_tools=None):
        want_tools = (self.pages.currentIndex() == 3) if include_tools is None else bool(include_tools)
        def scan():
            target = cli.detect_yasb_config(folder or self.target)
            return manager.report(target, self.backup_root, include_tools=want_tools), cli.list_backups(self.backup_root)

        def display(result):
            self.pages.setEnabled(True)
            self.info, self.saved = result
            data = self.info
            self.target = data["target"]
            self.path.setText(self.target)
            self.path.setToolTip(self.target)
            ours = data["installedKind"] == "yasbrutalist"
            other = data["installedKind"] == "other"
            count = len(data["changes"])
            self.shell_name.setText("Yasbrutalist  /  v" + data["installedVersion"] if ours else
                                    "Other shell detected" if other else "No shell installed")
            self.apply_btn.setText("Replace shell" if other else "Apply bundle" if ours else "Install shell")
            self.reset.setVisible(ours)
            desc = ("Back up the existing shell before replacing it with the bundled version." if other else
                    "Install the bundled shell and starter configuration in the folder below." if not ours else
                    f"{count} files differ from this bundle. Applying keeps your config.yaml." if count else
                    "All managed files match this bundle. Your custom layout is preserved.")
            if ours and cli.compare_versions(data["installedVersion"], data["packageVersion"]) == 1:
                desc = "Your shell is newer. Applying this bundle will downgrade it. Check Updates first."
            self.file_state.setText(desc)
            self.apply_btn.setEnabled(not ours or count > 0)
            bars = data["yasb"]
            self.state.setText(bars["state"])
            active = bars["state"] != "Stopped"
            self.state.setStyleSheet("background: " + (GREEN if bars["state"] == "Running" else GOLD))
            self.windows.setText("   ".join(f"{p['visible']}/{p['total']} windows" for p in bars["processes"]))
            for action, btn in self.controls.items():
                btn.setEnabled((action == "restart" or (action == "start") != active)
                               and bool(data["yasbc"] or action == "kill"))
            self.log_btn.setEnabled(bool(data["log"]))
            self.render_diagnostics(data)
            self.table.setRowCount(0)
            for i, entry in enumerate(self.saved):
                self.table.insertRow(i)
                meta = entry["meta"]
                for col, value in enumerate([entry["name"], meta.get("kind", "?"), meta.get("fileCount", "?")]):
                    self.table.setItem(i, col, QTableWidgetItem(str(value)))
            if self.saved:
                self.table.selectRow(0)
            self.selection()
            self.render_updates()
            self.status.setText(message)
            if self.auto_check and not self.auto_checked and data.get("autoUpdateCheck", True):
                self.auto_checked = True
                self.check_background()
        self.work("Checking files and YASB windows…", scan, display)

    def selected(self):
        idx = self.table.currentRow()
        return self.saved[idx] if 0 <= idx < len(self.saved) else None

    def selection(self):
        entry = self.selected()
        self.restore_btn.setEnabled(bool(entry))
        self.browse_btn.setEnabled(bool(entry))
        if not entry:
            self.about_backup.setText("Choose a snapshot to restore." if self.saved else "No saved backups yet.")
            return
        m = entry["meta"]
        full = m.get("kind") in ("replace", "manual", "pre-restore")
        self.about_backup.setText(("Full shell snapshot" if full else "Only the listed files will be restored")
                                  + "  ·  " + str(m.get("target", entry["path"])))

    def ask(self, title, text):
        return QMessageBox.question(self, title, text, QMessageBox.StandardButton.Yes |
                                    QMessageBox.StandardButton.No, QMessageBox.StandardButton.No) == QMessageBox.StandardButton.Yes

    def execute(self, args, preview=False):
        if args[0] not in manager.ACTIONS:
            args = args + ["--target", self.target, "--backup-dir", str(self.backup_root)]
        def done(output):
            self.output = output
            self.details.show()
            if preview:
                self.status.setText("Preview complete. No files changed.")
                self.show_output()
            else:
                self.refresh("Done. " + ("Reload YASB to use the changed files." if args[0] in ("apply", "update", "restore")
                                        else output.splitlines()[-1][:88] if output else ""))
        self.work("Working on " + args[0] + "…", lambda: invoke(args), done)

    def show_output(self):
        box = QMessageBox(self)
        box.setWindowTitle("Operation details")
        box.setTextFormat(Qt.TextFormat.PlainText)
        box.setText(self.output[-380:] if len(self.output) < 380 else self.output.splitlines()[-1])
        if len(self.output) >= 380:
            box.setDetailedText(self.output)
        box.exec()

    def preview(self):
        self.execute(["apply", "--dry-run"], preview=True)

    def apply(self, reset=False):
        other = self.info["installedKind"] == "other"
        detail = ("Replace config.yaml with the starter layout and apply bundled files." if reset else
                  "Replace the existing shell, including its layout." if other else
                  "Apply bundled files. Existing Yasbrutalist settings will be kept.")
        if cli.compare_versions(self.info["installedVersion"] or "", cli.bundled_version()) == 1:
            detail = "This will downgrade the installed shell. " + detail
        if self.ask("Apply shell", f"Bundle v{cli.bundled_version()} → {self.target}\n\n{detail}\n"
                    "Files being replaced will be backed up."):
            self.execute(["apply"] + (["--replace"] if other else ["--reset-config"] if reset else []))

    def power(self, action):
        if action in ("kill", "restart", "stop") and not self.ask("Control YASB",
                {"kill": "Force YASB to close? Unsaved changes may be lost.",
                 "stop": "Request a clean shutdown of YASB?",
                 "restart": "Restart YASB? If it stops responding, it will be forced to close."}[action]
                + "\nThis affects the running bar in your Windows session."):
            return
        self.execute([action] + (["--yes"] if action == "kill" else []))

    def backup(self):
        self.execute(["backup"])

    def restore(self):
        entry = self.selected()
        if entry and self.ask("Restore backup", f"Restore {entry['name']} into {self.target}?\n\n"
                              f"{self.about_backup.text()}\nA safety backup will be made first."):
            self.execute(["restore", entry["name"], "--yes"])

    def choose(self):
        path = QFileDialog.getExistingDirectory(self, "Choose YASB configuration", self.target)
        if path:
            self.refresh(folder=path)

    def open(self, path):
        if not path or not Path(path).exists() or not QDesktopServices.openUrl(QUrl.fromLocalFile(str(path))):
            self.status.setText("File or folder unavailable.")

    def open_updates_from_badge(self):
        self.select_page(2)
        if not self.tag and not self.update_job and not self.job:
            self.check()

    def check_background(self):
        if self.update_job:
            return
        self.update_error = ""
        job = self.update_job = Job(updates.stable, self)
        self.render_updates()

        def finish():
            self.update_job = None
            tag = job.result if not job.failure else ""
            err = job.failure
            job.deleteLater()
            if tag:
                self.tag = tag
                self.update_error = ""
            elif err:
                self.update_error = err
            self.render_updates()

        job.finished.connect(finish)
        job.start()

    def check(self):
        self.tag = ""
        self.update_error = ""
        self.render_updates()
        def checked(tag):
            self.tag = tag
            self.update_error = ""
            self.render_updates()
            self.status.setText("Release check complete.")
        self.work("Checking the latest stable release…", updates.stable, checked)

    def _set_badge(self, widget, text, tone=""):
        widget.setText(text)
        widget.setProperty("tone", tone)
        widget.style().unpolish(widget)
        widget.style().polish(widget)

    def render_updates(self):
        bundled = cli.bundled_version()
        checking = self.update_job is not None
        self.latest.setText("Latest  /  " + self.tag if self.tag else
                            "Checking GitHub…" if checking else "Stable releases")
        ours = self.info.get("installedKind") == "yasbrutalist"
        installed = self.info.get("installedVersion") or ""
        shell_cmp = cli.compare_versions(self.tag, installed) if (self.tag and ours) else None
        app_cmp = cli.compare_versions(self.tag, bundled) if self.tag else None
        shell_new = shell_cmp == 1
        app_new = app_cmp == 1
        self.install_latest.setEnabled(shell_new)
        self.upgrade.setEnabled(app_new)

        # Header Manager update indicator pill (always visible on every tab)
        if checking:
            self._set_badge(self.manager_badge, "Checking updates…", "")
            self.manager_badge.setToolTip("Checking GitHub for the latest Yasbrutalist Manager and shell release…")
        elif app_new:
            self._set_badge(self.manager_badge, f"Manager update · {self.tag}", "primary")
            self.manager_badge.setToolTip(f"Yasbrutalist Manager {self.tag} is available (running v{bundled}). Click to open Updates.")
        elif self.tag:
            self._set_badge(self.manager_badge, f"Manager v{bundled} · Up to date", "mint")
            self.manager_badge.setToolTip(f"Yasbrutalist Manager v{bundled} matches latest stable release {self.tag}.")
        elif self.update_error:
            self._set_badge(self.manager_badge, "Check updates", "")
            self.manager_badge.setToolTip(f"Automatic update check skipped/offline ({self.update_error}). Click to retry.")
        else:
            self._set_badge(self.manager_badge, "Check updates", "")
            self.manager_badge.setToolTip("Click to check whether a newer Yasbrutalist Manager or shell release is available.")

        # Updates nav tab dot indicator when either Manager or Shell has an update
        if len(self.tab_buttons) > 2:
            self.tab_buttons[2].setText("Updates •" if (app_new or shell_new) else "Updates")

        # Shell card status pill + text
        if not ours:
            self.shell_status_pill.setText("Not installed")
            self.shell_status_pill.setStyleSheet("background: #efece5")
        elif checking:
            self.shell_status_pill.setText("Checking…")
            self.shell_status_pill.setStyleSheet("background: #efece5")
        elif shell_new:
            self.shell_status_pill.setText(f"Update · {self.tag}")
            self.shell_status_pill.setStyleSheet("background: " + GOLD)
        elif self.tag:
            self.shell_status_pill.setText("Up to date")
            self.shell_status_pill.setStyleSheet("background: " + GREEN)
        else:
            self.shell_status_pill.setText("Not checked")
            self.shell_status_pill.setStyleSheet("background: #efece5")

        self.shell_update.setText("Apply the bundled shell from Overview first." if not ours else
            f"Installed v{installed}. Updates preserve your layout and back up replaced files." if not self.tag or shell_new
            else f"Installed v{installed}. No newer stable shell detected.")

        # Manager card status pill + text
        if checking:
            self.manager_status_pill.setText("Checking…")
            self.manager_status_pill.setStyleSheet("background: #efece5")
            self.manager_update.setText(f"Running Manager v{bundled}. Checking GitHub for newer Manager builds…")
        elif app_new:
            self.manager_status_pill.setText(f"Update · {self.tag}")
            self.manager_status_pill.setStyleSheet("background: " + GOLD)
            self.manager_update.setText(
                f"Manager {self.tag} is available (currently v{bundled}). "
                + ("Installer opens after the manager closes." if updates.distribution() == "setup"
                   else "The update opens from a new versioned folder. The previous copy stays available.")
            )
        elif self.tag:
            self.manager_status_pill.setText("Up to date")
            self.manager_status_pill.setStyleSheet("background: " + GREEN)
            self.manager_update.setText(f"Manager v{bundled} is up to date (latest stable: {self.tag}).")
        else:
            self.manager_status_pill.setText("Not checked")
            self.manager_status_pill.setStyleSheet("background: #efece5")
            self.manager_update.setText("Installer opens after the manager closes." if updates.distribution() == "setup"
                else "The update opens from a new versioned folder. The previous copy stays available.")

    def update_shell(self):
        if self.ask("Update shell", f"Download and apply {self.tag} to {self.target}?\n"
                    f"For a registered addon, this allows yasbc to replace the config folder from github.com/{REPO}. "
                    "Your settings will be preserved and replaced files backed up."):
            self.execute(["update", "--latest", "--expected-tag", self.tag])

    def update_manager(self):
        folder = None
        if updates.distribution() != "setup":
            path = QFileDialog.getExistingDirectory(self, "Choose parent folder for the new portable copy",
                                                     str(Path(sys.executable).parent.parent))
            if not path:
                return
            folder = Path(path)
        if not self.ask("Update manager", f"Download {self.tag}, close this manager and launch the update?"):
            return
        def ready(path):
            self.launch_after_close = path
            self.close()
        self.work("Downloading and verifying the manager…", lambda: updates.prepare_manager(self.tag, folder), ready)

    def closeEvent(self, event):
        if self.job:
            event.ignore()
            self.status.setText("Wait for the current operation to finish before closing.")
        else:
            if self.update_job and self.update_job.isRunning():
                self.update_job.quit()
                self.update_job.wait(500)
            event.accept()


class Instance:
    """Hold the lock while serving local activation requests from a second launch."""
    def __init__(self):
        root = cli.default_state_root()
        root.mkdir(parents=True, exist_ok=True)
        self.lock = QLockFile(str(root / "window.lock"))
        self.server = QLocalServer()
        self.server.setSocketOptions(QLocalServer.SocketOption.UserAccessOption)
        self.name = "Yasbrutalist.Manager." + os.environ.get("USERNAME", "user")

    def acquire(self):
        if not self.lock.tryLock(0):
            if self.lock.error() != QLockFile.LockError.LockFailedError:
                raise RuntimeError("Cannot access the manager lock.")
            sock = QLocalSocket()
            sock.connectToServer(self.name)
            if sock.waitForConnected(1500):
                sock.disconnectFromServer()
            return False
        QLocalServer.removeServer(self.name)
        if not self.server.listen(self.name):
            raise RuntimeError(self.server.errorString())
        return True

    def close(self):
        self.server.close()
        self.lock.unlock()


def run(target=None, backups=None):
    app = QApplication(sys.argv[:1])
    app.setStyle("Fusion")
    app.setStyleSheet(STYLE)
    instance = Instance()
    if not instance.acquire():
        return 0
    window = Manager(target, backups)
    def activate():
        while instance.server.hasPendingConnections():
            instance.server.nextPendingConnection().deleteLater()
        if window.isMinimized():
            window.showNormal()
        window.raise_()
        window.activateWindow()
    instance.server.newConnection.connect(activate)
    window.show()
    result = app.exec()
    instance.close()
    if window.launch_after_close:
        try:
            subprocess.Popen([str(window.launch_after_close)], cwd=window.launch_after_close.parent)
        except OSError as exc:
            QMessageBox.warning(None, "Update could not start", f"{exc}\nOpen {window.launch_after_close} manually.")
            return 1
    return result
