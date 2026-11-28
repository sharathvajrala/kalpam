using System.Collections;
using System.Globalization;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Standalone showcase (editor, or a desktop player run with -kalpamDemo):
    /// replays an Ayyappa Watch Mode pooja through the same message protocol
    /// the Flutter engine uses. Never runs inside the app: Flutter drives the
    /// sanctum there.
    public class DemoDirector : MonoBehaviour
    {
        SanctumApp _app;

        void Start()
        {
            _app = GetComponent<SanctumApp>();
            StartCoroutine(Run());
        }

        void Msg(string json) => _app.OnFlutterMessage(json);

        void Step(string upachara, string option = null) =>
            Msg("{\"type\":\"autoPerform\",\"upachara\":\"" + upachara + "\"" + (option != null ? ",\"option\":\"" + option + "\"" : "") + "}");

        void Cue(string upachara, string cue, string arg = "null") =>
            Msg("{\"type\":\"cue\",\"upachara\":\"" + upachara + "\",\"cue\":\"" + cue + "\",\"arg\":" + arg + "}");

        IEnumerator Run()
        {
            Msg("{\"type\":\"loadSanctum\",\"sceneId\":\"sanctum_ayyappa\",\"alankaram\":\"daily\",\"primary\":\"#1B1A3A\",\"accent\":\"#D4AF37\",\"closingType\":\"curtains\",\"archanaCount\":16}");
            yield return new WaitForSeconds(2f);

            Step("deepam");
            Cue("deepam", "focusIdol");
            yield return new WaitForSeconds(1.5f);
            Cue("deepam", "lightLamp");
            yield return new WaitForSeconds(4f);

            Step("bell");
            for (int i = 0; i < 3; i++) { Cue("bell", "bell"); yield return new WaitForSeconds(1.2f); }

            Step("pushpam");
            for (int i = 0; i < 3; i++) { Cue("pushpam", "flowers", "20"); yield return new WaitForSeconds(2.5f); }

            Step("aarti");
            Cue("aarti", "bell");
            for (int i = 0; i < 3; i++) { Cue("aarti", "aartiCircle"); yield return new WaitForSeconds(3.4f); }

            Step("abhishekam", "milk");
            Cue("abhishekam", "pour", "\"milk\"");
            yield return new WaitForSeconds(8f);

            Step("coconut");
            yield return new WaitForSeconds(1f);
            Cue("coconut", "coconut");
            yield return new WaitForSeconds(2.5f);

            Step("shankh");
            Cue("shankh", "shankh");
            yield return new WaitForSeconds(3f);

            Step("naivedyam");
            Cue("naivedyam", "offerTray", "\"naivedyam\"");
            yield return new WaitForSeconds(2.5f);

            Step("pradakshina");
            Cue("pradakshina", "walkAround");
            yield return new WaitForSeconds(6f);

            Step("archana");
            for (int i = 0; i < 16; i++)
            {
                Cue("archana", "highlightName", i.ToString(CultureInfo.InvariantCulture));
                yield return new WaitForSeconds(0.25f);
                Cue("archana", "flowers", "1");
                yield return new WaitForSeconds(0.45f);
            }

            Step("closing");
            Cue("closing", "playClosingAudio");
            yield return new WaitForSeconds(1.5f);
            Cue("closing", "curtainsClose");
            yield return new WaitForSeconds(6f);
            Msg("{\"type\":\"closeSanctum\"}");
        }
    }
}
