import json
import subprocess
import unittest
from pathlib import Path


class SensorTests(unittest.TestCase):
    def test_selection_and_fallback(self):
        command = """
        function Get-CimInstance {
            if ($args -contains 'root/OpenHardwareMonitor') {
                @{Identifier='/intelcpu/0/power/0';Name='CPU Package';SensorType='Power';Value=65}
            }
        }
        foreach ($choice in 'auto','LibreHardwareMonitor','OpenHardwareMonitor','off') {
            & ./shell/BrutShell/scripts/hardware_sensors.ps1 -Once -Report -Provider $choice
        }
        """
        output = subprocess.check_output(
            ["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", command],
            cwd=Path(__file__).resolve().parents[1], timeout=15)
        auto, libre, opened, disabled = map(json.loads, output.decode("utf-8-sig").splitlines())
        self.assertEqual(auto, opened)
        self.assertEqual(opened, {"provider": "OpenHardwareMonitor", "readings": {"cpuPower": 65}})
        self.assertEqual(libre, disabled)
        self.assertEqual(disabled["readings"], {})

    def test_provider_readings(self):
        command = """
        function Get-CimInstance { @() }
        . ./shell/BrutShell/scripts/hardware_sensors.ps1 -Once
        $rows = @(
            @{Identifier='/intelcpu/0/temperature/0'; Name='CPU Core #1'; SensorType='Temperature'; Value=86},
            @{Identifier='/intelcpu/0/temperature/5'; Name='CPU Package'; SensorType='Temperature'; Value=52},
            @{Identifier='/intelcpu/0/power/0'; Name='CPU Package'; SensorType='Power'; Value=107.5},
            @{Identifier='/intelcpu/0/power/3'; Name='CPU DRAM'; SensorType='Power'; Value=6},
            @{Identifier='/nvme/0/temperature/1'; Name='Drive'; SensorType='Temperature'; Value=47},
            @{Identifier='/nvme/1/temperature/1'; Name='Drive'; SensorType='Temperature'; Value=39}
        )
        Get-SensorReadings $rows | ConvertTo-Json -Compress
        """
        result = subprocess.check_output(
            ["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", command],
            cwd=Path(__file__).resolve().parents[1], timeout=15,
        ).decode("utf-8-sig").splitlines()
        self.assertEqual(json.loads(result[0]), {})
        self.assertEqual(json.loads(result[-1]), {"cpuTemp": 52, "cpuPower": 107.5, "memoryPower": 6, "diskTemp": 47})
