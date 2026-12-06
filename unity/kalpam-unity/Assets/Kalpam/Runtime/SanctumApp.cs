using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Unity side of the SanctumBridge (lib/pooja_engine/sanctum_bridge.dart).
    ///
    /// The Flutter pooja engine stays the single source of truth: it owns
    /// the step sequence, gesture recognition, Watch Mode timelines and the
    /// archana count from the pack. This sanctum renders what it is told:
    /// loadSanctum / beginStep / autoPerform / cue / effect / closeSanctum /
    /// setQuality, and answers with ready / fps / error. Nothing here is
    /// specific to one god; the dressing changes only the look.
    ///
    /// Flutter calls: sendToUnity("KalpamSanctum", "OnFlutterMessage", json)
    public class SanctumApp : MonoBehaviour
    {
        public const string ObjectName = "KalpamSanctum";
        public static SanctumApp Instance { get; private set; }

        SanctumRig _rig;
        CameraRig _cam;
        FlowerShower _flowers;
        SanctumAudio _audio;
        PadiScene _padi;
        readonly HashSet<string> _recordedSfx = new HashSet<string>();
        QualityTier _q;
        bool _tierLocked;

        ParticleSystem _sparks, _droplets, _splash, _smoke, _cocoWater, _embers, _motes, _rings;

        // step state
        string _upachara;
        bool _auto;
        string _option;
        int _target = 1;
        int _archanaCount = 108;
        string _closingType = "curtains";
        string _devoteeName = "", _gotram = "";
        bool _lampLit;
        float _stepLampReveal = -0.01f, _stepLampTarget = -0.01f;

        // aarti / dhoop
        bool _plateActive, _plateOrbiting, _plateIsDhoop;
        float _plateOrbitT;
        Vector3 _plateGoal;

        // abhishekam
        float _pourLevel, _pourShown, _pourLastChange = -10f, _wet;
        bool _pourAuto;
        Color _liquid = Color.white;

        // bell / shankh / coconut / tray / drape
        float _bellT = 10f, _bellAmp;
        float _shankhT = 10f, _shankhHold;
        bool _holding;
        Coroutine _coconutCo;
        GameObject[] _coconutHalves;
        float _tray, _trayTarget, _vastram, _vastramTarget;

        // live toss rate limit
        float _lastToss = -1f;

        // fps
        float _fpsAccum;
        int _fpsFrames;
        int _slowWindows;
        bool _gotMessage;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Bootstrap()
        {
            if (FindFirstObjectByType<SanctumApp>() != null) return;
            var go = new GameObject(ObjectName);
            go.AddComponent<SanctumApp>();
        }

        void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            gameObject.name = ObjectName;
            DontDestroyOnLoad(gameObject);
            Input.multiTouchEnabled = false;
            // Desktop showcase only: keep running without window focus (the
            // CI recording has no window manager, and an unfocused player
            // freezes on its first frame). Inside the app the plugin pauses
            // Unity with the widget, so this stays off there.
            if (System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-kalpamDemo") >= 0)
            {
                Application.runInBackground = true;
                Cursor.visible = false;
            }
            _audio = gameObject.AddComponent<SanctumAudio>();
            _q = QualityTier.For(QualityTier.AutoTier());
            _q.Apply();
            LampField.SetFog(new Color(0.07f, 0.025f, 0.02f, 1f), 5.5f, 14f);
            // A fallback scene until Flutter says which god: the Ayyappa
            // sanctum (first dressed sanctum).
            Build(SanctumDressing.For("sanctum_ayyappa"));
        }

        IEnumerator Start()
        {
            yield return null;
            Send("ready", null, _q.Tier);
            bool demo = Application.isEditor || System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-kalpamDemo") >= 0;
            if (System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-kalpamPadiDemo") >= 0)
            {
                gameObject.AddComponent<PadiDemo>();
                yield break;
            }
            if (demo)
            {
                yield return new WaitForSeconds(2.5f);
                if (!_gotMessage) gameObject.AddComponent<DemoDirector>();
            }
        }

        // ------------------------------------------------------------ build
        void Build(SanctumDressing d)
        {
            if (_padi != null) { DestroyImmediate(_padi); _padi = null; }
            if (_rig != null) Destroy(_rig.Root.gameObject);
            if (_flowers != null) Destroy(_flowers.gameObject);
            LampField.Clear();
            _rig = PlateSanctum.Has(d.God) ? PlateSanctum.Build(transform, d, _q.Detail) : SanctumBuilder.Build(transform, d, _q.Detail);
            _closingType = d.ClosingType;

            if (_cam == null)
            {
                var camGo = new GameObject("DarshanCamera");
                camGo.transform.SetParent(transform, false);
                camGo.tag = "MainCamera";
                _cam = camGo.AddComponent<CameraRig>();
                camGo.AddComponent<AudioListener>();
                // In the app the title chips and the step strip sit over the
                // sanctum (Flutter can send exact values with setInsets).
                bool demoRun = System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-kalpamDemo") >= 0;
                if (!demoRun && !Application.isEditor) _cam.SetInsets(0.06f, 0.15f);
            }
            _cam.Init(_rig);
            PostFx.Apply(_cam.Cam, _q.Tier >= 1);

            var fl = new GameObject("Flowers");
            fl.transform.SetParent(transform, false);
            _flowers = fl.AddComponent<FlowerShower>();
            _flowers.Init(_rig, _q.FlowerCap, _q.FlowerSelfCollide);
            _flowers.SetArchanaCount(_archanaCount);

            BuildParticles();
            if (d.SceneId == PadiScene.SceneId)
            {
                _padi = gameObject.AddComponent<PadiScene>();
                _padi.Init(_rig, _cam, _q.Detail);
            }
            ResetScene();
        }

        void BuildParticles()
        {
            var parent = _rig.Root;
            float ps = _q.ParticleScale;
            var add = SanctumMaterials.Additive("KalpamSpark", 0f, Color.white);
            var soft = SanctumMaterials.Soft("KalpamSoft", Color.white);

            _sparks = ParticleKit.Make("Sparks", parent, add, 0.7f, 0.025f, 1.2f, new Color(1f, 0.8f, 0.4f), new Color(1f, 0.5f, 0.15f), 0.4f, (int)(120 * ps) + 20);

            _droplets = ParticleKit.Make("Abhishekam", parent, soft, 0.9f, 0.03f, 0.25f, Color.white, Color.white, 1.0f, (int)(400 * ps) + 60);
            ParticleKit.Cone(_droplets, 4f, 0.006f);
            ParticleKit.Stretch(_droplets, 0.12f);

            _splash = ParticleKit.Make("Splash", parent, soft, 0.5f, 0.02f, 0.9f, Color.white, Color.white, 1.4f, (int)(200 * ps) + 30);
            ParticleKit.Cone(_splash, 70f, 0.05f);

            // Dhoop smoke (founder brief, 29 Nov 2026; build-28 fix, 5 Dec
            // 2026): the original plume (peak alpha 0.55, 0.14 m discs,
            // 30/s) was effectively invisible — the Glow shader attenuates
            // soft particles by disc-falloff x particle-alpha (~0.09 average
            // coverage), and a mid-grey at that coverage over the bright
            // gold sanctum nets ~2% contrast. The plume is now denser,
            // larger, lighter and far more opaque; only the smoke's own
            // settings change, so flames/droplets (which read fine) are
            // untouched. Anchor unchanged.
            _smoke = ParticleKit.Make("DhoopSmoke", _rig.DhoopSmokeAnchor, soft, 3.4f, 0.24f, 0.24f, new Color(0.58f, 0.56f, 0.53f, 0.85f), new Color(0.54f, 0.52f, 0.49f, 0.85f), -0.05f, (int)(320 * ps) + 60);
            ParticleKit.SizeOverLife(_smoke, 1f, 3.0f);
            ParticleKit.Noise(_smoke, 0.12f, 0.8f);

            _cocoWater = ParticleKit.Make("CoconutWater", parent, soft, 0.6f, 0.022f, 1.4f, new Color(0.95f, 0.97f, 1f, 0.8f), new Color(0.9f, 0.95f, 1f, 0.6f), 1.6f, (int)(120 * ps) + 20);
            ParticleKit.Cone(_cocoWater, 55f, 0.03f);

            _embers = ParticleKit.Make("AartiEmbers", parent, add, 0.6f, 0.02f, 0.05f, new Color(1f, 0.75f, 0.35f), new Color(1f, 0.45f, 0.1f), -0.1f, (int)(140 * ps) + 20);

            _rings = ParticleKit.Make("ShankhRings", parent, add, 1.6f, 0.25f, 0f, new Color(1f, 0.92f, 0.7f, 0.5f), new Color(1f, 0.85f, 0.55f, 0.4f), 0f, 12, true);
            ParticleKit.SizeOverLife(_rings, 0.2f, 6f);

            if (_q.Motes)
            {
                _motes = ParticleKit.Make("Motes", parent, add, 6f, 0.012f, 0.02f, new Color(1f, 0.85f, 0.6f, 0.25f), new Color(1f, 0.7f, 0.4f, 0.15f), -0.002f, 60);
                var shape = _motes.shape;
                shape.shapeType = ParticleSystemShapeType.Box;
                shape.scale = new Vector3(2.4f, 1.6f, 1.6f);
                _motes.transform.position = _rig.IdolCenter + new Vector3(0, 0.3f, -0.6f);
                ParticleKit.Noise(_motes, 0.05f, 0.3f);
                ParticleKit.Rate(_motes, 6f);
            }
        }

        /// Fresh sanctum for a new pooja: devotee's deepam unlit, flowers
        /// cleared, curtains open, standing lamps burning.
        void ResetScene()
        {
            _lampLit = false;
            _rig.DeepamFlameObj.gameObject.SetActive(false);
            _stepLampReveal = _stepLampTarget = -0.01f;
            _rig.StepLampMat.SetFloat("_Reveal", _stepLampReveal);
            LampField.Set(LampField.LeftLamp, _rig.LeftLampFlame, new Color(1f, 0.66f, 0.32f), 0.55f);
            LampField.Set(LampField.RightLamp, _rig.RightLampFlame, new Color(1f, 0.66f, 0.32f), 0.55f);
            LampField.Set(LampField.Deepam, _rig.DeepamFlame, new Color(1f, 0.7f, 0.35f), 0f, 0.12f);
            LampField.Set(LampField.Aarti, _rig.IdolCenter + Vector3.back * 0.4f, new Color(1f, 0.72f, 0.38f), 0f, 0.15f);
            LampField.Set(LampField.Steps, _rig.StepsLightCenter, new Color(1f, 0.6f, 0.28f), 0f, 0.05f);
            LampField.AmbientTarget = new Color(0.68f, 0.54f, 0.44f);
            LampField.Ambient = LampField.AmbientTarget;
            _flowers.ClearAll();
            _rig.Curtains.Target = 0;
            _rig.Curtains.Closed = 0;
            _tray = _trayTarget = 0;
            _rig.Tray.gameObject.SetActive(false);
            _vastram = _vastramTarget = 0;
            _rig.Vastram.localScale = Vector3.zero;
            _rig.Yagnopavitam.gameObject.SetActive(false);
            _wet = 0;
            RestoreCoconut();
            ResetStepVisuals();
            _cam.Home();
            if (_padi != null) _padi.ResetPadi();
        }

        void ResetStepVisuals()
        {
            _plateOrbiting = false;
            _plateActive = _upachara == "aarti" || _upachara == "dhoopam";
            _plateIsDhoop = _upachara == "dhoopam";
            _rig.AartiPlate.gameObject.SetActive(_plateActive);
            _rig.AartiFlame.gameObject.SetActive(_plateActive && !_plateIsDhoop);
            _plateGoal = PlateRest();
            if (_plateActive) _rig.AartiPlate.position = _plateGoal;
            ParticleKit.Rate(_smoke, 0);
            LampField.SetIntensity(LampField.Aarti, _plateActive && !_plateIsDhoop ? 1.1f : 0f);
            _pourLevel = _pourShown = 0;
            _pourAuto = false;
            ParticleKit.Rate(_droplets, 0);
            _rig.Kindi.localPosition = _rig.KindiHome;
            _rig.Kindi.localRotation = Quaternion.identity;
            if (_upachara == "abhishekam") SetLiquid(_option);
            _archanaIndex = -1;
            if (_upachara == "archana")
            {
                _flowers.ResetArchana();
                _flowers.SetArchanaCount(_target > 1 ? _target : _archanaCount);
            }
            _holding = false;
            _shankhHold = 0;
        }

        Vector3 PlateRest() => _rig.PlateRest;

        // ---------------------------------------------------- bridge in/out
        /// Entry point for Flutter (flutter_embed_unity sendToUnity).
        public void OnFlutterMessage(string json)
        {
            _gotMessage = true;
            try
            {
                var m = MiniJson.Parse(json) as Dictionary<string, object>;
                if (m == null) return;
                Handle(m);
            }
            catch (System.Exception e)
            {
                Debug.LogException(e);
                Send("error", null, 0, e.Message);
            }
        }

        void Handle(Dictionary<string, object> m)
        {
            string type = MiniJson.Str(m, "type", "");
            switch (type)
            {
                case "hello":
                    Send("ready", null, _q.Tier);
                    break;
                case "loadSanctum":
                    LoadSanctum(m);
                    break;
                case "beginStep":
                    _upachara = MiniJson.Str(m, "upachara");
                    _option = MiniJson.Str(m, "option");
                    _target = (int)MiniJson.Num(m, "target", 1);
                    _auto = false;
                    ResetStepVisuals();
                    break;
                case "autoPerform":
                    _upachara = MiniJson.Str(m, "upachara");
                    _option = MiniJson.Str(m, "option");
                    _auto = true;
                    ResetStepVisuals();
                    break;
                case "cue":
                    Cue(MiniJson.Str(m, "cue", ""), m.TryGetValue("arg", out var arg) ? arg : null);
                    break;
                case "effect":
                    Effect(MiniJson.Str(m, "effect", ""));
                    break;
                case "setInsets":
                    _cam.SetInsets((float)MiniJson.Num(m, "top", 0.06), (float)MiniJson.Num(m, "bottom", 0.15));
                    break;
                case "setQuality":
                    _tierLocked = true;
                    SetTier((int)MiniJson.Num(m, "tier", 1));
                    break;
                case "stopAll":
                    StopAll();
                    break;
                case "closeSanctum":
                    if (_closingType == "curtains") _rig.Curtains.Target = 1;
                    LampField.SetIntensity(LampField.Aarti, 0);
                    break;
                // Padi Pooja (project-docs/padi/SCENE-CONTRACT.md)
                case "padiMode":
                    if (_padi != null) _padi.SetMode(MiniJson.Str(m, "mode", "handsOn"));
                    break;
                case "padiPhase":
                    if (_padi != null) _padi.SetPhase(MiniJson.Str(m, "phase", "opening"), (int)MiniJson.Num(m, "step", 1));
                    break;
                case "padiCompleteStep":
                    if (_padi != null) _padi.CompleteStep((int)MiniJson.Num(m, "step", 0));
                    break;
                case "padiRestore":
                    if (_padi != null) _padi.Restore((int)MiniJson.Num(m, "lit", 0));
                    break;
                case "padiReset":
                    if (_padi != null) _padi.ResetPadi();
                    break;
                case "peakEvent":
                    // Makara Jyothi etc.: a brighter darshan for the event window.
                    LampField.AmbientTarget = new Color(0.86f, 0.7f, 0.52f);
                    break;
            }
        }

        void LoadSanctum(Dictionary<string, object> m)
        {
            string sceneId = MiniJson.Str(m, "sceneId", "sanctum_generic");
            Color? primary = ParseColor(MiniJson.Str(m, "primary"));
            Color? accent = ParseColor(MiniJson.Str(m, "accent"));
            string closing = MiniJson.Str(m, "closingType", _closingType);
            _archanaCount = Mathf.Max(1, (int)MiniJson.Num(m, "archanaCount", _archanaCount));
            _devoteeName = MiniJson.Str(m, "devoteeName", "");
            _gotram = MiniJson.Str(m, "gotram", "");
            _upachara = null;
            string god = MiniJson.Str(m, "deityId", null);
            // Sounds Flutter plays from real recordings: mute our synthesised stand-ins.
            _recordedSfx.Clear();
            if (m.TryGetValue("recordedSfx", out var rec) && rec is List<object> recList)
                foreach (var r in recList) if (r is string rs) _recordedSfx.Add(rs);
            var d = SanctumDressing.For(sceneId, primary, accent, closing, god);
            bool rebuild = _rig == null || _rig.Dressing.SceneId != d.SceneId || _rig.Dressing.God != d.God
                           || _rig.Dressing.Accent != d.Accent || _rig.Dressing.Primary != d.Primary;
            if (rebuild) Build(d);
            else
            {
                _closingType = d.ClosingType;
                _flowers.SetArchanaCount(_archanaCount);
                ResetScene();
            }
            Debug.Log($"[Kalpam] loadSanctum {sceneId} god={d.God} {(d.FullyBuilt ? "fully built" : "re-dressed")} archana={_archanaCount} devotee='{_devoteeName}' gotram='{_gotram}'");
        }

        static Color? ParseColor(string s)
        {
            if (string.IsNullOrEmpty(s)) return null;
            if (!s.StartsWith("#")) s = "#" + s;
            if (ColorUtility.TryParseHtmlString(s, out Color c)) { c.a = 0; return c; }
            return null;
        }

        /// Scene events back to Flutter (same envelope as ready / fps / error).
        public static void Notify(string type, string upachara, double value)
        {
            Debug.Log("[Kalpam] to flutter: " + type + " " + value.ToString(CultureInfo.InvariantCulture));
            Send(type, upachara, value);
        }

        static void Send(string type, string upachara, double value, string message = null)
        {
            var d = new Dictionary<string, object> { { "type", type } };
            if (upachara != null) d["upachara"] = upachara;
            d["value"] = value;
            if (message != null) d["message"] = message;
            SendToFlutter.Send(MiniJson.Write(d));
        }

        // ------------------------------------------------------------- cues
        void Cue(string cue, object arg)
        {
            switch (cue)
            {
                case "lightLamp": LightLamp(); break;
                case "flowers":
                    int n = arg is double dn ? (int)dn : 20;
                    if (_upachara == "archana") _flowers.OfferArchana(_archanaIndex);
                    else _flowers.Shower(Scaled(n));
                    break;
                case "aartiCircle": StartOrbit(false); break;
                case "dhoopCircle": StartOrbit(true); break;
                case "pour":
                    SetLiquid(arg as string ?? _option);
                    _pourAuto = true;
                    _pourShown = 0; // each offering is a fresh pour
                    break;
                case "coconut": BreakCoconut(); break;
                case "bell": RingBell(); break;
                case "shankh": BlowShankh(); break;
                case "walkAround": _cam.WalkRound(); break;
                case "offerTray": OfferTray(arg as string ?? _upachara); break;
                case "drape": Drape(arg as string ?? _upachara); break;
                case "highlightName":
                    _archanaIndex = arg is double di ? (int)di : _archanaIndex + 1;
                    break;
                case "curtainsClose": _rig.Curtains.Target = 1; break;
                case "playClosingAudio":
                    LampField.AmbientTarget = new Color(0.56f, 0.43f, 0.35f);
                    break;
                case "focusIdol": _cam.Focus(); break;
            }
        }

        int _archanaIndex = -1;

        int Scaled(int n) => n <= 3 ? n : Mathf.Max(3, Mathf.RoundToInt(n * Mathf.Lerp(0.6f, 1f, _q.ParticleScale)));

        // ---------------------------------------------------------- effects
        /// Live feedback while the devotee acts (from the Dart recognizers).
        void Effect(string e)
        {
            int colon = e.IndexOf(':');
            string head = colon >= 0 ? e.Substring(0, colon) : e;
            string arg = colon >= 0 ? e.Substring(colon + 1) : "";
            if (head == "look")
            {
                // parallax drag, in every mode
                var lk = arg.Split(',');
                if (lk.Length == 2 &&
                    float.TryParse(lk[0], NumberStyles.Float, CultureInfo.InvariantCulture, out float lx) &&
                    float.TryParse(lk[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float ly))
                    _cam.Look(lx, ly);
                return;
            }
            if (head == "tap")
            {
                // Padi Pooja: a tap at viewport x,y (top-left origin). Only
                // the active step responds; elsewhere (and in every other
                // scene) a scene tap is inert.
                var tp = arg.Split(',');
                if (_padi != null && tp.Length == 2 &&
                    float.TryParse(tp[0], NumberStyles.Float, CultureInfo.InvariantCulture, out float tx) &&
                    float.TryParse(tp[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float ty))
                    _padi.TapViewport(tx, ty);
                return;
            }
            if (_auto) return; // Watch Mode: the timeline performs, input is ignored
            switch (head)
            {
                case "plate":
                    var xy = arg.Split(',');
                    if (xy.Length == 2 &&
                        float.TryParse(xy[0], NumberStyles.Float, CultureInfo.InvariantCulture, out float px) &&
                        float.TryParse(xy[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float pyv))
                        PlateToScreen(px, pyv);
                    break;
                case "flowers":
                    int n = int.TryParse(arg, out int nn) ? nn : 1;
                    if (_upachara == "archana") _flowers.OfferArchana();
                    else if (n >= 10) _flowers.Shower(Scaled(n));
                    else if (Time.time - _lastToss > 0.06f)
                    {
                        _lastToss = Time.time;
                        _flowers.Toss(1);
                    }
                    break;
                case "pour":
                    if (float.TryParse(arg, NumberStyles.Float, CultureInfo.InvariantCulture, out float lvl))
                    {
                        if (lvl > _pourLevel + 0.001f) _pourLastChange = Time.time;
                        if (lvl < _pourLevel - 0.5f) _wet = Mathf.Max(_wet, 1f); // one full pour completed
                        _pourLevel = lvl;
                    }
                    break;
                case "walk":
                    if (float.TryParse(arg, NumberStyles.Float, CultureInfo.InvariantCulture, out float w)) _cam.SetWalk(w);
                    break;
                case "coconut": BreakCoconut(); break;
                case "bell": RingBell(); break;
                case "shankh": BlowShankh(); break;
                case "hold": _holding = arg == "1"; break;
            }
        }

        // ----------------------------------------------------------- deepam
        void LightLamp()
        {
            if (!_lampLit)
            {
                _lampLit = true;
                _rig.DeepamFlameObj.gameObject.SetActive(true);
                ParticleKit.Burst(_sparks, Mathf.RoundToInt(40 * _q.ParticleScale) + 8, _rig.DeepamFlame);
                LampField.SetIntensity(LampField.Deepam, 1.5f);
                LampField.AmbientTarget = new Color(0.92f, 0.74f, 0.56f);
                if (_rig.Dressing.StepLamps)
                {
                    _stepLampTarget = 1.01f;
                    LampField.SetIntensity(LampField.Steps, 0.9f);
                }
            }
            else
            {
                ParticleKit.Burst(_sparks, 12, _rig.DeepamFlame);
            }
        }

        // ------------------------------------------------------ aarti/dhoop
        Coroutine _ringsCo;
        float _dhoopLogT;

        /// Stop (founder brief, 29 Nov 2026): every running effect ends at
        /// once and the scene returns to idle. Lit lamps and offered flowers
        /// stay where they are; nothing is marked done.
        void StopAll()
        {
            _plateOrbiting = false;
            _plateGoal = PlateRest();
            ParticleKit.Rate(_smoke, 0);
            _smoke.Clear();
            ParticleKit.Rate(_droplets, 0);
            _droplets.Clear();
            _embers.Clear();
            _pourAuto = false;
            _pourLevel = _pourShown = 0;
            _rig.Kindi.localPosition = _rig.KindiHome;
            _rig.Kindi.localRotation = Quaternion.identity;
            if (_ringsCo != null) { StopCoroutine(_ringsCo); _ringsCo = null; }
            _rings.Clear();
            _bellAmp = 0;
            _shankhT = 99f;
            _audio.StopAll();
            Debug.Log("[Kalpam] stopAll");
        }

        void StartOrbit(bool dhoop)
        {
            _plateActive = true;
            _plateIsDhoop = dhoop;
            _rig.AartiPlate.gameObject.SetActive(true);
            _rig.AartiFlame.gameObject.SetActive(!dhoop);
            LampField.SetIntensity(LampField.Aarti, dhoop ? 0f : 1.3f);
            _plateOrbiting = true;
            _plateOrbitT = 0;
        }

        void PlateToScreen(float x, float y)
        {
            if (!_plateActive)
            {
                _plateActive = true;
                _rig.AartiPlate.gameObject.SetActive(true);
                _rig.AartiFlame.gameObject.SetActive(!_plateIsDhoop);
            }
            _plateOrbiting = false;
            var cam = _cam.Cam;
            Ray ray = cam.ViewportPointToRay(new Vector3(Mathf.Clamp01(x), 1f - Mathf.Clamp01(y), 0));
            var plane = new Plane(Vector3.back, new Vector3(0, 0, _rig.PlatePlaneZ));
            if (plane.Raycast(ray, out float dist))
            {
                Vector3 p = ray.GetPoint(dist);
                p.x = Mathf.Clamp(p.x, _rig.PlateMin.x, _rig.PlateMax.x);
                p.y = Mathf.Clamp(p.y, _rig.PlateMin.y, _rig.PlateMax.y);
                _plateGoal = p;
            }
        }

        // ------------------------------------------------------- abhishekam
        void SetLiquid(string option)
        {
            switch (option)
            {
                case "milk": _liquid = new Color(0.98f, 0.97f, 0.93f, 0.95f); break;
                case "panchamrutam": _liquid = new Color(0.86f, 0.62f, 0.3f, 0.9f); break;
                case "ghee": _liquid = new Color(0.98f, 0.82f, 0.35f, 0.9f); break;
                case "turmeric_water": _liquid = new Color(0.98f, 0.78f, 0.2f, 0.75f); break;
                case "bilva_water": _liquid = new Color(0.7f, 0.86f, 0.62f, 0.65f); break;
                case "coconut_water": _liquid = new Color(0.9f, 0.93f, 0.88f, 0.6f); break;
                default: _liquid = new Color(0.75f, 0.88f, 1f, 0.6f); break;
            }
            ParticleKit.Tint(_droplets, _liquid, _liquid * 0.95f);
            ParticleKit.Tint(_splash, _liquid, _liquid * 0.9f);
        }

        // ---------------------------------------------------------- coconut
        void BreakCoconut()
        {
            if (_coconutCo != null) return;
            _coconutCo = StartCoroutine(CoconutRoutine());
        }

        IEnumerator CoconutRoutine()
        {
            var t = _rig.Coconut;
            Vector3 home = _rig.CoconutHome.position;
            Vector3 up = home + new Vector3(0, 0.32f, -0.08f);
            float k = 0;
            while (k < 1f) { k += Time.deltaTime / 0.35f; t.position = Vector3.Lerp(home, up, Mathf.SmoothStep(0, 1, k)); yield return null; }
            k = 0;
            while (k < 1f) { k += Time.deltaTime / 0.09f; t.position = Vector3.Lerp(up, home, k * k); yield return null; }
            if (!_recordedSfx.Contains("coconut")) _audio.PlayCrack();
            t.gameObject.SetActive(false);
            ParticleKit.Burst(_cocoWater, Mathf.RoundToInt(60 * _q.ParticleScale) + 10, home + Vector3.up * 0.04f);
            SpawnHalves(home);
            yield return new WaitForSeconds(0.2f);
            _coconutCo = null;
        }

        void SpawnHalves(Vector3 at)
        {
            ClearHalves();
            _coconutHalves = new GameObject[2];
            for (int i = 0; i < 2; i++)
            {
                var k = new MeshKit { Detail = _q.Detail };
                // half shell: brown outside, white flesh rim, white inside
                var prof = new List<Vector2>();
                for (int s = 0; s <= 6; s++)
                {
                    float a = Mathf.PI / 2f * s / 6f;
                    prof.Add(new Vector2(Mathf.Sin(a) * 0.075f, -Mathf.Cos(a) * 0.068f));
                }
                k.Lathe(Matrix4x4.identity, prof.ToArray(), MeshKit.Matte(MeshKit.Hex("#6B4A2B")));
                k.Lathe(Matrix4x4.identity, new[] { new Vector2(0.074f, 0.0005f), new Vector2(0.06f, 0.0005f), new Vector2(0, -0.012f) }, MeshKit.Matte(MeshKit.Hex("#F6F1E4")));
                var go = MeshKit.Spawn("CoconutHalf", _rig.Root, k.ToMesh("CoconutHalf"), _rig.BakedMat);
                go.transform.position = at + new Vector3(i == 0 ? -0.04f : 0.04f, 0.02f, 0);
                go.transform.rotation = Quaternion.Euler(0, 0, i == 0 ? 80 : -80);
                var col = go.AddComponent<SphereCollider>();
                col.radius = 0.06f;
                var rb = go.AddComponent<Rigidbody>();
                rb.mass = 0.3f;
                rb.linearVelocity = new Vector3(i == 0 ? -0.6f : 0.6f, 0.9f, -0.2f);
                rb.angularVelocity = new Vector3(0, 0, i == 0 ? 5f : -5f);
                _coconutHalves[i] = go;
            }
        }

        void ClearHalves()
        {
            if (_coconutHalves == null) return;
            foreach (var h in _coconutHalves) if (h != null) Destroy(h);
            _coconutHalves = null;
        }

        void RestoreCoconut()
        {
            if (_coconutCo != null) { StopCoroutine(_coconutCo); _coconutCo = null; }
            ClearHalves();
            _rig.Coconut.gameObject.SetActive(true);
            _rig.Coconut.position = _rig.CoconutHome.position;
        }

        // ------------------------------------------------------ bell/shankh
        void RingBell()
        {
            _bellT = 0;
            _bellAmp = Mathf.Min(28f, _bellAmp * 0.4f + 22f);
            if (!_recordedSfx.Contains("bell")) _audio.PlayBell();
        }

        void BlowShankh()
        {
            _shankhT = 0;
            if (!_recordedSfx.Contains("shankh")) _audio.PlayShankh();
            ParticleKit.Burst(_rings, 1, _rig.Shankh.position + new Vector3(0, 0.1f, 0));
            if (_ringsCo != null) StopCoroutine(_ringsCo);
            _ringsCo = StartCoroutine(MoreRings());
        }

        IEnumerator MoreRings()
        {
            for (int i = 0; i < 3; i++)
            {
                yield return new WaitForSeconds(0.45f);
                ParticleKit.Burst(_rings, 1, _rig.Shankh.position + new Vector3(0, 0.12f, 0));
            }
        }

        // -------------------------------------------------------- offerings
        void OfferTray(string what)
        {
            _rig.Tray.gameObject.SetActive(true);
            _tray = 0.001f;
            _trayTarget = 1;
        }

        void Drape(string what)
        {
            if (what == "yagnopavitam") _rig.Yagnopavitam.gameObject.SetActive(true);
            else _vastramTarget = 1;
        }

        void SetTier(int tier)
        {
            int t = Mathf.Clamp(tier, 0, 2);
            if (t == _q.Tier) return;
            _q = QualityTier.For(t);
            _q.Apply();
            if (_flowers != null) _flowers.Cap = _q.FlowerCap;
            if (_cam != null) PostFx.Apply(_cam.Cam, _q.Tier >= 1);
        }

        // ------------------------------------------------------------ frame
        void Update()
        {
            float dt = Time.deltaTime;
            float time = Time.time;
            if (_rig == null) return;

            // 18-step lamp cascade
            if (_stepLampReveal < _stepLampTarget)
            {
                _stepLampReveal = Mathf.MoveTowards(_stepLampReveal, _stepLampTarget, dt * 0.45f);
                _rig.StepLampMat.SetFloat("_Reveal", _stepLampReveal);
            }

            // aarti / dhoop plate
            if (_plateActive)
            {
                var plate = _rig.AartiPlate;
                if (_plateOrbiting)
                {
                    _plateOrbitT += dt / 3.2f;
                    float a = Mathf.PI / 2f - _plateOrbitT * Mathf.PI * 2f; // clockwise as the devotee sees it
                    Vector3 c = _rig.AartiCenter;
                    _plateGoal = c + new Vector3(Mathf.Cos(a) * _rig.AartiRadius.x, Mathf.Sin(a) * _rig.AartiRadius.y, 0);
                    if (_plateOrbitT >= 1f) { _plateOrbiting = false; _plateGoal = PlateRest(); }
                }
                plate.position = Vector3.Lerp(plate.position, _plateGoal, 1f - Mathf.Exp(-dt * (_plateOrbiting ? 30f : 14f)));
                if (!_plateIsDhoop)
                {
                    LampField.Move(LampField.Aarti, _rig.AartiFlame.position + Vector3.up * 0.05f);
                    _embers.transform.position = _rig.AartiFlame.position + Vector3.up * 0.04f;
                    if (Random.value < 0.35f * _q.ParticleScale) _embers.Emit(1);
                }
                else
                {
                    // Smoke only while the dhoop turns run (build 28: 80/s —
                    // overlapping billboards are what make the plume read).
                    float rate = _plateOrbiting ? 80f * _q.ParticleScale : 0f;
                    ParticleKit.Rate(_smoke, rate);
                    _dhoopLogT += dt;
                    if (_plateOrbiting && _dhoopLogT >= 1f)
                    {
                        _dhoopLogT = 0;
                        Debug.Log("[Kalpam] dhoop rate=" + rate.ToString("F1") + " alive=" + _smoke.particleCount);
                    }
                }
            }

            // abhishekam: hands-on level from the recognizer, or auto pour
            if (_upachara == "abhishekam" || _pourAuto)
            {
                bool pouring = _pourAuto ? _pourShown < 1f : (time - _pourLastChange) < 0.25f;
                if (_pourAuto) _pourShown = Mathf.MoveTowards(_pourShown, 1f, dt / 3.8f);
                else _pourShown = Mathf.Max(_pourShown, _pourLevel);
                Vector3 above = _rig.PourFrom;
                Vector3 home = _rig.Root.TransformPoint(_rig.KindiHome);
                float lift = Mathf.Clamp01(_pourShown * 4f + (pouring ? 1f : 0f));
                _rig.Kindi.position = Vector3.Lerp(_rig.Kindi.position, Vector3.Lerp(home, above, lift), 1f - Mathf.Exp(-dt * 5f));
                _rig.Kindi.rotation = Quaternion.Slerp(_rig.Kindi.rotation, Quaternion.Euler(pouring ? 62f : 15f * lift, 0, 0), 1f - Mathf.Exp(-dt * 4f));
                Vector3 spout = _rig.Kindi.TransformPoint(new Vector3(0, 0.15f, -0.16f));
                _droplets.transform.position = spout;
                _droplets.transform.rotation = Quaternion.LookRotation(Vector3.down);
                ParticleKit.Rate(_droplets, pouring ? 180f * _q.ParticleScale + 30f : 0f);
                if (pouring)
                {
                    _wet = Mathf.Min(1f, _wet + dt * 0.18f);
                    if (Random.value < 0.5f) ParticleKit.Burst(_splash, 1, _rig.IdolFeet + new Vector3(Random.Range(-0.12f, 0.12f), 0.02f, 0.05f));
                }
                if (_pourAuto && _pourShown >= 1f)
                {
                    // The kindi goes back home once the guided pour ends.
                    _pourAuto = false;
                    _pourShown = _pourLevel = 0;
                }
            }
            _wet = Mathf.MoveTowards(_wet, 0f, dt * 0.01f);
            _rig.IdolMat.SetFloat("_Wet", _wet);

            // bell swing (damped)
            _bellT += dt;
            float swing = _bellAmp * Mathf.Exp(-_bellT * 1.6f) * Mathf.Sin(_bellT * 9f);
            _rig.BellPivot.localRotation = Quaternion.Euler(0, 0, swing);

            // shankh: lift and glow while blown or held
            _shankhT += dt;
            float blow = Mathf.Clamp01(1f - Mathf.Abs(_shankhT - 1.2f) / 1.4f);
            if (_holding) _shankhHold = Mathf.MoveTowards(_shankhHold, 1f, dt / 0.8f);
            else _shankhHold = Mathf.MoveTowards(_shankhHold, 0f, dt * 2f);
            float raise = Mathf.Max(blow, _shankhHold * 0.8f);
            _rig.Shankh.localPosition = _rig.ShankhHome + new Vector3(0, raise * 0.22f, -raise * 0.05f);
            _rig.Shankh.localRotation = Quaternion.Euler(0, 25, 8 + raise * 40f);

            // tray and vastram
            if (_tray > 0) _tray = Mathf.MoveTowards(_tray, _trayTarget, dt / 1.6f);
            if (_rig.Tray.gameObject.activeSelf)
            {
                Vector3 start = _rig.TrayStart;
                Vector3 end = _rig.TrayEnd;
                Vector3 p = Vector3.Lerp(start, end, Mathf.SmoothStep(0, 1, _tray)) + Vector3.up * Mathf.Sin(_tray * Mathf.PI) * 0.35f;
                _rig.Tray.localPosition = p;
            }
            _vastram = Mathf.MoveTowards(_vastram, _vastramTarget, dt / 1.4f);
            _rig.Vastram.localScale = Vector3.one * Mathf.SmoothStep(0, 1, _vastram);

            LampField.Tick(dt, time);
            TrackFps(dt);
        }

        void TrackFps(float dt)
        {
            _fpsAccum += dt;
            _fpsFrames++;
            if (_fpsAccum < 2f) return;
            float fps = _fpsFrames / _fpsAccum;
            _fpsAccum = 0;
            _fpsFrames = 0;
            Send("fps", null, System.Math.Round(fps, 1));
            if (_tierLocked || _q.Tier == 0) return;
            if (fps < _q.TargetFps * 0.72f) _slowWindows++; else _slowWindows = 0;
            if (_slowWindows >= 3)
            {
                _slowWindows = 0;
                SetTier(_q.Tier - 1);
                Debug.Log("[Kalpam] dropped to quality tier " + _q.Tier + " at " + fps.ToString("F1") + " fps");
            }
        }
    }
}
