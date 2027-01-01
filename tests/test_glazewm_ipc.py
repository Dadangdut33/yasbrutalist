import base64
import hashlib
import json
import socket
import struct
import subprocess
import threading
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "shell" / "BrutShell" / "scripts" / "glazewm_ipc.ps1"
WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


class MockGlazeWmV3Server:
    """Minimal RFC-6455 WebSocket server speaking GlazeWM v3 text IPC wire protocol."""

    def __init__(self):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.sock.bind(("127.0.0.1", 0))
        self.port = self.sock.getsockname()[1]
        self.sock.listen(8)
        self.sock.settimeout(0.5)
        self.running = True
        self.paused = False
        self.direction = "horizontal"
        self.focused_state = "tiling"
        self.binding_modes = [{"name": "resize", "displayName": "Resize"}]
        self.received = []
        self.motion_layout = None
        self.thread = threading.Thread(target=self._serve, daemon=True)
        self.thread.start()

    @property
    def uri(self) -> str:
        return f"ws://127.0.0.1:{self.port}"

    def stop(self):
        self.running = False
        try:
            self.sock.close()
        except OSError:
            pass
        self.thread.join(timeout=2)

    def _serve(self):
        while self.running:
            try:
                conn, _ = self.sock.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            threading.Thread(target=self._handle, args=(conn,), daemon=True).start()

    @staticmethod
    def _recv_exact(conn: socket.socket, n: int) -> bytes:
        buf = bytearray()
        while len(buf) < n:
            chunk = conn.recv(n - len(buf))
            if not chunk:
                raise EOFError
            buf.extend(chunk)
        return bytes(buf)

    def _read_frame(self, conn: socket.socket):
        h = self._recv_exact(conn, 2)
        opcode = h[0] & 0x0F
        masked = (h[1] & 0x80) != 0
        length = h[1] & 0x7F
        if length == 126:
            length = struct.unpack("!H", self._recv_exact(conn, 2))[0]
        elif length == 127:
            length = struct.unpack("!Q", self._recv_exact(conn, 8))[0]
        mask = self._recv_exact(conn, 4) if masked else b""
        payload = bytearray(self._recv_exact(conn, length))
        if masked:
            for i in range(length):
                payload[i] ^= mask[i % 4]
        return opcode, bytes(payload)

    @staticmethod
    def _send_text(conn: socket.socket, text: str):
        data = text.encode("utf-8")
        n = len(data)
        if n < 126:
            header = bytes([0x81, n])
        elif n < 65536:
            header = struct.pack("!BBH", 0x81, 126, n)
        else:
            header = struct.pack("!BBQ", 0x81, 127, n)
        conn.sendall(header + data)

    def _reply_for(self, msg: str) -> dict:
        self.received.append(msg)
        if self.motion_layout:
            reply = {"messageType": "client_response", "clientMessage": msg, "success": True}
            if msg == "query app-metadata":
                return dict(reply, data={"version": "motionwm-0.2.7"})
            if msg.startswith("sub -e "):
                return dict(reply, data={"subscriptionId": "sub-1"})
            if msg == "query workspaces":
                return dict(reply, data={"workspaces": [
                    {"name": "1", "isDisplayed": True, "layout": "rows"},
                    {"name": "2", "hasFocus": True, "isDisplayed": True, "layout": self.motion_layout}
                ]})
            if msg.startswith("command layout "):
                self.motion_layout = msg.split()[-1]
                return reply
        if msg == "query paused":
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": {"isPaused": self.paused}, "error": None}
        if msg == "query tiling-direction":
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": {"tilingDirection": self.direction}, "error": None}
        if msg == "query binding-modes":
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": {"bindingModes": self.binding_modes}, "error": None}
        if msg == "query focused":
            return {
                "messageType": "client_response",
                "clientMessage": msg,
                "success": True,
                "data": {"focused": {"type": "window", "title": "Yasbrutalist", "processName": "Code.exe", "state": {"type": self.focused_state}}},
                "error": None,
            }
        if msg in ("c wm-toggle-pause", "command wm-toggle-pause"):
            self.paused = not self.paused
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": None, "error": None}
        if msg in ("c toggle-floating", "command toggle-floating"):
            self.focused_state = "floating" if self.focused_state != "floating" else "tiling"
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": None, "error": None}
        if msg.startswith("c set-tiling-direction "):
            self.direction = msg.split()[-1]
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": None, "error": None}
        if msg in ("c wm-reload-config", "c wm-redraw"):
            return {"messageType": "client_response", "clientMessage": msg, "success": True, "data": None, "error": None}
        return {"messageType": "client_response", "clientMessage": msg, "success": False, "data": None, "error": f"Unknown command: {msg}"}

    def _handle(self, conn: socket.socket):
        conn.settimeout(3.0)
        try:
            req = b""
            while b"\r\n\r\n" not in req:
                chunk = conn.recv(4096)
                if not chunk:
                    return
                req += chunk
            key = ""
            for line in req.decode("utf-8", errors="ignore").split("\r\n"):
                if line.lower().startswith("sec-websocket-key:"):
                    key = line.split(":", 1)[1].strip()
            accept = base64.b64encode(hashlib.sha1((key + WS_GUID).encode("ascii")).digest()).decode("ascii")
            handshake = (
                "HTTP/1.1 101 Switching Protocols\r\n"
                "Upgrade: websocket\r\n"
                "Connection: Upgrade\r\n"
                f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
            )
            conn.sendall(handshake.encode("ascii"))
            while True:
                opcode, payload = self._read_frame(conn)
                if opcode == 0x8:
                    conn.sendall(bytes([0x88, 0x00]))
                    break
                if opcode == 0x1:
                    reply = self._reply_for(payload.decode("utf-8"))
                    self._send_text(conn, json.dumps(reply))
        except (EOFError, OSError, socket.timeout):
            pass
        finally:
            try:
                conn.close()
            except OSError:
                pass


