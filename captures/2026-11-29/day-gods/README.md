# Day God plate sanctums: founder-approved frames (29 Nov 2026)

`day-god-frames-for-approval.jpg` is the full-size sheet the founder approved on 29 Nov 2026.
It has one row per god from Sunday to Saturday (Surya, Shiva Lingam, Hanuman, Ganesha, Sai Baba, Lakshmi,
Venkateswara). The columns are: the sanctum, Pushpam mid-shower, and Aarathi.

Source: sanctum-captures run 41 (46288492500, `target=day_gods`, commit 47052b8, Unity + audio).
The full captures are on the `captures` branch at `captures/day_gods-41-47052b8-unity/`.

In this sheet the Shiva sanctum cell is the iOS frame. The Android frame was taken while Unity was still
loading and came out black. `day_gods_test.dart` now waits for the sanctum to report ready before taking the
sanctum shot. The re-captured Android frame is `android-1-shiva-1-sanctum.png`, added after the re-run.
