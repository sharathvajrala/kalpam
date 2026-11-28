#!/usr/bin/env python3
"""CI only (GitHub macOS runner): grants Microphone to ffmpeg (records the
BlackHole virtual output = the Simulator's sound) and Accessibility /
Apple Events to the shells that send Cmd+L (Device > Lock) to the Simulator.
Runner images run with SIP off and edit TCC.db the same way."""
import os, shutil, sqlite3, subprocess, time

clients = [os.path.realpath(p) for p in filter(None, [shutil.which("ffmpeg"), "/bin/bash", "/bin/zsh", "/usr/bin/osascript",
           "/usr/local/opt/runner/provisioner/provisioner", "/opt/runner/provisioner/provisioner"])]
for name in ("Runner.Worker", "Runner.Listener"):
    out = subprocess.run(["pgrep", "-fl", name], capture_output=True, text=True).stdout.split("\n")[0].split(" ")
    if len(out) > 1 and os.path.exists(out[1]):
        clients.append(out[1])
services = ["kTCCServiceMicrophone", "kTCCServiceAccessibility", "kTCCServicePostEvent", "kTCCServiceAppleEvents"]
for db in (os.path.expanduser("~/Library/Application Support/com.apple.TCC/TCC.db"), "/Library/Application Support/com.apple.TCC/TCC.db"):
    if not os.path.exists(db):
        continue
    tmp = "/tmp/tcc-edit.db"
    subprocess.run(["sudo", "cp", db, tmp]); subprocess.run(["sudo", "chmod", "666", tmp])
    con = sqlite3.connect(tmp)
    cols = [r[1] for r in con.execute("PRAGMA table_info(access)")]
    for svc in services:
        for c in set(clients):
            row = {k: None for k in cols}
            row.update({"service": svc, "client": c, "client_type": 1, "auth_value": 2, "auth_reason": 4, "auth_version": 1,
                        "flags": 0, "last_modified": int(time.time())})
            if "indirect_object_identifier" in cols:
                row["indirect_object_identifier"] = "com.apple.systemevents" if svc == "kTCCServiceAppleEvents" else "UNUSED"
            if "indirect_object_identifier_type" in cols:
                row["indirect_object_identifier_type"] = 0
            if "pid" in cols:
                row["pid"] = None
            if "boot_uuid" in cols:
                row["boot_uuid"] = "UNUSED"
            if "last_reminded" in cols:
                row["last_reminded"] = 0
            if "csreq" in cols:
                row["csreq"] = None
            if "policy_id" in cols:
                row["policy_id"] = None
            try:
                con.execute(f"INSERT OR REPLACE INTO access ({','.join(cols)}) VALUES ({','.join('?' * len(cols))})", [row[k] for k in cols])
            except sqlite3.Error as e:
                print("tcc insert failed", db, svc, c, e)
    con.commit(); con.close()
    subprocess.run(["sudo", "cp", tmp, db])
    print("granted", services, "to", sorted(set(clients)), "in", db)
subprocess.run(["sudo", "killall", "tccd"], capture_output=True)
