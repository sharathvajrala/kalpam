using System.Collections.Generic;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Padi Pooja: the 18 sacred steps (Pathinettampadi) rising to
    /// Ayyappa's own sannidhanam. See project-docs/padi/SCENE-CONTRACT.md
    /// for the message contract the Flutter wiring consumes.
    ///
    /// The sannidhanam is the Ayyappa plate set, referenced from
    /// Resources/Plates/ayyappa (built by PlateSanctum, nothing copied).
    /// The steps, their 18 deepams, the outer walls and the guardians'
    /// plinths are procedural geometry (no textures). The only new
    /// textures are the two painted guardian plates in
    /// Resources/Plates/padi/ (Karuppu Swami right, Valiya Kadutha
    /// Swami left — scene-completion batch, Item A).
    ///
    /// Modes: Hands-on (primary) waits for the devotee to tap the active
    /// step; Darshan plays the same sequence driven by the narration. In
    /// both, Flutter owns the audio and says when a step is complete; the
    /// lamp lights then and stays lit. Taps anywhere but the active step do
    /// nothing (same rule as the sannidhanam).
    ///
    /// Camera: a full-staircase framing (opening, Sankalpam, closing, song)
    /// and a gentle focus that follows the current step. Both fit their
    /// content into the band between the app's top chips and bottom panel
    /// (SetInsets; bottom capped at 0.55), so no step, lamp or the idol's
    /// base can sit under the panel.
    public class PadiScene : MonoBehaviour
    {
        public const string SceneId = "padi_pooja";
        public const int StepCount = 18;

        // Step meanings (requirements doc): 1-5 Panchendriyas, 6-13
        // Ashtaragas, 14-16 Trigunas, 17 Vidya, 18 Avidya.
        public static string GroupOf(int n) =>
            n <= 5 ? "panchendriya" : n <= 13 ? "ashtaraga" : n <= 16 ? "triguna" : n == 17 ? "vidya" : "avidya";

        static int IndexInGroup(int n) => n <= 5 ? n : n <= 13 ? n - 5 : n <= 16 ? n - 13 : 1;

        /// Scene object / anchor name for step n (1..18), e.g. padi_step_07_ashtaraga_2.
        public static string AnchorName(int n)
        {
            string g = GroupOf(n);
            bool multi = g == "panchendriya" || g == "ashtaraga" || g == "triguna";
            return "padi_step_" + n.ToString("00") + "_" + g + (multi ? "_" + IndexInGroup(n) : "");
        }

        // Guardians, as the devotee faces the steps (screen right / left).
        public const string GuardianRight = "guardian_karuppu";        // Karuppu Swami
        public const string GuardianLeft = "guardian_valiya_kadutha";  // Valiya Kadutha Swami

        // ------------------------------------------------------------ state
        public string Mode { get; private set; } = "handsOn"; // or "darshan"
        public string Phase { get; private set; } = "opening";
        public int Active { get; private set; } = 1;          // 19 = all lit
        public int LitCount { get; private set; }
        bool _awaiting;                                        // tapped, waiting for completeStep

        SanctumRig _rig;
        CameraRig _camRig;
        Camera _cam;
        Transform _root;

        // geometry (world metres)
        const float Rise = 0.12f, Run = 0.2f, Width = 1.6f, Parapet = 0.14f;
        float _yTop, _zTop, _yBase;
        readonly Vector3[] _tread = new Vector3[StepCount + 1];     // centre of each step's top
        readonly Vector3[] _lampBase = new Vector3[StepCount + 1];
        readonly Transform[] _flame = new Transform[StepCount + 1];
        readonly float[] _flameK = new float[StepCount + 1];
        readonly BoxCollider[] _stepCol = new BoxCollider[StepCount + 1];
        readonly bool[] _lit = new bool[StepCount + 1];
        // Per-step flower offering (scene-completion batch, Item B): a
        // scatter of petals per step, dropped onto the tread when the
        // step completes and resting there for the rest of the pooja.
        readonly Transform[] _petals = new Transform[StepCount + 1];
        readonly float[] _petalK = new float[StepCount + 1];
        Transform _highlight;
        Material _highlightMat;
        readonly List<Vector3> _guardCorners = new List<Vector3>();
        readonly List<Vector3> _idolCorners = new List<Vector3>();
        Vector3 _guardianL, _guardianR;

        // framing
        Vector3 _pos, _posGoal, _look, _lookGoal;
        readonly List<Vector3> _interest = new List<Vector3>();
        float _fl, _fr, _fb, _ft;
        bool _snap = true;
        string _framing = "";

        static readonly int ColorId = Shader.PropertyToID("_Color");

        // ------------------------------------------------------------ build
        public void Init(SanctumRig rig, CameraRig camRig, int detail)
        {
            _rig = rig;
            _camRig = camRig;
            _cam = camRig.Cam;
            _camRig.External = true;
            _root = new GameObject("PadiPooja").transform;
            _root.SetParent(rig.Root, false);

            // The steps rise to the sannidhanam's painted floor (the front
            // plate layer): the top step's tread is level with it and just
            // in front of the card, so the solid staircase hides the card's
            // lower edge from every framing.
            var front = rig.Root.Find("Layer_front");
            _yTop = rig.PlatformY;
            _zTop = (front != null ? front.position.z : 0.75f) - 0.02f;
            _yBase = _yTop - StepCount * Rise;

            var idol = rig.Root.Find("Layer_idol");
            if (idol != null)
                foreach (var c in new[] { new Vector3(-0.35f, 0.5f, 0), new Vector3(0.35f, 0.5f, 0), new Vector3(-0.45f, -0.5f, 0), new Vector3(0.45f, -0.5f, 0) })
                    _idolCorners.Add(idol.TransformPoint(c));
            else
                _idolCorners.Add(rig.IdolCenter + Vector3.up * 0.9f);

            BuildSteps(detail);
            BuildSurround();
            BuildGuardians();
            BuildLamps(detail);
            BuildFlowers();
            BuildHighlight();
            HideSanctumItems();
            LampField.SetFog(new Color(0.07f, 0.025f, 0.02f, 1f), 14f, 34f);
            ResetPadi();
            Debug.Log($"[Kalpam] padi scene built: {StepCount} steps, top y={_yTop:F2} z={_zTop:F2}, base y={_yBase:F2}");
            SanctumApp.Notify("padiReady", null, StepCount);
        }

        void OnDestroy()
        {
            if (_camRig != null)
            {
                _camRig.External = false;
                if (_cam != null) _cam.ResetProjectionMatrix();
            }
            LampField.SetFog(new Color(0.07f, 0.025f, 0.02f, 1f), 5.5f, 14f);
        }

        float TreadY(int n) => _yTop - (StepCount - n) * Rise;
        float TreadBack(int n) => _zTop - (StepCount - n) * Run;
        float TreadFront(int n) => TreadBack(n) - Run;

        void BuildSteps(int detail)
        {
            var k = new MeshKit { Detail = detail };
            // Panchaloha-clad steps (bronze-gold), each its own solid block
            // down to the ground so no plate edge shows between them; a
            // stepped stone parapet either side.
            Color bronze = MeshKit.Polished(MeshKit.Hex("#7E5A24"), 0.45f);
            Color edge = MeshKit.Polished(MeshKit.Hex("#E2B04C"), 0.75f);
            Color stone = MeshKit.Stone(MeshKit.Hex("#6E5A48"));
            var cols = new GameObject("padi_steps").transform;
            cols.SetParent(_root, false);
            for (int n = 1; n <= StepCount; n++)
            {
                float y = TreadY(n), zb = TreadBack(n), zf = TreadFront(n);
                float h = y - _yBase + 0.02f;
                k.Box(new Vector3(0, y - h * 0.5f, (zb + zf) * 0.5f), new Vector3(Width, h, Run), bronze);
                // a brighter nosing along the front edge
                k.Box(new Vector3(0, y - 0.012f, zf + 0.012f), new Vector3(Width + 0.002f, 0.026f, 0.026f), edge);
                float ph = h + 0.16f;
                foreach (float sx in new[] { -1f, 1f })
                    k.Box(new Vector3(sx * (Width * 0.5f + Parapet * 0.5f), _yBase + ph * 0.5f - 0.02f, (zb + zf) * 0.5f), new Vector3(Parapet, ph, Run), stone);
                _tread[n] = new Vector3(0, y, (zb + zf) * 0.5f);

                // Tap target: the step's riser and tread, a little generous
                // for elders' fingers (a tap on its lamp counts too).
                var go = new GameObject(AnchorName(n));
                go.transform.SetParent(cols, false);
                go.transform.position = new Vector3(0, y - Rise * 0.5f + 0.04f, (zb + zf) * 0.5f);
                var bc = go.AddComponent<BoxCollider>();
                bc.size = new Vector3(Width, Rise + 0.08f, Run);
                _stepCol[n] = bc;
            }
            // brighter towards the sannidhanam, soft contact shade at each riser foot
            float yTop = _yTop, yBase = _yBase;
            k.Bake((p, nrm, c) =>
            {
                float up = Mathf.InverseLerp(yBase, yTop, p.y);
                float face = nrm.y > 0.5f ? 1f : nrm.z < -0.5f ? 0.78f : 0.6f;
                return c * (0.62f + 0.38f * up) * face;
            });
            MeshKit.Spawn("PadiSteps", _root, k.ToMesh("PadiSteps"), _rig.BakedMat);
        }

        void BuildSurround()
        {
            var k = new MeshKit();
            Color stone = MeshKit.Stone(MeshKit.Hex("#4A3A30"));
            Color dark = MeshKit.Stone(MeshKit.Hex("#2E221C"));
            float zFront = TreadFront(1);
            // ground in front of the steps
            float g0 = zFront - 5f, g1 = _zTop + 1.6f;
            k.Box(new Vector3(0, _yBase - 0.1f, (g0 + g1) * 0.5f), new Vector3(9f, 0.2f, g1 - g0), dark);
            // pillars hide the painted walls' side edges; outer walls beyond
            float pillarZ = _zTop + 1.15f;
            float yHi = _yTop + 3.6f;
            foreach (float sx in new[] { -1f, 1f })
            {
                k.Box(new Vector3(sx * 1.55f, (_yBase + yHi) * 0.5f, pillarZ), new Vector3(0.55f, yHi - _yBase, 0.55f), stone);
                k.Box(new Vector3(sx * 3.4f, (_yBase + yHi) * 0.5f, pillarZ + 0.3f), new Vector3(3.2f, yHi - _yBase, 0.4f), dark);
                // the guardians' plinths at the foot of the steps
                k.Box(new Vector3(sx * GuardianX, _yBase + 0.11f, zFront + 0.55f), new Vector3(0.9f, 0.22f, 0.7f), stone);
            }
            float yb = _yBase;
            k.Bake((p, n, c) => c * (0.7f + 0.3f * Mathf.Clamp01((p.y - yb) / 3f)) * (n.y > 0.5f ? 1f : 0.75f));
            MeshKit.Spawn("PadiSurround", _root, k.ToMesh("PadiSurround"), _rig.BakedMat);
        }

        const float GuardianX = Width * 0.5f + Parapet + 0.62f;
        const float GuardianH = 1.5f;

        void BuildGuardians()
        {
            float z = TreadFront(1) + 0.55f;
            _guardianR = new Vector3(GuardianX, _yBase + 0.22f, z);
            _guardianL = new Vector3(-GuardianX, _yBase + 0.22f, z);
            Guardian(GuardianRight, _guardianR);
            Guardian(GuardianLeft, _guardianL);
        }

        void Guardian(string file, Vector3 foot)
        {
            var tex = Resources.Load<Texture2D>("Plates/padi/" + file);
            float w = GuardianH * 0.5f;
            if (tex == null)
            {
                Debug.LogError("[Kalpam] padi guardian plate missing: " + file);
            }
            else
            {
                tex.wrapMode = TextureWrapMode.Clamp;
                w = GuardianH * tex.width / Mathf.Max(1f, tex.height);
                var shader = Resources.Load<Shader>("KalpamShaders/KalpamPlate");
                if (shader == null) shader = Shader.Find("Kalpam/Plate");
                var mat = new Material(shader) { name = "Plate_" + file, mainTexture = tex, renderQueue = 2950 };
                var quad = new MeshKit();
                quad.Quad(Matrix4x4.identity, w, GuardianH, Color.white);
                var go = MeshKit.Spawn(file, _root, quad.ToMesh(file), mat);
                go.transform.position = foot;
                // face the devotee standing at the foot of the steps
                Vector3 toCam = new Vector3(0, foot.y, TreadFront(1) - 4f) - foot;
                toCam.y = 0;
                go.transform.rotation = Quaternion.LookRotation(-toCam.normalized, Vector3.up);
            }
            var r = Quaternion.LookRotation(-(new Vector3(0, foot.y, TreadFront(1) - 4f) - foot).normalized, Vector3.up);
            foreach (var c in new[] { new Vector3(-w * 0.5f, 0, 0), new Vector3(w * 0.5f, 0, 0), new Vector3(-w * 0.5f, GuardianH, 0), new Vector3(w * 0.5f, GuardianH, 0) })
                _guardCorners.Add(foot + r * c);
        }

        void BuildLamps(int detail)
        {
            // One deepam per step: the same brass lamp as the sannidhanam's
            // deepam, at the middle of each tread near its front edge.
            const float s = 0.8f;
            var lamps = new MeshKit { Detail = Mathf.Min(detail, 12) };
            var profile = new[] {
                new Vector2(0, 0), new Vector2(0.06f, 0), new Vector2(0.03f, 0.03f), new Vector2(0.018f, 0.1f),
                new Vector2(0.04f, 0.12f), new Vector2(0.075f, 0.15f), new Vector2(0.07f, 0.165f), new Vector2(0, 0.155f) };
            for (int n = 1; n <= StepCount; n++)
            {
                _lampBase[n] = new Vector3(0, TreadY(n), TreadFront(n) + 0.07f);
                lamps.Lathe(Matrix4x4.TRS(_lampBase[n], Quaternion.identity, Vector3.one * s), profile, _rig.Dressing.Brass);

                var fk = new MeshKit();
                fk.FlameCross(Vector3.zero, 0.06f, 0.13f, Color.white);
                // root (grows in when lit) > flame (FlameFlicker owns its scale) > halo
                var lamp = new GameObject("padi_lamp_" + n.ToString("00"));
                lamp.transform.SetParent(_root, false);
                lamp.transform.position = _lampBase[n] + new Vector3(0, 0.165f * s, 0);
                var flame = MeshKit.Spawn("Flame", lamp.transform, fk.ToMesh("PadiFlame"), _rig.GlowFlameMat);
                flame.transform.localScale = Vector3.one * 0.95f;
                flame.AddComponent<FlameFlicker>();
                var hk = new MeshKit();
                hk.Quad(Matrix4x4.TRS(new Vector3(0, -0.34f, -0.03f), Quaternion.identity, Vector3.one), 0.95f, 0.78f, new Color(1f, 0.6f, 0.24f, 0.7f));
                MeshKit.Spawn("Halo", flame.transform, hk.ToMesh("PadiHalo"), _rig.GlowDiscMat);
                lamp.SetActive(false);
                _flame[n] = lamp.transform;
            }
            MeshKit.Spawn("PadiLamps", _root, lamps.ToMesh("PadiLamps"), _rig.BakedMat);
        }

        void BuildFlowers()
        {
            // One petal scatter per step (Item B): small coloured quads
            // lying on the tread, in the everyday sanctum's Pushpam
            // palette. Procedural geometry on the baked material — no
            // new textures, no asset bytes. Each step's scatter is one
            // merged mesh, held above the tread until CompleteStep
            // drops it (see Animate), then resting for good.
            var palette = new[]
            {
                MeshKit.Hex("#F2A33A"), MeshKit.Hex("#E85D2A"),
                MeshKit.Hex("#F7E07A"), MeshKit.Hex("#D94B6A"),
            };
            for (int n = 1; n <= StepCount; n++)
            {
                var rng = new System.Random(n * 31 + 7);
                var k = new MeshKit();
                for (int i = 0; i < 14; i++)
                {
                    float px = (float)(rng.NextDouble() * 2 - 1) * (Width * 0.42f);
                    float pz = (float)(rng.NextDouble() * 2 - 1) * (Run * 0.32f);
                    float rot = (float)(rng.NextDouble() * 180);
                    var m = Matrix4x4.TRS(new Vector3(px, 0.004f, pz), Quaternion.Euler(90, 0, rot), Vector3.one);
                    k.Quad(m, 0.028f, 0.02f, palette[rng.Next(palette.Length)]);
                }
                var go = MeshKit.Spawn("padi_flowers_" + n.ToString("00"), _root, k.ToMesh("PadiPetals" + n), _rig.BakedMat);
                go.transform.position = _tread[n] + new Vector3(0, PetalDrop, 0);
                go.SetActive(false);
                _petals[n] = go.transform;
                _petalK[n] = 0;
            }
        }

        const float PetalDrop = 0.3f;

        /// The step's flowers arrive: the petal scatter appears above
        /// the tread and settles onto it (Animate runs the drop).
        void OfferFlowers(int n)
        {
            if (_petals[n] == null) return;
            _petals[n].gameObject.SetActive(true);
            _petalK[n] = 0.001f;
            _petals[n].position = _tread[n] + new Vector3(0, PetalDrop, 0);
        }

        void BuildHighlight()
        {
            // Where to tap: a warm glow on the active step's tread and a
            // bright band along its front edge, pulsing in Hands-on.
            _highlightMat = SanctumMaterials.Additive("PadiActiveStep", 0f, new Color(1f, 0.72f, 0.3f, 0.5f));
            _highlight = new GameObject("PadiActiveGlow").transform;
            _highlight.SetParent(_root, false);
            var k = new MeshKit();
            // tread (horizontal), centred on the tread
            k.Quad(Matrix4x4.TRS(Vector3.zero, Quaternion.Euler(90, 0, 0), new Vector3(Width * 1.1f, Run * 2.6f, 1f)) * Matrix4x4.Translate(new Vector3(0, -0.5f, 0)), 1f, 1f, Color.white);
            // riser band (vertical, facing the devotee) at the front edge
            k.Quad(Matrix4x4.TRS(new Vector3(0, -Rise * 0.5f, -Run * 0.5f - 0.01f), Quaternion.identity, new Vector3(Width * 1.15f, Rise * 2.2f, 1f)) * Matrix4x4.Translate(new Vector3(0, -0.5f, 0)), 1f, 1f, Color.white);
            MeshKit.Spawn("Glow", _highlight, k.ToMesh("PadiActiveGlow"), _highlightMat);
        }

        /// The sannidhanam's own ritual props are not part of Padi Pooja.
        public void HideSanctumItems()
        {
            var deepam = _rig.Root.Find("Deepam");
            if (deepam != null) deepam.gameObject.SetActive(false);
            foreach (var t in new[] { _rig.DeepamFlameObj, _rig.BellPivot, _rig.Coconut, _rig.Shankh, _rig.Kindi, _rig.AartiPlate, _rig.Tray, _rig.Yagnopavitam })
                if (t != null) t.gameObject.SetActive(false);
            if (_rig.Vastram != null) _rig.Vastram.localScale = Vector3.zero;
            var cols = _rig.Root.Find("Colliders");
            if (cols != null) cols.gameObject.SetActive(false);
        }

        // ------------------------------------------------------------ state
        /// Fresh sequence: every lamp unlit, step 1 active, full framing.
        public void ResetPadi()
        {
            HideSanctumItems();
            for (int n = 1; n <= StepCount; n++)
            {
                _lit[n] = false;
                _flameK[n] = 0;
                if (_flame[n] != null) _flame[n].gameObject.SetActive(false);
                _petalK[n] = 0;
                if (_petals[n] != null) _petals[n].gameObject.SetActive(false);
            }
            LitCount = 0;
            Active = 1;
            _awaiting = false;
            Phase = "opening";
            LampField.AmbientTarget = new Color(0.52f, 0.41f, 0.34f);
            LampField.Ambient = LampField.AmbientTarget;
            LampField.Set(LampField.Steps, _tread[1], new Color(1f, 0.62f, 0.3f), 0f, 0.05f);
            LampField.Set(LampField.Spare1, _tread[1], new Color(1f, 0.66f, 0.32f), 0f, 0.1f);
            SetFraming("full");
            _snap = true;
        }

        public void SetMode(string mode)
        {
            Mode = mode == "darshan" ? "darshan" : "handsOn";
            _awaiting = false;
            Debug.Log("[Kalpam] padi mode " + Mode);
        }

        /// opening | sankalpam | step (with n) | abhishekam | archana |
        /// naivedyam | bhajans | closing | song — the booklet order
        /// (scene-completion batch, Item F). Every non-step phase takes
        /// the full framing.
        public void SetPhase(string phase, int step)
        {
            Phase = string.IsNullOrEmpty(phase) ? "opening" : phase;
            if (Phase == "step")
            {
                Active = Mathf.Clamp(step, 1, StepCount);
                _awaiting = false;
                SetFraming("step");
            }
            else SetFraming("full");
            // The sanctum phases' props (Item F): HideSanctumItems put
            // the kindi and the tray away with the everyday props; the
            // abhishekam pour and the naivedyam offering bring their
            // own prop back for their phase, so SanctumApp's cue
            // animations (pour / offerTray) are visible here too.
            if (_rig != null)
            {
                if (Phase == "abhishekam" && _rig.Kindi != null) _rig.Kindi.gameObject.SetActive(true);
                if (Phase == "naivedyam" && _rig.Tray != null) _rig.Tray.gameObject.SetActive(true);
            }
            Debug.Log("[Kalpam] padi phase " + Phase + (Phase == "step" ? " " + Active : ""));
        }

        /// The step's salutation has finished: its lamp lights and stays
        /// lit, and the step receives its flower offering (Item B) —
        /// the spoken instruction's "light the lamp and offer flowers"
        /// is now what the devotee sees.
        public void CompleteStep(int n)
        {
            if (n < 1 || n > StepCount) return;
            if (!_lit[n])
            {
                _lit[n] = true;
                LitCount++;
                _flame[n].gameObject.SetActive(true);
                _flameK[n] = 0.001f;
                OfferFlowers(n);
                UpdateLampLight(n);
                SanctumApp.Notify("padiStepLit", null, n);
            }
            _awaiting = false;
            if (n >= Active)
            {
                // the next step becomes active (Flutter's padiPhase step n+1
                // says the same; either order is fine)
                Active = n + 1;
                if (Phase == "step" && Active <= StepCount) SetFraming("step");
            }
            Debug.Log($"[Kalpam] padi step {n} complete, lamp lit ({LitCount}/{StepCount}), next {(Active <= StepCount ? Active.ToString() : "none")}");
            if (LitCount == StepCount) SanctumApp.Notify("padiComplete", null, StepCount);
        }

        /// Resume: steps 1..count already done (lamps lit at once,
        /// their flower offerings already resting on the treads).
        public void Restore(int count)
        {
            for (int n = 1; n <= Mathf.Clamp(count, 0, StepCount); n++)
            {
                if (_lit[n]) continue;
                _lit[n] = true;
                LitCount++;
                _flame[n].gameObject.SetActive(true);
                _flameK[n] = 1f;
                _flame[n].localScale = Vector3.one;
                if (_petals[n] != null)
                {
                    _petals[n].gameObject.SetActive(true);
                    _petalK[n] = 1f;
                    _petals[n].position = _tread[n];
                }
                UpdateLampLight(n);
            }
            Active = Mathf.Max(Active, Mathf.Clamp(count, 0, StepCount) + 1);
        }

        void UpdateLampLight(int newest)
        {
            Vector3 sum = Vector3.zero;
            int c = 0;
            for (int n = 1; n <= StepCount; n++) if (_lit[n]) { sum += _lampBase[n]; c++; }
            if (c > 0) LampField.Set(LampField.Steps, sum / c + new Vector3(0, 0.3f, -0.4f), new Color(1f, 0.62f, 0.3f), 0.35f + 0.05f * c, 0.05f);
            LampField.Set(LampField.Spare1, _lampBase[newest] + new Vector3(0, 0.15f, -0.1f), new Color(1f, 0.66f, 0.32f), 0.55f, 0.1f);
            float k = (float)c / StepCount;
            LampField.AmbientTarget = Color.Lerp(new Color(0.52f, 0.41f, 0.34f), new Color(0.72f, 0.57f, 0.45f), k);
        }

        // ------------------------------------------------------------- taps
        /// A tap at viewport (x, y), top-left origin (Flutter's convention).
        /// Hands-on only, and only the active step during its step phase;
        /// everything else is inert.
        ///
        /// Item 0 (scene-completion batch): a tap on the ACTIVE step
        /// while `_awaiting` RE-SENDS `padiStepTapped` instead of going
        /// inert. The shipped latch treated the first tap anywhere in
        /// the step phase as the step's one tap — but the step glows
        /// for its whole turn, so a devotee naturally taps while the
        /// salutation is still sounding, before the Flutter flow is
        /// listening; Flutter dropped that first notification, and the
        /// latch then refused every later tap, hard-sticking Hands-on
        /// at step 1 on the founder's phone. Re-notifying is safe:
        /// Flutter's flow buffers an early tap for the current step and
        /// consumes it when its tap wait begins, and a duplicate
        /// notification during the wait completes the same wait.
        public void TapViewport(float x, float yTop)
        {
            string why = null;
            if (Mode != "handsOn") why = "darshan mode";
            else if (Phase != "step") why = "phase " + Phase;
            else if (Active > StepCount) why = "all steps done";
            int hit = HitStep(x, yTop);
            if (why == null && hit != Active) why = hit == 0 ? "not on a step" : "step " + hit + " is not the active step";
            if (why != null)
            {
                Debug.Log($"[Kalpam] padi tap ({x:F3},{yTop:F3}) inert: {why}");
                return;
            }
            bool retap = _awaiting;
            _awaiting = true;
            Debug.Log($"[Kalpam] padi tap ({x:F3},{yTop:F3}) on active step {Active}: {(retap ? "re-notifying (early tap already latched)" : "salutation requested")}");
            SanctumApp.Notify("padiStepTapped", null, Active);
        }

        int HitStep(float x, float yTop)
        {
            if (_cam == null) return 0;
            Ray ray = _cam.ViewportPointToRay(new Vector3(Mathf.Clamp01(x), 1f - Mathf.Clamp01(yTop), 0));
            int best = 0;
            float bestD = float.MaxValue;
            for (int n = 1; n <= StepCount; n++)
            {
                if (_stepCol[n] != null && _stepCol[n].Raycast(ray, out var h, 100f) && h.distance < bestD)
                {
                    bestD = h.distance;
                    best = n;
                }
            }
            return best;
        }

        /// Where step n's tread centre is on screen (viewport, top-left
        /// origin): for the demo's simulated taps and for any Flutter hint.
        public Vector2 ViewportOfStep(int n)
        {
            var v = _cam.WorldToViewportPoint(_tread[Mathf.Clamp(n, 1, StepCount)] + new Vector3(0.45f, -0.02f, 0));
            return new Vector2(v.x, 1f - v.y);
        }

        public Vector2 ViewportOfGuardian(bool right)
        {
            var v = _cam.WorldToViewportPoint((right ? _guardianR : _guardianL) + Vector3.up * GuardianH * 0.5f);
            return new Vector2(v.x, 1f - v.y);
        }

        /// The screen-space bounds (viewport, bottom-left origin) of what the
        /// current framing promises to keep inside the band: full framing =
        /// every step, every lamp, the idol (base and crown) and both
        /// guardians; step focus = steps 1 .. active+2 and their lamps (so
        /// every lit lamp). Logged by the demo for each capture.
        public Rect ContentViewportRect()
        {
            float x0 = 1, y0 = 1, x1 = 0, y1 = 0;
            void Add(Vector3 p)
            {
                var v = _cam.WorldToViewportPoint(p);
                x0 = Mathf.Min(x0, v.x); x1 = Mathf.Max(x1, v.x);
                y0 = Mathf.Min(y0, v.y); y1 = Mathf.Max(y1, v.y);
            }
            int hi = _framing == "full" ? StepCount : Mathf.Min(StepCount, Active + 2);
            for (int n = 1; n <= hi; n++)
            {
                Add(new Vector3(-Width * 0.5f, TreadY(n), TreadFront(n)));
                Add(new Vector3(Width * 0.5f, TreadY(n), TreadFront(n)));
                Add(new Vector3(0, TreadY(n) - Rise, TreadFront(n)));
                Add(_lampBase[n]);
                Add(_lampBase[n] + Vector3.up * 0.14f);
            }
            if (_framing == "full")
            {
                foreach (var c in _idolCorners) Add(c);
                foreach (var c in _guardCorners) Add(c);
            }
            return Rect.MinMaxRect(x0, y0, x1, y1);
        }

        // ---------------------------------------------------------- framing
        void SetFraming(string which)
        {
            _interest.Clear();
            float zFront = TreadFront(1);
            if (which == "full")
            {
                // The whole staircase, both guardians, every lamp, the idol.
                for (int n = 1; n <= StepCount; n++)
                {
                    _interest.Add(new Vector3(-Width * 0.5f - Parapet, TreadY(n) + 0.1f, TreadFront(n)));
                    _interest.Add(new Vector3(Width * 0.5f + Parapet, TreadY(n) + 0.1f, TreadFront(n)));
                    _interest.Add(_lampBase[n] + Vector3.up * 0.2f);
                }
                _interest.Add(new Vector3(-Width * 0.5f, _yBase, zFront));
                _interest.Add(new Vector3(Width * 0.5f, _yBase, zFront));
                _interest.AddRange(_guardCorners);
                _interest.AddRange(_idolCorners);
                float yMid = (_yBase + _idolCorners[0].y) * 0.5f;
                _posGoal = new Vector3(0, _yTop + 0.2f, zFront - 4.8f);
                _lookGoal = new Vector3(0, yMid + 0.25f, (zFront + _zTop) * 0.5f + 0.6f);
            }
            else
            {
                // Gentle focus that follows the current step: the camera
                // closes in on the active step, and the band holds every
                // step from the first to two above the active one, so every
                // lamp lit so far stays in view (and out of the panel zone).
                int a = Mathf.Clamp(Active, 1, StepCount);
                int hi = Mathf.Min(StepCount, a + 2);
                for (int n = 1; n <= hi; n++)
                {
                    _interest.Add(new Vector3(-Width * 0.5f - Parapet, TreadY(n) + 0.06f, TreadFront(n)));
                    _interest.Add(new Vector3(Width * 0.5f + Parapet, TreadY(n) + 0.06f, TreadFront(n)));
                    _interest.Add(new Vector3(0, TreadY(n) - Rise, TreadFront(n)));
                    _interest.Add(_lampBase[n] + Vector3.up * 0.2f);
                }
                int span = hi;
                Vector3 c = (_tread[1] + _tread[hi]) * 0.5f;
                _posGoal = c + new Vector3(0, 0.9f + 0.06f * span, -(1.9f + 0.15f * span));
                _lookGoal = _tread[a] + new Vector3(0, 0.15f, 0.4f);
            }
            _framing = which;
        }

        void LateUpdate()
        {
            if (_cam == null) return;
            float dt = Time.deltaTime;
            if (_snap)
            {
                _pos = _posGoal;
                _look = _lookGoal;
            }
            else
            {
                float k = 1f - Mathf.Exp(-dt * 1.4f);
                _pos = Vector3.Lerp(_pos, _posGoal, k);
                _look = Vector3.Lerp(_look, _lookGoal, k);
            }
            var tr = _cam.transform;
            // a slow breath, as in the sannidhanam
            float bt = Time.time;
            Vector3 breath = new Vector3(Mathf.Sin(bt * 0.31f) * 0.015f, Mathf.Sin(bt * 0.47f) * 0.008f, 0);
            tr.position = _pos + breath;
            tr.rotation = Quaternion.LookRotation(_look - _pos, Vector3.up);
            Fit(dt);
            _snap = false;
            Animate(dt);
        }

        /// Fit the interest points into the band between the app's top
        /// inset and its bottom panel, with an off-centre frustum: the
        /// content sits wholly inside the band whatever the phone's aspect.
        void Fit(float dt)
        {
            if (_cam.aspect < 0.01f || _interest.Count == 0) return;
            var tr = _cam.transform;
            float x0 = float.MaxValue, x1 = float.MinValue, y0 = float.MaxValue, y1 = float.MinValue;
            foreach (var p in _interest)
            {
                Vector3 c = tr.InverseTransformPoint(p);
                if (c.z < 0.1f) continue;
                float x = c.x / c.z, y = c.y / c.z;
                x0 = Mathf.Min(x0, x); x1 = Mathf.Max(x1, x);
                y0 = Mathf.Min(y0, y); y1 = Mathf.Max(y1, y);
            }
            if (x0 > x1) return;
            float mx = (x1 - x0) * 0.05f + 0.01f, my = (y1 - y0) * 0.05f + 0.01f;
            x0 -= mx; x1 += mx; y0 -= my; y1 += my;
            float top = _camRig.InsetTop, bottom = _camRig.InsetBottom;
            float band = Mathf.Max(0.2f, 1f - top - bottom);
            float aspect = _cam.aspect;
            float H = (y1 - y0) / band;
            if (H * aspect < x1 - x0) H = (x1 - x0) / aspect;
            float centre = bottom + band * 0.5f;
            float yc = (y0 + y1) * 0.5f, xc = (x0 + x1) * 0.5f;
            float gb = yc - centre * H, gt = gb + H;
            float gl = xc - H * aspect * 0.5f, gr = gl + H * aspect;
            if (_snap || _fr <= _fl)
            {
                _fl = gl; _fr = gr; _fb = gb; _ft = gt;
            }
            else
            {
                float k = 1f - Mathf.Exp(-dt * 3f);
                _fl = Mathf.Lerp(_fl, gl, k); _fr = Mathf.Lerp(_fr, gr, k);
                _fb = Mathf.Lerp(_fb, gb, k); _ft = Mathf.Lerp(_ft, gt, k);
            }
            float n = _cam.nearClipPlane;
            _cam.projectionMatrix = Matrix4x4.Frustum(_fl * n, _fr * n, _fb * n, _ft * n, n, _cam.farClipPlane);
        }

        void Animate(float dt)
        {
            for (int n = 1; n <= StepCount; n++)
            {
                if (_lit[n] && _flameK[n] < 1f)
                {
                    _flameK[n] = Mathf.MoveTowards(_flameK[n], 1f, dt / 0.6f);
                    _flame[n].localScale = Vector3.one * Mathf.SmoothStep(0, 1, _flameK[n]);
                }
                // the step's petals settle onto the tread (Item B)
                if (_petals[n] != null && _petals[n].gameObject.activeSelf && _petalK[n] > 0 && _petalK[n] < 1f)
                {
                    _petalK[n] = Mathf.MoveTowards(_petalK[n], 1f, dt / 0.9f);
                    float drop = (1f - Mathf.SmoothStep(0, 1, _petalK[n])) * PetalDrop;
                    _petals[n].position = _tread[n] + new Vector3(0, drop, 0);
                }
            }
            bool show = Phase == "step" && Active <= StepCount && !_awaiting;
            _highlight.gameObject.SetActive(show);
            if (show)
            {
                int a = Active;
                _highlight.position = new Vector3(0, TreadY(a) + 0.004f, (TreadBack(a) + TreadFront(a)) * 0.5f);
                float pulse = Mode == "handsOn" ? 1.1f + 0.45f * Mathf.Sin(Time.time * 3f) : 0.6f;
                _highlightMat.SetColor(ColorId, new Color(1f, 0.72f, 0.3f, 1f) * pulse);
            }

            // native taps (desktop / if Unity receives the touch itself)
            if (Input.GetMouseButtonDown(0) && Screen.width > 0 && Screen.height > 0)
                TapViewport(Input.mousePosition.x / Screen.width, 1f - Input.mousePosition.y / Screen.height);
        }

        public string Framing => _framing;
    }
}