def run_ipc(*args: str) -> dict:
    proc = subprocess.run(
        ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(SCRIPT), *args],
        capture_output=True,
        text=True,
        timeout=15,
        check=True,
    )
    lines = [ln.strip() for ln in proc.stdout.splitlines() if ln.strip().startswith("{")]
    assert lines, f"No JSON output. stdout={proc.stdout!r} stderr={proc.stderr!r}"
    return json.loads(lines[-1])


class GlazeWmIpcTests(unittest.TestCase):
    def setUp(self):
        self.server = MockGlazeWmV3Server()

    def tearDown(self):
        self.server.stop()

    def test_query_state_against_custom_v3_server(self):
        res = run_ipc("-Uri", self.server.uri, "-QueryState")
        self.assertTrue(res["ok"])
        self.assertTrue(res["connected"])
        self.assertFalse(res["paused"])
        self.assertEqual(res["direction"], "horizontal")
        self.assertEqual(res["focusedTitle"], "Yasbrutalist")
        self.assertEqual(res["focusedProcess"], "Code.exe")
        self.assertEqual(res["focusedState"], "tiling")
        self.assertEqual(res["bindingModes"][0]["name"], "resize")

    def test_commands_mutate_state_and_return_updated_snapshot(self):
        r1 = run_ipc("-Uri", self.server.uri, "-Command", "wm-toggle-pause", "-QueryAfter")
        self.assertTrue(r1["ok"])
        self.assertTrue(r1["paused"])

        r2 = run_ipc("-Uri", self.server.uri, "-Command", "toggle-floating", "-QueryAfter")
        self.assertTrue(r2["ok"])
        self.assertEqual(r2["focusedState"], "floating")

        r3 = run_ipc("-Uri", self.server.uri, "-Command", "set-tiling-direction vertical", "-QueryAfter")
        self.assertTrue(r3["ok"])
        self.assertEqual(r3["direction"], "vertical")
        self.assertIn("c wm-toggle-pause", self.server.received)
        self.assertIn("c toggle-floating", self.server.received)
        self.assertIn("c set-tiling-direction vertical", self.server.received)

    def test_rejects_non_websocket_uri(self):
        res = run_ipc("-Uri", "http://127.0.0.1:6123", "-QueryState")
        self.assertFalse(res["ok"])
        self.assertFalse(res["connected"])

    def test_reports_offline_server_cleanly(self):
        self.server.stop()
        res = run_ipc("-Uri", self.server.uri, "-QueryState", "-TimeoutMs", "500")
        self.assertFalse(res["ok"])
        self.assertFalse(res["connected"])


class InProcessConnectionTests(unittest.TestCase):
    def test_qt_client_reuses_socket_and_refreshes_after_command(self):
        try:
            from PyQt6.QtCore import QUrl
            from PyQt6.QtQml import QQmlComponent, QQmlEngine
            from PyQt6.QtTest import QTest
            from PyQt6.QtWidgets import QApplication
        except ImportError:
            self.skipTest("Qt WebSockets test needs PyQt6")
        app = QApplication.instance() or QApplication([])
        server = MockGlazeWmV3Server()
        self.addCleanup(server.stop)
        engine = QQmlEngine()
        path = ROOT / "widgets/GlazeWmControl/WmConnection.qml"
        component = QQmlComponent(engine, QUrl.fromLocalFile(str(path)))
        self.assertTrue(component.isReady(), component.errorString())
        client = component.createWithInitialProperties({"url": QUrl(server.uri)})

        def wait_for(key, expected):
            for _ in range(100):
                if client.property(key) == expected:
                    return
                QTest.qWait(20)
            self.fail(f"{key} did not reach {expected}: {client.property('issue')}")

        wait_for("focusedState", "tiling")
        self.assertTrue(client.property("online"))
        client.command("toggle-floating")
        wait_for("focusedState", "floating")
        self.assertEqual(server.received.count("query app-metadata"), 1)
        self.assertEqual(server.received.count("command toggle-floating"), 1)
        self.assertNotIn("query workspaces", server.received)
        self.assertFalse(any(msg.startswith("sub ") for msg in server.received))
        client.setProperty("active", False)
        wait_for("online", False)

        # Reconnect to a compatible MotionWM endpoint, with the second display focused.
        server.motion_layout = "grid"
        client.connectNow()
        wait_for("layoutKey", "grid")
        self.assertEqual(client.property("workspaceName"), "2")
        client.command("layout right_main_vertical_stack")
        wait_for("layoutKey", "right_main_vertical_stack")
        server.motion_layout = "dwindle"
        queries = server.received.count("query workspaces")
        for event in ["workspace_updated", "focus_changed", "tiling_direction_changed"]:
            client.receive(json.dumps({"messageType": "event_subscription", "data": {"eventType": event}}))
        wait_for("layoutKey", "dwindle")
        self.assertEqual(server.received.count("query workspaces"), queries + 1)
        self.assertEqual(sum(msg.startswith("sub -e ") for msg in server.received), 1)
        client.setProperty("active", False)
        wait_for("layoutKey", "")


if __name__ == "__main__":
    unittest.main()
