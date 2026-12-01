"""Write newline-delimited Linux system and process usage samples."""

import json
import os
from pathlib import Path
import time

PROC = Path("/proc")
DRM = Path("/sys/class/drm")
PAGE_KIB = os.sysconf("SC_PAGE_SIZE") // 1024
CLOCK_TICKS = os.sysconf("SC_CLK_TCK")


def read_int(path):
    try:
        return int(path.read_text())
    except (OSError, ValueError):
        return None


def gpu_snapshot():
    fallback = None
    for card in sorted(DRM.glob("card[0-9]*")):
        if not card.name[4:].isdecimal() or not (card / "device").exists():
            continue
        device = card / "device"
        busy = read_int(device / "gpu_busy_percent")
        frequency = read_int(card / "gt_act_freq_mhz")
        maximum = read_int(card / "gt_RP0_freq_mhz")
        temperature = next(
            (value for sensor in sorted(device.glob("hwmon/hwmon*/temp1_input"))
             if (value := read_int(sensor)) is not None),
            None,
        )
        data = {
            "card": card.name,
            "busy": busy if busy is not None and 0 <= busy <= 100 else None,
            "frequency": frequency if frequency is not None and frequency >= 0 and maximum is not None and maximum > 0 else None,
            "maxFrequency": maximum,
            "temperature": temperature / 1000 if temperature is not None else None,
            "vramUsed": read_int(device / "mem_info_vram_used"),
            "vramTotal": read_int(device / "mem_info_vram_total"),
        }
        if data["busy"] is not None:
            return data
        if fallback is None or (fallback["frequency"] is None and data["frequency"] is not None):
            fallback = data
    return fallback


def snapshot():
    with (PROC / "stat").open() as stat:
        cpu = [int(value) for value in stat.readline().split()[1:9]]
    memory = {}
    with (PROC / "meminfo").open() as meminfo:
        for line in meminfo:
            key, _, value = line.partition(":")
            if key in ("MemTotal", "MemAvailable"):
                memory[key] = int(value.split()[0])

    processes = {}
    for entry in PROC.iterdir():
        if not entry.name.isdecimal():
            continue
        try:
            stat = (entry / "stat").read_text(errors="replace")
            name_start, name_end = stat.index("("), stat.rindex(")")
            fields = stat[name_end + 2:].split()
            processes[int(entry.name)] = (
                stat[name_start + 1:name_end],
                int(fields[11]) + int(fields[12]),
                int(fields[19]),
                max(0, int(fields[21])) * PAGE_KIB,
            )
        except (OSError, ValueError, IndexError):
            # Processes can exit or become inaccessible during the scan.
            continue
    return time.monotonic(), cpu, memory, processes


previous_time, previous_cpu, _, previous_processes = snapshot()
while True:
    time.sleep(1)
    now, cpu, memory, processes = snapshot()
    total = sum(cpu) - sum(previous_cpu)
    idle = cpu[3] + cpu[4] - previous_cpu[3] - previous_cpu[4]
    elapsed_ticks = (now - previous_time) * CLOCK_TICKS
    rows = []
    for pid, (name, ticks, start_time, resident_kib) in processes.items():
        previous = previous_processes.get(pid)
        usage = (ticks - previous[1]) / elapsed_ticks if previous and previous[2] == start_time else 0
        rows.append({
            "pid": pid,
            "name": name,
            "cpu": round(100 * max(0, usage), 1),
            "memory": round(100 * resident_kib / memory["MemTotal"], 1),
            "residentKiB": resident_kib,
        })

    by_cpu = sorted(rows, key=lambda row: (-row["cpu"], -row["residentKiB"], row["pid"]))[:12]
    by_memory = sorted(rows, key=lambda row: (-row["residentKiB"], -row["cpu"], row["pid"]))[:12]
    print(json.dumps({
        "cpu": max(0, min(100, 100 * (1 - idle / total))) if total > 0 else 0,
        "memory": 100 * (1 - memory["MemAvailable"] / memory["MemTotal"]),
        "usedGiB": (memory["MemTotal"] - memory["MemAvailable"]) / 1048576,
        "totalGiB": memory["MemTotal"] / 1048576,
        "processCount": len(rows),
        "gpu": gpu_snapshot(),
        "byCpu": by_cpu,
        "byMemory": by_memory,
    }), flush=True)
    previous_time, previous_cpu, previous_processes = now, cpu, processes
