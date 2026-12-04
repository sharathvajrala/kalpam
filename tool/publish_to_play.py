#!/usr/bin/env python3
"""Publish an AAB to Google Play via the Android Publisher API (CI version).

Usage: publish_to_play.py <aab_path> [release_name]

Credentials come from Application Default Credentials — in GitHub Actions
that is the keyless Workload Identity Federation sign-in performed by
google-github-actions/auth (service account kalpam-ci-publisher, which holds
only "release to testing tracks" on this app). Targets the closed track
"Early devotees" with a full (completed) rollout and reads the track back
from a fresh edit to prove what is live.
"""
import json
import sys
import os

import google.auth
from google.auth.transport.requests import AuthorizedSession

PACKAGE = "com.kalpamapp.kalpam"
TRACK_NAME = "Early devotees"  # custom closed tracks are named in the API
TRACK = "4700784218979475956"  # Console URL number (NOT the API track ID)
SYSTEM_TRACKS = {"production", "beta", "alpha", "internal"}
BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3"
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3"


def main() -> int:
    aab = sys.argv[1]
    name = sys.argv[2] if len(sys.argv) > 2 else None
    size = os.path.getsize(aab)
    print(f"AAB: {aab} ({size} bytes)")

    creds, _ = google.auth.default(
        scopes=["https://www.googleapis.com/auth/androidpublisher"])
    http = AuthorizedSession(creds)

    r = http.post(f"{BASE}/applications/{PACKAGE}/edits", json={})
    r.raise_for_status()
    edit_id = r.json()["id"]
    print(f"edit: {edit_id}")
    try:
        init = http.post(
            f"{UPLOAD}/applications/{PACKAGE}/edits/{edit_id}/bundles",
            params={"uploadType": "resumable"},
            headers={"X-Upload-Content-Type": "application/octet-stream",
                     "X-Upload-Content-Length": str(size)},
        )
        init.raise_for_status()
        session_uri = init.headers["Location"]
        with open(aab, "rb") as fh:
            up = http.put(session_uri, data=fh,
                          headers={"Content-Type": "application/octet-stream",
                                   "Content-Length": str(size)})
        up.raise_for_status()
        version_code = str(up.json()["versionCode"])
        print(f"uploaded: versionCode {version_code}")

        # Resolve the track from what this edit can actually see. The API
        # identifies a custom closed track by its NAME ("Early devotees");
        # the number in the Console URL is not the API track ID. Fallback:
        # the only non-system track currently serving releases. System
        # tracks are never a publish target for this script.
        lt = http.get(f"{BASE}/applications/{PACKAGE}/edits/{edit_id}/tracks")
        lt.raise_for_status()
        tracks = lt.json().get("tracks", [])
        for t in tracks:
            rels = [(r.get("name"), r.get("versionCodes"), r.get("status"))
                    for r in t.get("releases", [])]
            print(f"track visible: {t.get('track')} releases={rels}")
        track_id = None
        for t in tracks:
            if t.get("track") in (TRACK_NAME, TRACK):
                track_id = t.get("track")
        if track_id is None:
            custom = [t for t in tracks
                      if t.get("track") not in SYSTEM_TRACKS
                      and t.get("releases")]
            if len(custom) == 1:
                track_id = custom[0].get("track")
        if track_id is None:
            raise RuntimeError("could not resolve the Early devotees track "
                               "from the visible tracks printed above")
        print(f"publishing to track: {track_id}")

        body = {
            "releases": [{
                "name": name or f"{version_code} (1.0.0)",
                "versionCodes": [version_code],
                "releaseNotes": [{"language": "en-US",
                                  "text": "Bug fixes and improvements"}],
                "status": "completed",
            }]
        }
        tr = http.put(
            f"{BASE}/applications/{PACKAGE}/edits/{edit_id}/tracks/{track_id}",
            json=body,
        )
        tr.raise_for_status()
        print("track updated")

        cm = http.post(f"{BASE}/applications/{PACKAGE}/edits/{edit_id}:commit")
        cm.raise_for_status()
        print(f"committed: edit {cm.json()['id']}")
    except Exception:
        try:
            http.delete(f"{BASE}/applications/{PACKAGE}/edits/{edit_id}")
            print("edit abandoned after failure")
        except Exception:
            pass
        raise

    r = http.post(f"{BASE}/applications/{PACKAGE}/edits", json={})
    r.raise_for_status()
    check_edit = r.json()["id"]
    try:
        gt = http.get(
            f"{BASE}/applications/{PACKAGE}/edits/{check_edit}/tracks/{track_id}")
        gt.raise_for_status()
        for rel in gt.json().get("releases", []):
            print("live release:", json.dumps(rel))
    finally:
        http.delete(f"{BASE}/applications/{PACKAGE}/edits/{check_edit}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
