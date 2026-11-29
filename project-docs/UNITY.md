# Unity 3D Sannidhanam

The real 3D sanctum is a Unity 6 LTS project at `unity/kalpam-unity` (Unity **6000.3.23f1**, URP 17.3),
embedded in the Flutter app as Unity-as-a-Library through `flutter_embed_unity` 2.0.0.

## How it is produced (no Unity editor needed by the developer)
The project is **code-first**. There are no hand-made scenes, models or textures:
- `Assets/Kalpam/Runtime/*.cs` builds the whole sanctum procedurally at start-up (MeshKit, SanctumBuilder, SanctumDressing).
- `Assets/Kalpam/Editor/KalpamBuild.cs` creates the scene file and applies every player setting in batch mode,
  then calls the vendored `flutter_embed_unity` exporter (`Assets/FlutterEmbed`, MIT).
- CI (`.github/workflows/unity-export.yml`) runs the Unity editor in the `unityci/editor` Docker images via
  `game-ci/unity-builder@v4` and produces `ios/unityLibrary`, `android/unityLibrary` and a Linux demo player.

Locally, the C# is compile-checked against Unity's own managed DLLs (extracted from the CI editor image),
but rendering, touch feel and frame rate can only be verified on CI devices / real phones.

## Architecture
- Flutter's `PoojaSession` stays the brain (steps, recognizers, Watch Mode timeline). Unity only renders.
- Commands (Flutter → Unity, GameObject `KalpamSanctum`, method `OnFlutterMessage`): `hello`, `loadSanctum`
  (deityId, colours, closingType, archanaCount, devoteeName, gotram), `beginStep`, `autoPerform`, `cue`,
  `effect`, `peakEvent`, `setQuality`, `closeSanctum`.
- Events (Unity → Flutter): `ready`, `fps`, `error` as `{"type":..,"value":..}`.
- Touches go to a transparent Flutter layer over the Unity view and into the same Dart recognizers the stand-in uses.
- Build flag: `--dart-define=KALPAM_UNITY=true`. Without it the app never touches Unity. If Unity does not
  answer `ready` within 15 s the Flutter stand-in (`placeholder_sanctum.dart`) takes over for the session.
- Quality tiers: 0 (≤4 GB RAM or ≤4 cores: 30 fps, 0.7 render scale, no MSAA, fewer flowers), 1, 2; auto drop on low fps.

## Licensing (one-time, needed before CI can export)
Unity Personal is free, but CI needs an activated license file:
1. Install Unity Hub on a Mac, sign in with the Unity ID that will own the license.
2. Hub → Settings → Licenses → Add → **Get a free personal license**.
3. Copy the contents of `/Library/Application Support/Unity/Unity_lic.ulf`.
4. In GitHub → repo Settings → Secrets and variables → Actions, add:
   - `UNITY_LICENSE` = the full .ulf contents
   - `UNITY_EMAIL` = the Unity ID email
   - `UNITY_PASSWORD` = its password (avoid unusual special characters). Required: Unity 6 signs in to activate
     even a Personal .ulf. Accounts that use Google/Apple sign-in must set a password at id.unity.com, and
     2-step verification must be off for the CI account.
   - Add them as **Repository secrets** under Actions (not Environment or Dependabot secrets), or CI reads them as empty.
5. Optionally sign out of Hub (return the seat) so CI can use it.

The `license` job in `unity-export.yml` fails with these exact instructions until the secrets exist.

## Running
- Export only: Actions → *Unity sanctum export* (targets JSON).
- Proof captures (simulator + emulator + Linux demo recording): Actions → *Sanctum captures*, or change
  `.github/sanctum-run.txt` on a branch (`unity=true` / `unity=false`). Results land on the `captures` branch.
- TestFlight with Unity: Actions → *iOS* with `unity: true` (shares the normal build-number sequence).
- Android: `android/unityLibrary` present ⇒ gradle includes it automatically (NDK 27.2.12479018, minSdk 25).
