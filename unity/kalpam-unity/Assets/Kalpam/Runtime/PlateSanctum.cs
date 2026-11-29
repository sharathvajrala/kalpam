using System.Collections.Generic;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// The reference darshan camera a plate was painted for, and the mapping
    /// from plate UV (0..1, top-left origin) at a depth to world space.
    public class PlateView
    {
        public Vector3 CamPos;
        public Quaternion CamRot;
        public float VFov;          // degrees
        public float Aspect;        // plate width / height
        public float IdolDepth;
        public Vector3 LookPoint;   // the idol's chest, kept steady while the camera sways

        public float TanHalf => Mathf.Tan(VFov * 0.5f * Mathf.Deg2Rad);
        public Vector3 Forward => CamRot * Vector3.forward;
        public Vector3 Up => CamRot * Vector3.up;
        public Vector3 Right => CamRot * Vector3.right;

        public Vector3 ToWorld(float u, float v, float depth)
        {
            float t = TanHalf;
            return CamPos + Forward * depth
                   + Right * ((u - 0.5f) * 2f * t * Aspect * depth)
                   + Up * ((0.5f - v) * 2f * t * depth);
        }

        public Vector3 ToWorld(Vector2 uv, float depth) => ToWorld(uv.x, uv.y, depth);
    }

    /// Builds a sanctum from a painted plate cut into depth layers
    /// (tool/plates/cut_plate.py -> Resources/Plates/<god>/): walls and
    /// prabhavali, the two curtains, the idol on its peetham, the steps and
    /// floor with the deepam stands. Each layer is a card at its depth in
    /// front of the darshan camera, sized so the home view reads exactly as
    /// the plate; moving the camera gives true parallax between them.
    /// Everything the devotee touches stays real 3D in front of the cards
    /// (the deepam, flowers, abhishekam, the aarti plate, bell, coconut,
    /// shankh, offerings), and the painted flames get living glows.
    /// A god without a plate falls back to the procedural sanctum.
    public static class PlateSanctum
    {
        const string Base = "Plates/";

        public static bool Has(string god) =>
            !string.IsNullOrEmpty(god) && Resources.Load<TextAsset>(Base + god + "/layout") != null;

        static Shader _shader;
        static Shader PlateShader
        {
            get
            {
                if (_shader != null) return _shader;
                _shader = Resources.Load<Shader>("KalpamShaders/KalpamPlate");
                if (_shader == null) _shader = Shader.Find("Kalpam/Plate");
                return _shader;
            }
        }

        static Vector2 UV(Dictionary<string, object> anchors, string key, Vector2 fallback)
        {
            if (anchors != null && anchors.TryGetValue(key, out var o) && o is List<object> l && l.Count >= 2)
                return new Vector2((float)(double)l[0], (float)(double)l[1]);
            return fallback;
        }

        static float F(Dictionary<string, object> d, string k, float fallback) => (float)MiniJson.Num(d, k, fallback);

        public static SanctumRig Build(Transform parent, SanctumDressing d, int detail)
        {
            string god = d.God;
            var layoutText = Resources.Load<TextAsset>(Base + god + "/layout");
            var layout = MiniJson.Parse(layoutText.text) as Dictionary<string, object>;
            var camCfg = layout["camera"] as Dictionary<string, object>;
            var anchors = layout["anchors"] as Dictionary<string, object>;
            // Per-god placement of the real-3D items (Day God plates v2): the
            // lap / yoni collider flowers settle on, the bell's side, the
            // aarti circle. Missing keys keep the Ayyappa values.
            var rigCfg = layout.TryGetValue("rig", out var ro) ? ro as Dictionary<string, object> : null;

            var view = new PlateView
            {
                CamPos = new Vector3(0, F(camCfg, "height", 1.93f), -1.55f),
                CamRot = Quaternion.Euler(F(camCfg, "pitch", 2.5f), 0, 0),
                VFov = F(camCfg, "vfov", 47.5f),
                Aspect = (float)MiniJson.Num(layout, "plateAspect", 0.5),
            };

            var rig = new SanctumRig { Dressing = d, Plate = view };
            var root = new GameObject("PlateSanctum_" + god).transform;
            root.SetParent(parent, false);
            rig.Root = root;

            rig.BakedMat = SanctumMaterials.Baked("KalpamTemple");
            rig.IdolMat = SanctumMaterials.Baked("KalpamIdol");
            rig.GlowFlameMat = SanctumMaterials.Additive("KalpamFlame", 1f, new Color(1f, 0.78f, 0.42f, 1f));
            rig.GlowDiscMat = SanctumMaterials.Additive("KalpamHalo", 0f, new Color(1f, 0.6f, 0.25f, 0.6f));
            rig.StepLampMat = SanctumMaterials.Additive("KalpamStepLamps", 1f, new Color(1f, 0.78f, 0.42f, 1f));
            rig.StepLampMat.SetFloat("_Reveal", -0.01f);

            // ---------------------------------------------------- layers
            var depths = new Dictionary<string, float>();
            var quad = UnitQuad();
            Transform curtainL = null, curtainR = null;
            float curtainDepth = 2.8f;
            int queue = 2900;
            var layers = layout["layers"] as List<object>;
            // back to front
            layers.Sort((a, b) => ((double)((Dictionary<string, object>)b)["depth"]).CompareTo((double)((Dictionary<string, object>)a)["depth"]));
            foreach (var lo in layers)
            {
                var l = lo as Dictionary<string, object>;
                string name = MiniJson.Str(l, "name");
                string file = MiniJson.Str(l, "file", name);
                float depth = F(l, "depth", 3f);
                depths[name] = depth;
                var rect = l["rect"] as List<object>;
                float u0 = (float)(double)rect[0], v0 = (float)(double)rect[1], u1 = (float)(double)rect[2], v1 = (float)(double)rect[3];
                var tex = Resources.Load<Texture2D>(Base + god + "/" + file);
                if (tex == null)
                {
                    Debug.LogError("[Kalpam] plate layer missing: " + god + "/" + file);
                    continue;
                }
                tex.wrapMode = TextureWrapMode.Clamp;
                tex.anisoLevel = 2;
                var mat = new Material(PlateShader) { name = "Plate_" + name, mainTexture = tex };
                mat.renderQueue = queue++;
                if (name == "idol") rig.IdolMat = mat;

                var go = MeshKit.Spawn("Layer_" + name, root, quad, mat);
                float t = view.TanHalf;
                go.transform.position = view.ToWorld((u0 + u1) * 0.5f, (v0 + v1) * 0.5f, depth);
                go.transform.rotation = view.CamRot;
                go.transform.localScale = new Vector3((u1 - u0) * 2f * t * view.Aspect * depth, (v1 - v0) * 2f * t * depth, 1f);
                if (name == "curtain_l") { curtainL = go.transform; curtainDepth = depth; }
                if (name == "curtain_r") curtainR = go.transform;
            }
            float dWall = Get(depths, "walls", 4.3f), dIdol = Get(depths, "idol", 3.2f), dFront = Get(depths, "front", 2.3f);
            view.IdolDepth = dIdol;

            // ---------------------------------------------------- anchors
            Vector2 chest = UV(anchors, "idolChest", new Vector2(0.5f, 0.43f));
            Vector2 feet = UV(anchors, "idolFeet", new Vector2(0.5f, 0.7f));
            Vector2 peetham = UV(anchors, "peethamTop", new Vector2(0.5f, 0.73f));
            Vector2 step = UV(anchors, "stepTop", new Vector2(0.5f, 0.87f));
            Vector2 floor = UV(anchors, "floor", new Vector2(0.5f, 0.95f));
            Vector2 deepam = UV(anchors, "deepam", new Vector2(0.5f, 0.94f));
            Vector2 lampL = UV(anchors, "lampL", new Vector2(0.09f, 0.64f));
            Vector2 lampR = UV(anchors, "lampR", new Vector2(0.91f, 0.64f));

            view.LookPoint = view.ToWorld(chest, dIdol);
            rig.IdolCenter = view.ToWorld(chest, dIdol - 0.15f);
            rig.IdolFeet = view.ToWorld(feet, dIdol - 0.3f);
            rig.IdolBaseY = rig.IdolFeet.y;
            Vector3 floorPt = view.ToWorld(floor, dFront);
            rig.PlatformY = floorPt.y;
            rig.LeftLampFlame = view.ToWorld(lampL, dFront);
            rig.RightLampFlame = view.ToWorld(lampR, dFront);
            rig.StepsLightCenter = view.ToWorld(step, dFront + 0.2f);

            // ------------------------------------------- living painted flames
            var halo = new MeshKit();
            var flames = layout.TryGetValue("flames", out var fo) ? fo as List<object> : null;
            if (flames != null)
            {
                foreach (var f in flames)
                {
                    var fl = f as Dictionary<string, object>;
                    string layer = MiniJson.Str(fl, "layer", "walls");
                    float fd = layer == "front" ? dFront : layer == "idol" ? dIdol : layer == "curtains" ? curtainDepth : dWall;
                    float u = F(fl, "u", 0.5f), v = F(fl, "v", 0.5f), r = F(fl, "r", 0.02f);
                    Vector3 p = view.ToWorld(u, v, fd - 0.02f);
                    float size = Mathf.Max(r, 0.012f) * 2f * view.TanHalf * fd * 3.2f;
                    halo.Quad(Matrix4x4.TRS(p, view.CamRot, Vector3.one), size, size * 1.15f, new Color(1f, 0.62f, 0.26f, 0.22f));
                }
            }
            var haloGo = MeshKit.Spawn("PaintedFlameGlow", root, halo.ToMesh("PaintedFlameGlow"), rig.GlowDiscMat);
            haloGo.AddComponent<PlateGlowPulse>();

            // ----------------------------- real 3D items, in front of the plate
            SanctumBuilder.BuildRitualItems(rig, d, detail);
            // the procedural curtains are replaced by the painted ones
            if (rig.Curtains != null) Object.Destroy(rig.Curtains.gameObject);
            var cur = new GameObject("PlateCurtains");
            cur.transform.SetParent(root, false);
            rig.Curtains = cur.AddComponent<Curtains>();
            float halfAtCurtain = view.TanHalf * view.Aspect * curtainDepth; // half the plate width at that depth
            rig.Curtains.InitPlate(curtainL, curtainR, halfAtCurtain * (1f - 2f * 0.059f) * 1.03f);

            // The devotee's deepam, on the floor in front of the steps.
            var deepamObj = root.Find("Deepam");
            Vector3 deepamBase = view.ToWorld(deepam, dFront - 0.25f);
            const float deepamScale = 0.42f;
            if (deepamObj != null)
            {
                deepamObj.position = deepamBase;
                deepamObj.localScale = Vector3.one * deepamScale;
            }
            rig.DeepamFlame = deepamBase + new Vector3(0, 0.165f * deepamScale, 0);
            rig.DeepamFlameObj.position = rig.DeepamFlame;
            rig.DeepamFlameObj.localScale = Vector3.one * 0.55f;

            // Bell: hangs on the right, in front of the pillar (Shiva: on the
            // left, clear of the trishul).
            Vector2 bellAt = UV(rigCfg, "bell", new Vector2(0.86f, 0.44f));
            rig.BellPivot.position = view.ToWorld(bellAt, dFront + 0.1f);
            rig.BellPivot.localScale = Vector3.one * 0.55f;

            // Coconut and shankh on the floor either side of the deepam.
            rig.CoconutHome.position = view.ToWorld(0.3f, 0.955f, dFront - 0.3f) + Vector3.up * 0.03f;
            rig.Coconut.position = rig.CoconutHome.position;
            rig.Coconut.localScale = Vector3.one * 0.45f;
            rig.ShankhHome = root.InverseTransformPoint(view.ToWorld(0.7f, 0.955f, dFront - 0.3f) + Vector3.up * 0.04f);
            rig.Shankh.localScale = Vector3.one * 0.45f;

            // Kindi on the offering step beside the peetham.
            rig.KindiHome = root.InverseTransformPoint(view.ToWorld(0.25f, step.y, dIdol - 0.55f));
            rig.Kindi.localScale = Vector3.one * 0.5f;
            rig.PourFrom = rig.IdolCenter + new Vector3(0.05f, 0.62f, -0.12f);

            // Aarti: rests in front of the lap; follows the finger on a plane in front of the idol.
            rig.PlateRest = view.ToWorld(UV(rigCfg, "plateRest", new Vector2(0.5f, 0.64f)), dIdol - 0.55f);
            rig.PlatePlaneZ = view.ToWorld(chest, dIdol - 0.5f).z;
            rig.PlateMin = new Vector3(-0.5f, rig.IdolFeet.y - 0.1f, 0);
            rig.PlateMax = new Vector3(0.5f, rig.IdolCenter.y + 0.65f, 0);
            rig.AartiCenter = rig.IdolCenter + new Vector3(0, 0.02f, -0.3f);
            rig.AartiRadius = UV(rigCfg, "aartiRadius", new Vector2(0.34f, 0.42f));
            rig.AartiPlate.position = rig.PlateRest;

            // Naivedyam tray: lifted from the floor onto the peetham at the feet.
            rig.TrayStart = root.InverseTransformPoint(view.ToWorld(0.5f, 0.97f, dFront - 0.35f));
            rig.TrayEnd = root.InverseTransformPoint(view.ToWorld(peetham, dIdol - 0.4f) + Vector3.up * 0.02f);
            rig.Tray.localScale = Vector3.one * 0.6f;

            // Flowers tossed from the devotee's hands at the bottom of the view.
            rig.TossFrom = view.ToWorld(0.5f, 0.9f, dFront - 0.5f);

            // Vastram and yagnopavitam: offered folded onto the peetham beside the feet
            // (the painted idol cannot be re-dressed).
            // (the procedural idol builds these; the plate has its own)
            if (rig.Vastram != null) Object.Destroy(rig.Vastram.gameObject);
            if (rig.Yagnopavitam != null) Object.Destroy(rig.Yagnopavitam.gameObject);
            var vk = new MeshKit { Detail = detail };
            Color silk = MeshKit.Fabric(MeshKit.Hex("#E0A43A")), border = MeshKit.Polished(d.Gold, 0.5f);
            vk.Box(Vector3.zero, new Vector3(0.24f, 0.035f, 0.13f), silk);
            vk.Box(new Vector3(0, 0.019f, -0.05f), new Vector3(0.24f, 0.004f, 0.025f), border);
            var vas = MeshKit.Spawn("Vastram", root, vk.ToMesh("Vastram"), rig.BakedMat);
            vas.transform.position = view.ToWorld(peetham.x - 0.17f, peetham.y, dIdol - 0.4f) + Vector3.up * 0.02f;
            vas.transform.localScale = Vector3.zero;
            rig.Vastram = vas.transform;
            var yk = new MeshKit { Detail = detail };
            for (int i = 0; i < 3; i++)
                yk.Torus(Matrix4x4.TRS(new Vector3(0, i * 0.006f, 0), Quaternion.identity, Vector3.one), 0.05f - i * 0.006f, 0.004f, MeshKit.Matte(MeshKit.Hex("#F7F1DC")), 0, 4);
            var yag = MeshKit.Spawn("Yagnopavitam", root, yk.ToMesh("Yagnopavitam"), rig.BakedMat);
            yag.transform.position = view.ToWorld(peetham.x + 0.17f, peetham.y, dIdol - 0.4f) + Vector3.up * 0.01f;
            yag.SetActive(false);
            rig.Yagnopavitam = yag.transform;

            // ---------------------------------------------------- colliders
            BuildColliders(rig, view, dIdol, dFront, feet, peetham, step, chest,
                UV(rigCfg, "lap", new Vector2(0.5f, 0.6f)), F(rigCfg, "lapWidth", 0.55f), F(rigCfg, "torsoWidth", 0.13f));
            Debug.Log($"[Kalpam] plate sanctum {god}: {layers.Count} layers, {(flames?.Count ?? 0)} living flames");
            return rig;
        }

        static float Get(Dictionary<string, float> d, string k, float f) => d.TryGetValue(k, out var v) ? v : f;

        static void BuildColliders(SanctumRig rig, PlateView view, float dIdol, float dFront, Vector2 feet, Vector2 peetham, Vector2 step,
            Vector2 chest, Vector2 lapAt, float lapWidth, float torsoWidth)
        {
            var root = new GameObject("Colliders").transform;
            root.SetParent(rig.Root, false);
            void Box(Vector3 c, Vector3 s)
            {
                var go = new GameObject("c");
                go.transform.SetParent(root, false);
                go.transform.position = c;
                var bc = go.AddComponent<BoxCollider>();
                bc.size = s;
                rig.Colliders.Add(bc);
            }
            float idolZ = view.ToWorld(0.5f, 0.5f, dIdol).z;
            float idolW = 2f * view.TanHalf * view.Aspect * dIdol;

            // floor in front of the steps
            float fy = rig.PlatformY;
            Box(new Vector3(0, fy - 0.05f, idolZ - 1.6f), new Vector3(4f, 0.1f, 3.2f));
            // offering step: its top where the painted step is
            float sy = view.ToWorld(step, dIdol - 0.6f).y;
            Box(new Vector3(0, (sy + fy) * 0.5f - 0.05f, idolZ - 0.65f), new Vector3(idolW * 0.9f, sy - fy + 0.1f, 0.5f));
            // peetham top, level with the painted rim, out to just in front of the feet
            float py = view.ToWorld(peetham, dIdol - 0.4f).y;
            Box(new Vector3(0, (py + sy) * 0.5f, idolZ - 0.2f), new Vector3(idolW * 0.72f, Mathf.Max(0.05f, py - sy), 0.6f));
            // lap: a capsule across the raised knees (Shiva: the yoni rim;
            // standing gods: a narrow one at the thighs)
            var lap = new GameObject("lap");
            lap.transform.SetParent(root, false);
            lap.transform.position = view.ToWorld(lapAt, dIdol - 0.1f);
            var cap = lap.AddComponent<CapsuleCollider>();
            cap.direction = 0;
            cap.radius = 0.12f;
            cap.height = idolW * lapWidth;
            rig.Colliders.Add(cap);
            // torso
            var torso = new GameObject("torso");
            torso.transform.SetParent(root, false);
            torso.transform.position = view.ToWorld(chest.x, chest.y - 0.008f, dIdol);
            var tc = torso.AddComponent<CapsuleCollider>();
            tc.radius = idolW * torsoWidth;
            tc.height = 0.75f;
            rig.Colliders.Add(tc);
            // behind the idol, so flowers stay in the sanctum
            Box(new Vector3(0, view.ToWorld(0.5f, 0.5f, dIdol).y, idolZ + 0.3f), new Vector3(idolW * 1.2f, 3f, 0.1f));
            // the deepam's plate
            Box(rig.DeepamFlame - new Vector3(0, 0.1f, 0), new Vector3(0.14f, 0.04f, 0.14f));
        }

        static Mesh _quad;
        static Mesh UnitQuad()
        {
            if (_quad != null) return _quad;
            _quad = new Mesh { name = "PlateQuad" };
            _quad.vertices = new[] { new Vector3(-0.5f, -0.5f, 0), new Vector3(0.5f, -0.5f, 0), new Vector3(0.5f, 0.5f, 0), new Vector3(-0.5f, 0.5f, 0) };
            _quad.uv = new[] { new Vector2(0, 0), new Vector2(1, 0), new Vector2(1, 1), new Vector2(0, 1) };
            _quad.normals = new[] { Vector3.back, Vector3.back, Vector3.back, Vector3.back };
            _quad.triangles = new[] { 0, 2, 1, 0, 3, 2 };
            _quad.RecalculateBounds();
            return _quad;
        }
    }

    /// Breathes the glow on the painted flames (each flame its own phase is
    /// too costly for one mesh; a slow shared pulse plus the shader's lamp
    /// light reads as living fire at a glance).
    public class PlateGlowPulse : MonoBehaviour
    {
        MeshRenderer _mr;
        MaterialPropertyBlock _mpb;
        static readonly int ColorId = Shader.PropertyToID("_Color");

        void Awake()
        {
            _mr = GetComponent<MeshRenderer>();
            _mpb = new MaterialPropertyBlock();
        }

        void Update()
        {
            float t = Time.time;
            float k = 0.85f + 0.15f * (Mathf.PerlinNoise(t * 3.1f, 0.7f) - 0.5f) * 2f + 0.05f * Mathf.Sin(t * 11f);
            _mpb.SetColor(ColorId, new Color(1f, 0.6f, 0.25f, 0.45f) * k);
            _mr.SetPropertyBlock(_mpb);
        }
    }
}
