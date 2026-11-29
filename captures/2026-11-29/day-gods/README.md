# Day God plate sanctums: founder-approved frames (29 Nov 2026)

`day-god-frames-for-approval.jpg` is the full-size sheet the founder approved on 29 Nov 2026.
It has one row per god from Sunday to Saturday (Surya, Shiva Lingam, Hanuman, Ganesha, Sai Baba, Lakshmi,
Venkateswara). The columns are: the sanctum, Pushpam mid-shower, and Aarathi.

Source: sanctum-captures run 41 (46288492500, `target=day_gods`, commit 47052b8, Unity + audio).
The full captures are on the `captures` branch at `captures/day_gods-41-47052b8-unity/`.

In this sheet the Shiva sanctum cell is the iOS frame. In run 41 the Android frame was taken while Unity was
still loading and came out black.

`android-1-shiva-1-sanctum.png` is the re-captured Android Shiva sanctum, from run 46 (46308072535, launch
build commit 9cf31cc). It shows the loaded Hands-on sanctum before any offering, with the Lingam plate and
"Tap the glowing icon". The test now waits for Unity `ready` plus 6 s, and the log shows
`KALPAM_INFO shiva sanctum ready=true`. Even so, the emulator's still screenshot of Unity's first frame was
still dark at that moment, so this frame is a still taken from the run's Android screen recording
(`sanctum-6.mp4`, 0.3 s), which is about 2 s later and before Pushpam is tapped. In the same run, all 7 gods
passed, and the weekday map was ok.
