using System.Collections;
using System.Globalization;
using System.IO;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Review captures for Padi Pooja (desktop player only, -kalpamPadiDemo).
    /// Drives the scene through the same Flutter message protocol the app
    /// will use (loadSanctum / setInsets / padiMode / padiPhase / effect
    /// tap / padiCompleteStep), with taps simulated at the step's place on
    /// screen, and saves frames at the review moments. The app's top chips
    /// and bottom panel are drawn as shaded zones at the insets the run was
    /// given, so a reviewer can see nothing sits under them.
    ///
    /// Args: -padiShots <dir>  -padiLabel <name>  -padiInsetTop 0.04
    ///       -padiInsetBottom 0.55
    public class PadiDemo : MonoBehaviour
    {
        SanctumApp _app;
        string _dir, _label;
        float _top, _bottom;
        string _caption = "";
        Texture2D _px;

        static string Arg(string name, string fallback)
        {
            var a = System.Environment.GetCommandLineArgs();
            int i = System.Array.IndexOf(a, name);
            return i >= 0 && i + 1 < a.Length ? a[i + 1] : fallback;
        }

        void Start()
        {
            _app = GetComponent<SanctumApp>();
            _dir = Arg("-padiShots", "PadiShots");
            _label = Arg("-padiLabel", "phone");
            _top = float.Parse(Arg("-padiInsetTop", "0.04"), CultureInfo.InvariantCulture);
            _bottom = float.Parse(Arg("-padiInsetBottom", "0.55"), CultureInfo.InvariantCulture);
            Directory.CreateDirectory(_dir);
            _px = new Texture2D(1, 1);
            _px.SetPixel(0, 0, Color.white);
            _px.Apply();
            StartCoroutine(Run());
        }

        void Msg(string json) => _app.OnFlutterMessage(json);

        PadiScene Padi => GetComponent<PadiScene>();

        void Tap(Vector2 v) =>
            Msg("{\"type\":\"effect\",\"effect\":\"tap:" + v.x.ToString("F4", CultureInfo.InvariantCulture) + "," + v.y.ToString("F4", CultureInfo.InvariantCulture) + "\"}");

        IEnumerator Run()
        {
            Debug.Log($"[Kalpam] padi demo {_label} {Screen.width}x{Screen.height} insets top={_top} bottom={_bottom}");
            Msg("{\"type\":\"loadSanctum\",\"sceneId\":\"padi_pooja\",\"deityId\":\"ayyappa\",\"alankaram\":\"daily\",\"closingType\":\"curtains\"}");
            Msg("{\"type\":\"setInsets\",\"top\":" + _top.ToString(CultureInfo.InvariantCulture) + ",\"bottom\":" + _bottom.ToString(CultureInfo.InvariantCulture) + "}");
            Msg("{\"type\":\"padiMode\",\"mode\":\"handsOn\"}");
            Msg("{\"type\":\"padiPhase\",\"phase\":\"opening\"}");
            yield return new WaitForSeconds(4f);
            yield return Shot("01-entry-full-staircase");

            Msg("{\"type\":\"padiPhase\",\"phase\":\"sankalpam\"}");
            yield return new WaitForSeconds(1f);
            Tap(Padi.ViewportOfStep(1)); // during Sankalpam: inert

            for (int n = 1; n <= PadiScene.StepCount; n++)
            {
                Msg("{\"type\":\"padiPhase\",\"phase\":\"step\",\"step\":" + n + "}");
                // Item 0 regression (scene-completion batch): the tap
                // lands EARLY — the moment the step phase begins, while
                // the salutation would still be sounding in the app —
                // then again a moment later. The first tap latches, the
                // second must RE-NOTIFY padiStepTapped (watch the log:
                // "re-notifying"), never go inert; the app's flow
                // buffers the early tap and completes the step with no
                // further tap. Steps 1, a mid step and 18 all run this
                // same path.
                Tap(Padi.ViewportOfStep(n));              // early tap, during the "salutation"
                yield return new WaitForSeconds(n == 1 ? 3f : 2.2f);
                if (n == 10) yield return Shot("02-mid-sequence-step10-focus-lamps-1-9");
                if (n == 1)
                {
                    Tap(Padi.ViewportOfGuardian(true));   // inert
                    Tap(Padi.ViewportOfGuardian(false));  // inert
                    Tap(Padi.ViewportOfStep(3));          // not the active step: inert
                }
                Tap(Padi.ViewportOfStep(n));              // re-tap: re-notifies (Item 0)
                yield return new WaitForSeconds(0.6f);
                Msg("{\"type\":\"padiCompleteStep\",\"step\":" + n + "}");
                yield return new WaitForSeconds(0.7f);
            }
            Msg("{\"type\":\"padiPhase\",\"phase\":\"closing\"}");
            // Item C: the closing aarathi — the flow's cue pair brings
            // the aarathi plate out (it starts hidden with the sanctum
            // props) and circles it before Swamy, bell first.
            Msg("{\"type\":\"cue\",\"cue\":\"bell\"}");
            Msg("{\"type\":\"cue\",\"cue\":\"aartiCircle\"}");
            yield return new WaitForSeconds(1.6f);
            yield return Shot("05-closing-aarathi-plate-visible");
            yield return new WaitForSeconds(3f);
            yield return Shot("03-complete-all-18-lit");

            // Darshan: same sequence, no taps needed (and taps are inert).
            Msg("{\"type\":\"padiReset\"}");
            Msg("{\"type\":\"padiMode\",\"mode\":\"darshan\"}");
            for (int n = 1; n <= 4; n++)
            {
                Msg("{\"type\":\"padiPhase\",\"phase\":\"step\",\"step\":" + n + "}");
                yield return new WaitForSeconds(2.2f);
                if (n == 4) yield return Shot("04-darshan-step4-focus-lamps-1-3");
                Tap(Padi.ViewportOfStep(n)); // inert in Darshan
                Msg("{\"type\":\"padiCompleteStep\",\"step\":" + n + "}");
                yield return new WaitForSeconds(0.5f);
            }
            Debug.Log("[Kalpam] padi demo done");
            yield return new WaitForSeconds(1f);
            Application.Quit();
        }

        IEnumerator Shot(string name)
        {
            var p = Padi;
            Rect r = p.ContentViewportRect();
            float bandLo = _bottom, bandHi = 1f - _top;
            bool inside = r.yMin >= bandLo - 0.001f && r.yMax <= bandHi + 0.001f && r.xMin >= -0.001f && r.xMax <= 1.001f;
            _caption = $"{name} · {_label} {Screen.width}x{Screen.height} · lit {p.LitCount}/18";
            Debug.Log($"[Kalpam] padi shot {name}: steps+lamps+idol viewport x=[{r.xMin:F3},{r.xMax:F3}] y=[{r.yMin:F3},{r.yMax:F3}] band y=[{bandLo:F3},{bandHi:F3}] inside={inside} framing={p.Framing} lit={p.LitCount}");
            yield return null;
            // (the ScreenCapture module is not in this project: read the
            // finished frame, overlay included, back from the screen)
            yield return new WaitForEndOfFrame();
            string path = Path.Combine(_dir, _label + "-" + name + ".png");
            var tex = new Texture2D(Screen.width, Screen.height, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, Screen.width, Screen.height), 0, 0);
            tex.Apply();
            File.WriteAllBytes(path, tex.EncodeToPNG());
            Destroy(tex);
            Debug.Log("[Kalpam] padi saved " + path);
        }

        void OnGUI()
        {
            float w = Screen.width, h = Screen.height;
            // the app's bottom panel zone and top chips zone
            Fill(new Rect(0, h * (1f - _bottom), w, h * _bottom), new Color(0.08f, 0.03f, 0.02f, 0.62f));
            Fill(new Rect(0, 0, w, h * _top), new Color(0.08f, 0.03f, 0.02f, 0.62f));
            Fill(new Rect(0, h * (1f - _bottom) - 2, w, 4), new Color(0.9f, 0.72f, 0.3f, 0.95f));
            Fill(new Rect(0, h * _top - 2, w, 4), new Color(0.9f, 0.72f, 0.3f, 0.95f));
            var st = new GUIStyle(GUI.skin.label) { fontSize = Mathf.RoundToInt(h * 0.016f), wordWrap = true };
            st.normal.textColor = new Color(1f, 0.9f, 0.7f);
            GUI.Label(new Rect(w * 0.04f, h * (1f - _bottom) + h * 0.015f, w * 0.92f, h * 0.2f),
                $"APP PANEL ZONE (bottom {Mathf.RoundToInt(_bottom * 100)}% of the view; inset cap is 55%). No step, lamp or the idol's base may sit here.", st);
            GUI.Label(new Rect(w * 0.04f, h * (1f - _bottom) + h * 0.09f, w * 0.92f, h * 0.2f), _caption, st);
        }

        void Fill(Rect r, Color c)
        {
            var old = GUI.color;
            GUI.color = c;
            GUI.DrawTexture(r, _px);
            GUI.color = old;
        }
    }
}
