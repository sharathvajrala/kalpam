using System.Collections.Generic;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Handles to the parts of a generated sanctum that move or light up.
    public class SanctumRig
    {
        public Transform Root;
        public SanctumDressing Dressing;
        public float PlatformY;
        public float IdolBaseY;
        public Vector3 IdolCenter;     // chest height, used for focus/aarti
        public Vector3 IdolFeet;       // where archana flowers gather
        public Vector3 DeepamFlame;
        public Vector3 LeftLampFlame, RightLampFlame;
        public Vector3 StepsLightCenter;

        public Material BakedMat, IdolMat, GlowFlameMat, GlowDiscMat, StepLampMat;
        public Transform Idol;
        public Transform DeepamFlameObj;     // hidden until lit
        public Transform BellPivot;
        public Transform Coconut;
        public Transform CoconutHome;
        public Transform Shankh;
        public Transform Kindi;
        public Transform AartiPlate;
        public Transform AartiFlame;
        public Transform DhoopSmokeAnchor;
        public Transform Tray;
        public Transform Vastram;
        public Transform Yagnopavitam;
        public Curtains Curtains;
        public List<Collider> Colliders = new List<Collider>();

        // Where the ritual items rest and move (local to Root unless noted).
        // The procedural sanctum and the painted plate sanctum each fill these.
        public PlateView Plate;               // null for the procedural sanctum
        public Vector3 KindiHome, ShankhHome, TrayStart, TrayEnd;
        public Vector3 PlateRest;              // world
        public float PlatePlaneZ = 0.8f;
        public Vector3 PlateMin = new Vector3(-0.85f, 0, 0), PlateMax = new Vector3(0.85f, 0, 0);
        public Vector3 AartiCenter;            // world
        public Vector2 AartiRadius = new Vector2(0.36f, 0.4f);
        public Vector3 PourFrom;               // world
        public Vector3 TossFrom;               // world
    }

    /// Generates the whole sanctum from primitives. One call, one dressing,
    /// a handful of draw calls: the static temple is a single mesh.
    public static class SanctumBuilder
    {
        // Layout (metres). z points from the devotee into the sanctum.
        const float StepDepth = 0.09f;
        const float PlatformDepth = 2.5f;
        const float PlatformCenterZ = 1.25f;
        const float PlatformHalfW = 1.7f;
        const float DoorZ = 0.2f;
        const float DoorHalfW = 0.98f;
        const float DoorH = 2.5f;
        const float WallH = 3.0f;
        const float PeethamZ = 1.5f;

        static readonly Color Marigold = MeshKit.Hex("#F2A33A");
        static readonly Color MarigoldDeep = MeshKit.Hex("#E8762A");
        static readonly Color Jasmine = MeshKit.Hex("#F7F1DC");
        static readonly Color Rose = MeshKit.Hex("#C8324A");
        static readonly Color Leaf = MeshKit.Hex("#3F6B2A");
        static readonly Color IdolStone = MeshKit.Hex("#2B2320");

        public static SanctumRig Build(Transform parent, SanctumDressing d, int detail)
        {
            var rig = new SanctumRig { Dressing = d };
            var root = new GameObject("Sanctum_" + d.SceneId).transform;
            root.SetParent(parent, false);
            rig.Root = root;
            float py = d.PlatformY;
            rig.PlatformY = py;
            rig.IdolBaseY = py + 0.40f;

            rig.BakedMat = SanctumMaterials.Baked("KalpamTemple");
            rig.IdolMat = SanctumMaterials.Baked("KalpamIdol");
            rig.GlowFlameMat = SanctumMaterials.Additive("KalpamFlame", 1f, new Color(1f, 0.78f, 0.42f, 1f));
            rig.GlowDiscMat = SanctumMaterials.Additive("KalpamHalo", 0f, new Color(1f, 0.6f, 0.25f, 0.6f));
            rig.StepLampMat = SanctumMaterials.Additive("KalpamStepLamps", 1f, new Color(1f, 0.78f, 0.42f, 1f));
            rig.StepLampMat.SetFloat("_Reveal", -0.01f);

            var k = new MeshKit { Detail = detail };
            BuildTemple(k, d, rig);
            BakeTemple(k, rig);
            MeshKit.Spawn("Temple", root, k.ToMesh("KalpamTemple"), rig.BakedMat);

            // Always-burning standing lamps (kuthuvilakku) and the halo glow.
            var glow = new MeshKit { Detail = detail };
            var halo = new MeshKit();
            foreach (var lampTop in new[] { rig.LeftLampFlame, rig.RightLampFlame })
            {
                for (int w = 0; w < 5; w++)
                {
                    float a = w * Mathf.PI * 2f / 5f;
                    glow.FlameCross(lampTop + new Vector3(Mathf.Cos(a) * 0.09f, 0, Mathf.Sin(a) * 0.09f), 0.05f, 0.11f, Color.white);
                }
                // Warm glow around the lamp head (every tier; bloom adds to it on tier 1-2).
                halo.Quad(Matrix4x4.TRS(lampTop + new Vector3(0, -0.24f, -0.05f), Quaternion.identity, Vector3.one), 0.7f, 0.6f, new Color(1f, 0.58f, 0.22f, 0.55f));
            }
            MeshKit.Spawn("StandingLampFlames", root, glow.ToMesh("StandingLampFlames"), rig.GlowFlameMat).AddComponent<FlameFlicker>();
            MeshKit.Spawn("StandingLampHalos", root, halo.ToMesh("StandingLampHalos"), rig.GlowDiscMat);

            if (d.StepLamps)
            {
                var sl = new MeshKit { Detail = detail };
                float halfW = 0.95f;
                for (int i = 0; i < d.Steps; i++)
                {
                    float y = (i + 1) * d.StepRise + 0.035f;
                    float z = -d.Steps * StepDepth + i * StepDepth + 0.03f;
                    float order = (i + 0.5f) / d.Steps;
                    sl.FlameCross(new Vector3(-halfW + 0.08f, y, z), 0.035f, 0.07f, Color.white, order);
                    sl.FlameCross(new Vector3(halfW - 0.08f, y, z), 0.035f, 0.07f, Color.white, order);
                }
                MeshKit.Spawn("StepLampFlames", root, sl.ToMesh("StepLampFlames"), rig.StepLampMat).AddComponent<FlameFlicker>();
                rig.StepsLightCenter = new Vector3(0, d.PlatformY * 0.5f, -d.Steps * StepDepth * 0.5f);
            }

            BuildIdol(rig, d, detail);
            BuildRitualItems(rig, d, detail);
            BuildColliders(rig, d);
            rig.KindiHome = new Vector3(-0.5f, py, 1.05f);
            rig.ShankhHome = new Vector3(-0.62f, py + 0.11f, 0.45f);
            rig.TrayStart = new Vector3(0, py + 0.02f, 0.35f);
            rig.TrayEnd = new Vector3(0, rig.IdolBaseY - 0.36f + 0.02f, 0.95f);
            rig.PlateRest = new Vector3(0, rig.IdolCenter.y - 0.18f, 0.8f);
            rig.PlatePlaneZ = 0.8f;
            rig.PlateMin = new Vector3(-0.85f, py + 0.2f, 0);
            rig.PlateMax = new Vector3(0.85f, rig.IdolBaseY + 1.2f, 0);
            rig.AartiCenter = rig.IdolCenter + new Vector3(0, -0.05f, -0.42f);
            rig.PourFrom = rig.IdolCenter + new Vector3(0.05f, 0.75f, -0.12f);
            rig.TossFrom = new Vector3(0, py + 0.35f, 0.35f);
            return rig;
        }

        // ------------------------------------------------------------ temple
        static void BuildTemple(MeshKit k, SanctumDressing d, SanctumRig rig)
        {
            float py = d.PlatformY;
            Color gold = d.Gold, brass = d.Brass;
            Color stone = MeshKit.Stone(SanctumDressing.Stone);
            Color stoneDark = MeshKit.Stone(SanctumDressing.StoneDark);
            Color maroon = MeshKit.Matte(SanctumDressing.Maroon);
            Color maroonDeep = MeshKit.Matte(SanctumDressing.MaroonDeep);
            // Warm ivory wall plaster (frozen samples): maroon stays on the
            // inset panels, pillars and step cheeks.
            Color ivoryWall = MeshKit.Stone(MeshKit.Hex("#EADCBF"));
            Color wood = MeshKit.Matte(SanctumDressing.Wood);
            var I = Matrix4x4.identity;

            // Courtyard floor.
            k.Box(new Vector3(0, -0.05f, 0.8f), new Vector3(10f, 0.1f, 13f), stoneDark);

            // Steps (Pathinettam Padi for Ayyappa): ivory treads, gold risers,
            // brass rails with posts.
            float zFront = -d.Steps * StepDepth;
            for (int i = 0; i < d.Steps; i++)
            {
                float top = (i + 1) * d.StepRise;
                float z0 = zFront + i * StepDepth;
                float w = 1.9f;
                k.Box(new Vector3(0, top / 2f, z0 + StepDepth / 2f), new Vector3(w, top, StepDepth + 0.001f), stone);
                k.Box(new Vector3(0, top - d.StepRise / 2f, z0 - 0.004f), new Vector3(w * 0.98f, d.StepRise * 0.7f, 0.01f), gold);
                // sloped cheek walls, one block per step
                foreach (float sx in new[] { -1.02f, 1.02f })
                    k.Box(new Vector3(sx, (top + 0.08f) / 2f, z0 + StepDepth / 2f), new Vector3(0.12f, top + 0.08f, StepDepth + 0.001f), maroonDeep);
                if (d.StepLamps)
                {
                    // tiny clay-brass diyas at both ends of every step
                    foreach (float sx in new[] { -0.87f, 0.87f })
                        k.Lathe(Matrix4x4.Translate(new Vector3(sx, top, z0 + 0.03f)),
                            new[] { new Vector2(0, 0), new Vector2(0.025f, 0.005f), new Vector2(0.032f, 0.025f), new Vector2(0.026f, 0.03f), new Vector2(0, 0.022f) }, brass, 8);
                }
                if (i % 3 == 0 || i == d.Steps - 1)
                {
                    foreach (float sx in new[] { -1.02f, 1.02f })
                        k.Cylinder(Matrix4x4.Translate(new Vector3(sx, top, z0 + StepDepth / 2f)), 0.022f, 0.018f, 0.32f, brass, 8);
                }
            }
            // rails (sloped)
            foreach (float sx in new[] { -1.02f, 1.02f })
            {
                Vector3 a = new Vector3(sx, d.StepRise + 0.32f, zFront + StepDepth / 2f);
                Vector3 b = new Vector3(sx, py + 0.32f, -StepDepth / 2f);
                k.Limb(a, b, 0.02f, 0.02f, brass);
            }

            // Platform (sreekovil floor) with a gold edge band.
            k.Box(new Vector3(0, py / 2f, PlatformCenterZ), new Vector3(PlatformHalfW * 2f, py, PlatformDepth), stone);
            k.Box(new Vector3(0, py - 0.02f, PlatformCenterZ - PlatformDepth / 2f - 0.005f), new Vector3(PlatformHalfW * 2f, 0.04f, 0.012f), gold);

            // Sreekovil walls: maroon with gold-framed panels.
            float wallTop = py + WallH;
            float backZ = PlatformCenterZ + PlatformDepth / 2f - 0.05f;
            k.Box(new Vector3(0, py + WallH / 2f, backZ), new Vector3(PlatformHalfW * 2f, WallH, 0.1f), ivoryWall);
            k.Box(new Vector3(0, py + 1.55f, backZ - 0.06f), new Vector3(2.2f, 2.3f, 0.02f), maroonDeep);
            Frame(k, new Vector3(0, py + 1.55f, backZ - 0.075f), 2.24f, 2.34f, 0.04f, gold);
            foreach (float sx in new[] { -1f, 1f })
            {
                float sideLen = backZ - DoorZ;
                k.Box(new Vector3(sx * (PlatformHalfW - 0.05f), py + WallH / 2f, DoorZ + sideLen / 2f), new Vector3(0.1f, WallH, sideLen), ivoryWall);
                k.Box(new Vector3(sx * (PlatformHalfW - 0.11f), py + 1.5f, DoorZ + sideLen / 2f), new Vector3(0.02f, 1.9f, sideLen * 0.7f), maroonDeep);
                // front wall pieces beside the door
                float fw = PlatformHalfW - DoorHalfW - 0.06f;
                k.Box(new Vector3(sx * (DoorHalfW + 0.06f + fw / 2f), py + WallH / 2f, DoorZ), new Vector3(fw, WallH, 0.12f), ivoryWall);
                Frame(k, new Vector3(sx * (DoorHalfW + 0.06f + fw / 2f), py + 1.4f, DoorZ - 0.065f), fw * 0.7f, 1.7f, 0.03f, gold);
                // door posts
                k.Box(new Vector3(sx * DoorHalfW, py + DoorH / 2f, DoorZ - 0.01f), new Vector3(0.12f, DoorH, 0.16f), gold);
                // brass dwarapalaka niches: a simple lamp bracket
                k.Torus(Matrix4x4.TRS(new Vector3(sx * (DoorHalfW + 0.06f + fw / 2f), py + 0.6f, DoorZ - 0.08f), Quaternion.Euler(90, 0, 0), Vector3.one), 0.12f, 0.02f, brass);
            }
            k.Box(new Vector3(0, py + DoorH + 0.08f, DoorZ - 0.01f), new Vector3(DoorHalfW * 2f + 0.12f, 0.16f, 0.17f), gold);
            k.Box(new Vector3(0, py + DoorH + 0.16f + (WallH - DoorH - 0.16f) / 2f, DoorZ), new Vector3(DoorHalfW * 2f, WallH - DoorH - 0.16f, 0.12f), ivoryWall);
            // kirtimukha medallion above the door
            k.Torus(Matrix4x4.TRS(new Vector3(0, py + DoorH + 0.42f, DoorZ - 0.07f), Quaternion.Euler(90, 0, 0), Vector3.one), 0.13f, 0.025f, gold);
            k.Sphere(Matrix4x4.TRS(new Vector3(0, py + DoorH + 0.42f, DoorZ - 0.07f), Quaternion.identity, new Vector3(1, 1, 0.4f)), 0.09f, gold);

            // Ceiling and the Kerala-style copper-gold pyramid roof + finial.
            k.Box(new Vector3(0, wallTop + 0.04f, PlatformCenterZ + 0.1f), new Vector3(PlatformHalfW * 2f + 0.3f, 0.08f, PlatformDepth - 0.1f), wood);
            k.Lathe(Matrix4x4.TRS(new Vector3(0, wallTop + 0.08f, PlatformCenterZ + 0.1f), Quaternion.Euler(0, 45, 0), Vector3.one),
                new[] { new Vector2(0, 0), new Vector2(2.6f, 0), new Vector2(2.6f, 0.05f), new Vector2(0.25f, 1.15f), new Vector2(0, 1.2f) }, MeshKit.Gold(MeshKit.Hex("#A8642E")), 4);
            Kalasham(k, new Vector3(0, wallTop + 1.2f, PlatformCenterZ + 0.1f), 0.5f, gold);

            // Outer pillars framing the view.
            foreach (float sx in new[] { -2.05f, 2.05f })
            {
                var pm = Matrix4x4.Translate(new Vector3(sx, 0, -0.35f));
                k.Lathe(pm, new[] {
                    new Vector2(0, 0), new Vector2(0.24f, 0), new Vector2(0.24f, 0.18f), new Vector2(0.17f, 0.24f),
                    new Vector2(0.15f, 0.3f), new Vector2(0.15f, wallTop - 0.4f), new Vector2(0.2f, wallTop - 0.3f),
                    new Vector2(0.26f, wallTop - 0.15f), new Vector2(0.26f, wallTop), new Vector2(0, wallTop) }, maroon, 8);
                foreach (float ry in new[] { 0.32f, 1.1f, wallTop - 0.45f })
                    k.Torus(pm * Matrix4x4.Translate(new Vector3(0, ry, 0)), 0.155f, 0.022f, gold, 16, 6);
            }

            // Garland swags across the door lintel.
            for (int s = 0; s < 2; s++)
            {
                float x0 = s == 0 ? -DoorHalfW : 0f, x1 = s == 0 ? 0f : DoorHalfW;
                int beads = 22;
                for (int b = 0; b <= beads; b++)
                {
                    float t = (float)b / beads;
                    float x = Mathf.Lerp(x0, x1, t);
                    float sag = Mathf.Sin(t * Mathf.PI) * 0.28f;
                    Color c = (b % 4 == 0) ? Jasmine : (b % 2 == 0 ? MarigoldDeep : Marigold);
                    k.Sphere(Matrix4x4.Translate(new Vector3(x, py + DoorH - 0.02f - sag, DoorZ - 0.11f)), 0.035f, MeshKit.Matte(c), 4, 6);
                }
            }

            // Peetham: stone tiers, gold band, lotus.
            float pz = PeethamZ;
            k.Box(new Vector3(0, py + 0.08f, pz), new Vector3(1.15f, 0.16f, 0.95f), stone);
            k.Box(new Vector3(0, py + 0.165f, pz), new Vector3(1.17f, 0.03f, 0.97f), gold);
            k.Box(new Vector3(0, py + 0.25f, pz), new Vector3(0.92f, 0.14f, 0.76f), stoneDark);
            k.Lathe(Matrix4x4.Translate(new Vector3(0, py + 0.32f, pz)),
                new[] { new Vector2(0, 0), new Vector2(0.36f, 0), new Vector2(0.44f, 0.05f), new Vector2(0.46f, 0.08f), new Vector2(0, 0.08f) }, gold);
            k.Petals(Matrix4x4.Translate(new Vector3(0, py + 0.33f, pz)), 16, 0.3f, 0.2f, 0.12f, 18f, MeshKit.Gold(MeshKit.Hex("#D9B24C")));

            // Prabhavali: dark disc backdrop, gold arch with flame tips, posts.
            float ay = rig.IdolBaseY + 0.62f, az = pz + 0.36f;
            k.Cylinder(Matrix4x4.TRS(new Vector3(0, ay, az + 0.03f), Quaternion.Euler(-90, 0, 0), Vector3.one), 0.7f, 0.7f, 0.02f, MeshKit.Matte(MeshKit.Hex("#24090F")));
            var arch = Matrix4x4.TRS(new Vector3(0, ay, az), Quaternion.Euler(-90, 0, 0), Vector3.one) * Matrix4x4.Rotate(Quaternion.Euler(0, -20, 0));
            k.Torus(arch, 0.74f, 0.04f, gold, 0, 0, 220f);
            for (int f = 0; f <= 12; f++)
            {
                float a = Mathf.Deg2Rad * (-20f + 220f * f / 12f);
                Vector3 p = new Vector3(Mathf.Cos(a) * 0.8f, ay + Mathf.Sin(a) * 0.8f, az);
                var q = Quaternion.FromToRotation(Vector3.up, new Vector3(Mathf.Cos(a), Mathf.Sin(a), 0));
                k.Lathe(Matrix4x4.TRS(p, q, Vector3.one), new[] { new Vector2(0.035f, 0), new Vector2(0.02f, 0.06f), new Vector2(0, 0.11f) }, gold, 6);
            }
            foreach (float sx in new[] { -0.74f, 0.74f })
                k.Limb(new Vector3(sx, py + 0.33f, az), new Vector3(sx * 0.99f, ay - 0.26f, az), 0.035f, 0.035f, gold);

            // Kuthuvilakku: tall brass standing lamps either side.
            foreach (float sx in new[] { -0.92f, 0.92f })
            {
                Vector3 b = new Vector3(sx, py, 1.0f);
                k.Lathe(Matrix4x4.Translate(b), new[] {
                    new Vector2(0, 0), new Vector2(0.17f, 0), new Vector2(0.18f, 0.03f), new Vector2(0.1f, 0.07f),
                    new Vector2(0.035f, 0.12f), new Vector2(0.03f, 0.3f), new Vector2(0.06f, 0.33f), new Vector2(0.03f, 0.36f),
                    new Vector2(0.028f, 0.62f), new Vector2(0.055f, 0.65f), new Vector2(0.028f, 0.68f), new Vector2(0.03f, 0.86f),
                    new Vector2(0.14f, 0.9f), new Vector2(0.15f, 0.93f), new Vector2(0.03f, 0.93f), new Vector2(0.02f, 1.02f),
                    new Vector2(0.045f, 1.06f), new Vector2(0, 1.12f) }, brass);
                Vector3 flame = b + new Vector3(0, 0.935f, 0);
                if (sx < 0) rig.LeftLampFlame = flame; else rig.RightLampFlame = flame;
            }

            // Brass plates heaped with flowers.
            foreach (float sx in new[] { -0.52f, 0.52f })
            {
                Vector3 c = new Vector3(sx, py, 0.72f);
                Plate(k, c, 0.17f, brass);
                var rnd = new System.Random(sx < 0 ? 3 : 11);
                for (int f = 0; f < 26; f++)
                {
                    float ang = (float)rnd.NextDouble() * Mathf.PI * 2f;
                    float rad = Mathf.Sqrt((float)rnd.NextDouble()) * 0.12f;
                    float h = 0.025f + (0.12f - rad) * 0.35f;
                    Color fc = f % 5 == 0 ? Rose : (f % 3 == 0 ? Jasmine : (f % 2 == 0 ? Marigold : MarigoldDeep));
                    k.Sphere(Matrix4x4.TRS(c + new Vector3(Mathf.Cos(ang) * rad, h, Mathf.Sin(ang) * rad), Quaternion.identity, new Vector3(1, 0.6f, 1)), 0.03f, MeshKit.Matte(fc), 4, 6);
                }
            }

            // Stands for the ritual items (deepam centre, coconut stone, shankh stand).
            Plate(k, new Vector3(0, py, 0.48f), 0.13f, brass);
            k.Box(new Vector3(0.62f, py + 0.03f, 0.45f), new Vector3(0.2f, 0.06f, 0.2f), stoneDark);
            k.Cylinder(Matrix4x4.Translate(new Vector3(-0.62f, py, 0.45f)), 0.07f, 0.05f, 0.05f, brass, 10);

            // Bell bracket hanging from the ceiling.
            k.Box(new Vector3(0.72f, py + DoorH - 0.06f, 0.45f), new Vector3(0.04f, 0.04f, 0.3f), brass);
        }

        static void Frame(MeshKit k, Vector3 c, float w, float h, float t, Color col)
        {
            k.Box(new Vector3(c.x, c.y + h / 2f, c.z), new Vector3(w, t, t), col);
            k.Box(new Vector3(c.x, c.y - h / 2f, c.z), new Vector3(w, t, t), col);
            k.Box(new Vector3(c.x - w / 2f, c.y, c.z), new Vector3(t, h, t), col);
            k.Box(new Vector3(c.x + w / 2f, c.y, c.z), new Vector3(t, h, t), col);
        }

        static void Plate(MeshKit k, Vector3 c, float r, Color brass)
        {
            k.Lathe(Matrix4x4.Translate(c), new[] { new Vector2(0, 0.004f), new Vector2(r * 0.8f, 0.004f), new Vector2(r, 0.02f), new Vector2(r * 1.04f, 0.026f), new Vector2(r * 0.96f, 0.022f), new Vector2(0, 0.01f) }, brass);
        }

        static void Kalasham(MeshKit k, Vector3 b, float h, Color gold)
        {
            k.Lathe(Matrix4x4.Translate(b), new[] {
                new Vector2(0, 0), new Vector2(0.08f * h * 4, 0), new Vector2(0.12f * h * 4, 0.12f * h), new Vector2(0.1f * h * 4, 0.3f * h),
                new Vector2(0.04f * h * 4, 0.42f * h), new Vector2(0.07f * h * 4, 0.55f * h), new Vector2(0.05f * h * 4, 0.7f * h),
                new Vector2(0.02f * h * 4, 0.85f * h), new Vector2(0, h) }, gold);
        }

        // ------------------------------------------------------------- bake
        static void BakeTemple(MeshKit k, SanctumRig rig)
        {
            float py = rig.PlatformY;
            Vector3 focus = new Vector3(0, py + 0.7f, 1.2f);
            Vector3 l = rig.LeftLampFlame, r = rig.RightLampFlame;
            Color warm = new Color(1f, 0.62f, 0.3f);
            k.Bake((p, n, c) =>
            {
                float hemi = 0.78f + 0.22f * n.y;
                float ground = (p.z > -0.05f && Mathf.Abs(p.x) < 1.75f) ? py : Mathf.Clamp(((p.z + rig.Dressing.Steps * StepDepth) / StepDepth) * rig.Dressing.StepRise, 0, py);
                float ao = Mathf.Lerp(0.62f, 1f, Mathf.Clamp01((p.y - ground) / 0.45f));
                bool inside = p.z > DoorZ + 0.05f && Mathf.Abs(p.x) < PlatformHalfW - 0.05f && p.y > py - 0.01f && p.y < py + WallH;
                float interior = inside ? Mathf.Lerp(1f, 0.78f, Mathf.Clamp01((p.y - py) / WallH)) : 0.92f;
                float dist = Vector3.Distance(p, focus);
                float vignette = Mathf.Lerp(1f, 0.5f, Mathf.Clamp01((dist - 1.6f) / 4.5f));
                float bl = 0.28f / (1f + (p - l).sqrMagnitude * 4f) + 0.28f / (1f + (p - r).sqrMagnitude * 4f);
                Color outc = c * (hemi * ao * interior * vignette) + warm * bl * c.grayscale;
                outc.r = Mathf.Min(outc.r, 1f); outc.g = Mathf.Min(outc.g, 1f); outc.b = Mathf.Min(outc.b, 1f);
                return outc;
            });
        }

        // -------------------------------------------------------------- idol
        static void BuildIdol(SanctumRig rig, SanctumDressing d, int detail)
        {
            var k = new MeshKit { Detail = Mathf.Max(10, detail) };
            float y0 = rig.IdolBaseY;
            float z = PeethamZ + 0.02f;
            Color skinBase = Color.Lerp(d.Skin, d.Primary, d.FullyBuilt ? 0.12f : 0.15f);
            // Dark stone / panchaloha deities are polished (oil-anointed), so
            // the key light and lamps model the form instead of a silhouette.
            bool darkIdol = skinBase.grayscale < 0.3f;
            Color skin = darkIdol ? MeshKit.Polished(skinBase, 0.32f) : MeshKit.Matte(skinBase);
            Color gold = d.Gold;
            Color cloth = MeshKit.Fabric(d.Cloth);

            Vector3 hip = new Vector3(0, y0 + 0.12f, z + 0.02f);
            Vector3 chest = new Vector3(0, y0 + 0.5f, z);
            Vector3 neck = new Vector3(0, y0 + 0.66f, z);
            Vector3 head = new Vector3(0, y0 + 0.78f, z - 0.01f);

            if (d.Idol == IdolStyle.Lingam)
            {
                IdolDressings.Lingam(k, d, y0, z, gold);
            }
            else
            {
            // Torso and waist cloth.
            k.Limb(hip, chest, 0.17f, 0.2f, skin, false);
            k.Sphere(Matrix4x4.TRS(chest, Quaternion.identity, new Vector3(1.05f, 0.85f, 0.75f)), 0.2f, skin);
            k.Limb(chest, neck, 0.13f, 0.07f, skin, false);
            k.Lathe(Matrix4x4.Translate(hip + new Vector3(0, -0.1f, 0)), new[] { new Vector2(0.24f, 0), new Vector2(0.22f, 0.12f), new Vector2(0.18f, 0.2f) }, cloth);

            // Head, crown (kireetam), earrings, tilak.
            k.Sphere(Matrix4x4.TRS(head, Quaternion.identity, new Vector3(0.92f, 1.08f, 0.95f)), 0.115f, skin);
            var crown = new[] {
                new Vector2(0.1f, 0), new Vector2(0.115f, 0.02f), new Vector2(0.1f, 0.05f), new Vector2(0.085f, 0.1f),
                new Vector2(0.095f, 0.12f), new Vector2(0.06f, 0.18f), new Vector2(0.065f, 0.2f), new Vector2(0.03f, 0.27f), new Vector2(0, 0.31f) };
            if (d.Crown == Headwear.Kireetam)
                k.Lathe(Matrix4x4.Translate(head + new Vector3(0, 0.07f, 0)), crown, gold);
            else if (d.Crown == Headwear.TallKireetam)
                k.Lathe(Matrix4x4.TRS(head + new Vector3(0, 0.07f, 0), Quaternion.identity, new Vector3(1.1f, 1.7f, 1.1f)), crown, gold);
            foreach (float sx in new[] { -0.105f, 0.105f })
                k.Torus(Matrix4x4.TRS(head + new Vector3(sx, -0.05f, 0), Quaternion.Euler(0, 0, 90), Vector3.one), 0.025f, 0.008f, gold, 10, 4);
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, 0.058f, -0.109f), Quaternion.identity, new Vector3(1, 1.4f, 0.4f)), 0.0075f, MeshKit.Matte(MeshKit.Hex("#D8322A")), 4, 6);
            // Face. Jaw and cheeks shape the head; large almond eyes (silver-
            // white, as on temple idols) with dark irises; brow ridge, nose,
            // lips; sandal-paste namam above the kumkum dot.
            Color eyeWhite = MeshKit.Polished(MeshKit.Hex("#F1EADB"), 0.5f);
            Color iris = MeshKit.Matte(MeshKit.Hex("#140C08"));
            Color lip = MeshKit.Matte(MeshKit.Hex("#8E3A2E"));
            Color sandal = MeshKit.Matte(MeshKit.Hex("#F2E3BF"));
            Color skinShade = darkIdol ? MeshKit.Polished(skinBase * 0.8f, 0.25f) : MeshKit.Matte(skinBase * 0.85f);
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, -0.06f, -0.035f), Quaternion.identity, new Vector3(1.05f, 0.7f, 1.0f)), 0.075f, skin, 8, 10);
            foreach (float sx in new[] { -1f, 1f })
            {
                k.Sphere(Matrix4x4.TRS(head + new Vector3(sx * 0.055f, -0.025f, -0.082f), Quaternion.identity, new Vector3(1f, 0.8f, 0.7f)), 0.035f, skin, 6, 8);
                k.Sphere(Matrix4x4.TRS(head + new Vector3(sx * 0.04f, 0.008f, -0.104f), Quaternion.Euler(0, 0, sx * -8f), new Vector3(2.3f, 0.95f, 0.45f)), 0.0125f, eyeWhite, 6, 8);
                k.Sphere(Matrix4x4.TRS(head + new Vector3(sx * 0.038f, 0.007f, -0.1095f), Quaternion.identity, new Vector3(1f, 1f, 0.4f)), 0.0085f, iris, 4, 6);
                k.Limb(head + new Vector3(sx * 0.014f, 0.03f, -0.106f), head + new Vector3(sx * 0.068f, 0.026f, -0.09f), 0.0055f, 0.004f, skinShade, false);
                k.Sphere(Matrix4x4.TRS(head + new Vector3(sx * 0.11f, -0.005f, -0.01f), Quaternion.identity, new Vector3(0.35f, 1f, 0.7f)), 0.03f, skin, 4, 6);
            }
            k.Limb(head + new Vector3(0, 0.02f, -0.108f), head + new Vector3(0, -0.022f, -0.121f), 0.009f, 0.014f, skin, false);
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, -0.026f, -0.118f), Quaternion.identity, new Vector3(1.5f, 0.8f, 0.9f)), 0.011f, skin, 4, 6);
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, -0.052f, -0.104f), Quaternion.identity, new Vector3(2.4f, 0.65f, 0.7f)), 0.012f, lip, 4, 6);
            // Forehead: sandal-paste (chandanam) band with the kumkum dot,
            // as on the hero plate - the one mark used for this deity.
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, 0.058f, -0.098f), Quaternion.Euler(-12, 0, 0), new Vector3(3.6f, 0.9f, 0.5f)), 0.016f, sandal, 4, 8);

            // Ornaments: necklaces, kavacham band, armlets.
            k.Torus(Matrix4x4.TRS(neck + new Vector3(0, -0.05f, -0.01f), Quaternion.Euler(-12, 0, 0), new Vector3(1, 1, 0.8f)), 0.12f, 0.016f, gold, 0, 5);
            k.Torus(Matrix4x4.TRS(neck + new Vector3(0, -0.14f, -0.03f), Quaternion.Euler(-25, 0, 0), new Vector3(1.05f, 1, 0.75f)), 0.15f, 0.014f, gold, 0, 5);
            k.Torus(Matrix4x4.TRS(chest + new Vector3(0, -0.1f, 0), Quaternion.identity, new Vector3(1, 1, 0.8f)), 0.19f, 0.022f, gold, 0, 5);

            if (d.Idol == IdolStyle.AyyappaYogapatta)
            {
                // Utkutikasana: knees raised, feet together on the peetham.
                Vector3 kneeL = new Vector3(-0.2f, y0 + 0.36f, z - 0.22f), kneeR = new Vector3(0.2f, y0 + 0.36f, z - 0.22f);
                Vector3 footL = new Vector3(-0.1f, y0 + 0.04f, z - 0.3f), footR = new Vector3(0.1f, y0 + 0.04f, z - 0.3f);
                k.Limb(hip + new Vector3(-0.12f, 0, 0), kneeL, 0.1f, 0.075f, skin);
                k.Limb(hip + new Vector3(0.12f, 0, 0), kneeR, 0.1f, 0.075f, skin);
                k.Limb(kneeL, footL, 0.07f, 0.045f, skin);
                k.Limb(kneeR, footR, 0.07f, 0.045f, skin);
                k.Sphere(Matrix4x4.TRS(footL + new Vector3(0, -0.01f, -0.05f), Quaternion.identity, new Vector3(0.8f, 0.45f, 1.6f)), 0.05f, skin);
                k.Sphere(Matrix4x4.TRS(footR + new Vector3(0, -0.01f, -0.05f), Quaternion.identity, new Vector3(0.8f, 0.45f, 1.6f)), 0.05f, skin);
                // Yogapatta band around the knees and back.
                k.Torus(Matrix4x4.TRS(new Vector3(0, y0 + 0.3f, z - 0.06f), Quaternion.Euler(-20, 0, 0), new Vector3(1.25f, 1, 1.05f)), 0.2f, 0.022f, gold, 0, 5);
                // Right hand: chin mudra before the chest, elbow on the knee.
                Vector3 shR = new Vector3(0.22f, y0 + 0.57f, z), elR = kneeR + new Vector3(0.03f, 0.07f, 0.02f), hR = new Vector3(0.1f, y0 + 0.55f, z - 0.2f);
                k.Limb(shR, elR, 0.065f, 0.05f, skin);
                k.Limb(elR, hR, 0.05f, 0.04f, skin);
                k.Sphere(Matrix4x4.TRS(hR, Quaternion.identity, new Vector3(0.9f, 1.1f, 0.6f)), 0.045f, skin);
                k.Torus(Matrix4x4.TRS(hR + new Vector3(-0.015f, 0.01f, -0.025f), Quaternion.Euler(0, 90, 0), Vector3.one), 0.018f, 0.007f, skin, 10, 4); // the circle of the mudra
                // Left hand resting on the left knee.
                Vector3 shL = new Vector3(-0.22f, y0 + 0.57f, z), elL = new Vector3(-0.27f, y0 + 0.38f, z - 0.05f), hL = kneeL + new Vector3(0, 0.05f, -0.06f);
                k.Limb(shL, elL, 0.065f, 0.05f, skin);
                k.Limb(elL, hL, 0.05f, 0.04f, skin);
                k.Sphere(Matrix4x4.TRS(hL, Quaternion.identity, new Vector3(1.1f, 0.7f, 1.2f)), 0.045f, skin);
                foreach (var a in new[] { shR + (elR - shR) * 0.35f, shL + (elL - shL) * 0.35f })
                    k.Sphere(Matrix4x4.TRS(a, Quaternion.identity, new Vector3(1.2f, 0.5f, 1.2f)), 0.06f, gold, 4, 8);
            }
            else
            {
                // Padmasana: crossed legs, hands in the lap (abhaya/varada
                // come with each god's own dressing in Phase B).
                k.Sphere(Matrix4x4.TRS(new Vector3(0, y0 + 0.07f, z - 0.08f), Quaternion.identity, new Vector3(2.5f, 0.6f, 1.3f)), 0.15f, skin);
                foreach (float sx in new[] { -1f, 1f })
                {
                    Vector3 sh = new Vector3(0.22f * sx, y0 + 0.57f, z), el = new Vector3(0.27f * sx, y0 + 0.33f, z - 0.05f), h = new Vector3(0.07f * sx, y0 + 0.2f, z - 0.18f);
                    k.Limb(sh, el, 0.065f, 0.05f, skin);
                    k.Limb(el, h, 0.05f, 0.04f, skin);
                    k.Sphere(Matrix4x4.TRS(h, Quaternion.identity, new Vector3(1.1f, 0.6f, 1.2f)), 0.045f, skin);
                }
            }

            if (d.FullyBuilt)
            {
                // Ayyappa's gold kavacham (chest armour) with an embossed rim,
                // shoulder plates, and a second long garland to the knees -
                // how the deity is seen at darshan.
                k.Sphere(Matrix4x4.TRS(chest + new Vector3(0, 0.01f, -0.035f), Quaternion.identity, new Vector3(1.04f, 0.88f, 0.7f)), 0.205f, gold, 10, 14);
                k.Torus(Matrix4x4.TRS(chest + new Vector3(0, 0.1f, -0.085f), Quaternion.Euler(-35, 0, 0), new Vector3(1.05f, 1, 0.7f)), 0.15f, 0.012f, gold, 0, 5);
                foreach (float sx in new[] { -1f, 1f })
                    k.Sphere(Matrix4x4.TRS(new Vector3(0.2f * sx, y0 + 0.585f, z - 0.01f), Quaternion.identity, new Vector3(1.1f, 0.7f, 1.1f)), 0.07f, gold, 6, 8);
                int longBeads = 44;
                for (int b = 0; b < longBeads; b++)
                {
                    float t = (float)b / longBeads * Mathf.PI * 2f;
                    Vector3 p = neck + new Vector3(Mathf.Sin(t) * 0.24f, -0.08f - (1f - Mathf.Cos(t)) * 0.2f, -Mathf.Cos(t) * 0.12f - 0.1f);
                    Color c = b % 4 == 0 ? Rose : (b % 2 == 0 ? Jasmine : Marigold);
                    k.Sphere(Matrix4x4.Translate(p), 0.026f, MeshKit.Matte(c), 4, 6);
                }
            }

            // Flower garland around the neck down to the chest.
            int beads = 30;
            for (int b = 0; b < beads; b++)
            {
                float t = (float)b / beads * Mathf.PI * 2f;
                Vector3 p = neck + new Vector3(Mathf.Sin(t) * 0.17f, -0.06f - (1f - Mathf.Cos(t)) * 0.13f, -Mathf.Cos(t) * 0.1f - 0.04f);
                Color c = b % 3 == 0 ? Jasmine : (b % 2 == 0 ? MarigoldDeep : Marigold);
                k.Sphere(Matrix4x4.Translate(p), 0.028f, MeshKit.Matte(c), 4, 6);
            }

            // God-specific attributes (re-dress): trunk, mace, vel, namam ...
            IdolDressings.Add(k, d, y0, z, hip, chest, neck, head, skin, gold);
            }

            k.Bake((p, n, c) => c * (0.85f + 0.15f * n.y));
            var idol = MeshKit.Spawn("Idol", rig.Root, k.ToMesh("KalpamIdol"), rig.IdolMat);
            rig.Idol = idol.transform;
            rig.IdolCenter = new Vector3(0, y0 + 0.5f, z - 0.05f);
            rig.IdolFeet = new Vector3(0, y0, z - 0.38f);

            // Vastram (hidden until offered) and yagnopavitam (sacred thread).
            var vk = new MeshKit { Detail = detail };
            vk.Lathe(Matrix4x4.Translate(hip + new Vector3(0, 0.02f, 0)), new[] { new Vector2(0.27f, 0), new Vector2(0.25f, 0.1f), new Vector2(0.21f, 0.2f) },
                MeshKit.Matte(MeshKit.Hex("#E0A43A")), 0, 360f);
            vk.Bake((p, n, c) => c * (0.85f + 0.15f * n.y));
            var vas = MeshKit.Spawn("Vastram", rig.Root, vk.ToMesh("Vastram"), rig.IdolMat);
            vas.transform.localScale = Vector3.zero;
            rig.Vastram = vas.transform;

            var yk = new MeshKit { Detail = detail };
            yk.Torus(Matrix4x4.TRS(chest + new Vector3(0, 0.02f, -0.02f), Quaternion.Euler(-10, 0, 38), new Vector3(1, 1.25f, 0.8f)), 0.21f, 0.006f, MeshKit.Matte(Jasmine), 0, 4);
            var yag = MeshKit.Spawn("Yagnopavitam", rig.Root, yk.ToMesh("Yagnopavitam"), rig.IdolMat);
            yag.SetActive(false);
            rig.Yagnopavitam = yag.transform;
        }

        // ------------------------------------------------------- ritual items
        internal static void BuildRitualItems(SanctumRig rig, SanctumDressing d, int detail)
        {
            float py = rig.PlatformY;
            Color brass = d.Brass, gold = d.Gold;

            // Devotee's deepam on the centre plate (flame hidden until lit).
            var dk = new MeshKit { Detail = detail };
            dk.Lathe(Matrix4x4.identity, new[] {
                new Vector2(0, 0), new Vector2(0.06f, 0), new Vector2(0.03f, 0.03f), new Vector2(0.018f, 0.1f),
                new Vector2(0.04f, 0.12f), new Vector2(0.075f, 0.15f), new Vector2(0.07f, 0.165f), new Vector2(0, 0.155f) }, brass);
            var deepam = MeshKit.Spawn("Deepam", rig.Root, dk.ToMesh("Deepam"), rig.BakedMat, new Vector3(0, py + 0.01f, 0.48f));
            rig.DeepamFlame = deepam.transform.position + new Vector3(0, 0.165f, 0);
            var fk = new MeshKit();
            fk.FlameCross(Vector3.zero, 0.06f, 0.13f, Color.white);
            fk.Quad(Matrix4x4.TRS(new Vector3(0, -0.06f, 0), Quaternion.identity, Vector3.one), 0.45f, 0.45f, new Color(1f, 0.55f, 0.2f, 0.35f));
            var flame = MeshKit.Spawn("DeepamFlame", rig.Root, fk.ToMesh("DeepamFlame"), rig.GlowFlameMat, rig.DeepamFlame);
            flame.AddComponent<FlameFlicker>();
            var dh = new MeshKit();
            dh.Quad(Matrix4x4.TRS(new Vector3(0, -0.36f, -0.02f), Quaternion.identity, Vector3.one), 0.9f, 0.8f, new Color(1f, 0.6f, 0.24f, 0.7f));
            MeshKit.Spawn("DeepamHalo", flame.transform, dh.ToMesh("DeepamHalo"), rig.GlowDiscMat);
            flame.SetActive(false);
            rig.DeepamFlameObj = flame.transform;

            // Bell.
            var bellPivot = new GameObject("BellPivot").transform;
            bellPivot.SetParent(rig.Root, false);
            bellPivot.localPosition = new Vector3(0.72f, py + DoorH - 0.08f, 0.38f);
            var bk = new MeshKit { Detail = detail };
            for (int c = 0; c < 6; c++)
                bk.Torus(Matrix4x4.TRS(new Vector3(0, -0.03f - c * 0.045f, 0), Quaternion.Euler(0, c * 90, 90), Vector3.one), 0.018f, 0.005f, brass, 8, 4);
            bk.Lathe(Matrix4x4.Translate(new Vector3(0, -0.5f, 0)), new[] {
                new Vector2(0, 0.24f), new Vector2(0.03f, 0.235f), new Vector2(0.045f, 0.2f), new Vector2(0.05f, 0.12f),
                new Vector2(0.065f, 0.05f), new Vector2(0.095f, 0.01f), new Vector2(0.1f, 0), new Vector2(0.085f, 0.004f), new Vector2(0.06f, 0.04f), new Vector2(0, 0.06f) }, gold);
            bk.Sphere(Matrix4x4.Translate(new Vector3(0, -0.5f, 0)), 0.022f, brass, 4, 6);
            MeshKit.Spawn("Bell", bellPivot, bk.ToMesh("Bell"), rig.BakedMat);
            rig.BellPivot = bellPivot;

            // Coconut on its stone.
            var home = new GameObject("CoconutHome").transform;
            home.SetParent(rig.Root, false);
            home.localPosition = new Vector3(0.62f, py + 0.06f + 0.07f, 0.45f);
            rig.CoconutHome = home;
            var ck = new MeshKit { Detail = detail };
            ck.Sphere(Matrix4x4.Scale(new Vector3(1, 0.9f, 1)), 0.075f, MeshKit.Matte(MeshKit.Hex("#6B4A2B")));
            ck.Sphere(Matrix4x4.Translate(new Vector3(0, 0.065f, 0)), 0.018f, MeshKit.Matte(MeshKit.Hex("#8B6A3E")), 4, 6);
            var coco = MeshKit.Spawn("Coconut", rig.Root, ck.ToMesh("Coconut"), rig.BakedMat, home.localPosition);
            rig.Coconut = coco.transform;

            // Shankh (conch) on its stand.
            var sk = new MeshKit { Detail = detail };
            sk.Lathe(Matrix4x4.TRS(Vector3.zero, Quaternion.Euler(0, 0, 90), Vector3.one), new[] {
                new Vector2(0, -0.11f), new Vector2(0.02f, -0.1f), new Vector2(0.045f, -0.06f), new Vector2(0.06f, -0.01f),
                new Vector2(0.055f, 0.04f), new Vector2(0.035f, 0.08f), new Vector2(0.015f, 0.1f), new Vector2(0, 0.11f) }, MeshKit.Matte(Jasmine));
            sk.Torus(Matrix4x4.TRS(new Vector3(0.0f, 0, 0), Quaternion.Euler(0, 0, 90), Vector3.one), 0.058f, 0.008f, gold, 12, 4);
            sk.Torus(Matrix4x4.TRS(new Vector3(0.06f, 0, 0), Quaternion.Euler(0, 0, 90), Vector3.one), 0.034f, 0.006f, gold, 12, 4);
            var shankh = MeshKit.Spawn("Shankh", rig.Root, sk.ToMesh("Shankh"), rig.BakedMat, new Vector3(-0.62f, py + 0.11f, 0.45f));
            shankh.transform.localRotation = Quaternion.Euler(0, 25, 8);
            rig.Shankh = shankh.transform;

            // Kindi (spouted abhishekam vessel) on the platform beside the peetham.
            var kk = new MeshKit { Detail = detail };
            kk.Lathe(Matrix4x4.identity, new[] {
                new Vector2(0, 0), new Vector2(0.05f, 0), new Vector2(0.075f, 0.04f), new Vector2(0.08f, 0.09f),
                new Vector2(0.05f, 0.14f), new Vector2(0.03f, 0.17f), new Vector2(0.04f, 0.2f), new Vector2(0, 0.2f) }, brass);
            kk.Limb(new Vector3(0, 0.08f, -0.06f), new Vector3(0, 0.15f, -0.16f), 0.018f, 0.01f, brass, false);
            var kindi = MeshKit.Spawn("Kindi", rig.Root, kk.ToMesh("Kindi"), rig.BakedMat, new Vector3(-0.5f, py, 1.05f));
            rig.Kindi = kindi.transform;

            // Aarti plate with camphor (hidden until aarti/dhoopam).
            var ak = new MeshKit { Detail = detail };
            Plate(ak, Vector3.zero, 0.11f, brass);
            ak.Lathe(Matrix4x4.identity, new[] { new Vector2(0, 0.02f), new Vector2(0.03f, 0.02f), new Vector2(0.025f, 0.05f), new Vector2(0, 0.045f) }, brass, 10);
            ak.Limb(new Vector3(0.1f, 0.01f, 0), new Vector3(0.22f, -0.03f, 0), 0.012f, 0.01f, brass);
            var plate = MeshKit.Spawn("AartiPlate", rig.Root, ak.ToMesh("AartiPlate"), rig.BakedMat, new Vector3(0, rig.IdolCenter.y - 0.1f, 0.85f));
            plate.SetActive(false);
            rig.AartiPlate = plate.transform;
            var afk = new MeshKit();
            afk.FlameCross(Vector3.zero, 0.07f, 0.16f, Color.white);
            afk.Quad(Matrix4x4.TRS(new Vector3(0, -0.08f, 0), Quaternion.identity, Vector3.one), 0.5f, 0.5f, new Color(1f, 0.55f, 0.2f, 0.4f));
            var aflame = MeshKit.Spawn("AartiFlame", plate.transform, afk.ToMesh("AartiFlame"), rig.GlowFlameMat, new Vector3(0, 0.05f, 0));
            aflame.AddComponent<FlameFlicker>();
            rig.AartiFlame = aflame.transform;
            var smoke = new GameObject("DhoopSmoke").transform;
            smoke.SetParent(plate.transform, false);
            smoke.localPosition = new Vector3(0, 0.06f, 0);
            rig.DhoopSmokeAnchor = smoke;

            // Naivedyam / tambulam tray (hidden until offered).
            var tk = new MeshKit { Detail = detail };
            Plate(tk, Vector3.zero, 0.16f, brass);
            tk.Sphere(Matrix4x4.TRS(new Vector3(0, 0.03f, 0), Quaternion.identity, new Vector3(1, 0.55f, 1)), 0.08f, MeshKit.Matte(MeshKit.Hex("#F3EEDF")), 6, 10);
            tk.Limb(new Vector3(0.07f, 0.03f, 0.05f), new Vector3(0.12f, 0.05f, -0.03f), 0.018f, 0.014f, MeshKit.Matte(MeshKit.Hex("#E6C030")));
            tk.Sphere(Matrix4x4.Translate(new Vector3(-0.09f, 0.03f, 0.06f)), 0.025f, MeshKit.Matte(MeshKit.Hex("#E9B24A")), 4, 6);
            tk.Sphere(Matrix4x4.Translate(new Vector3(-0.1f, 0.03f, -0.05f)), 0.025f, MeshKit.Matte(MeshKit.Hex("#E9B24A")), 4, 6);
            tk.Sphere(Matrix4x4.TRS(new Vector3(0.02f, 0.025f, -0.1f), Quaternion.Euler(0, 30, 0), new Vector3(2.2f, 0.25f, 1.4f)), 0.03f, MeshKit.Matte(Leaf), 4, 6);
            var tray = MeshKit.Spawn("Tray", rig.Root, tk.ToMesh("Tray"), rig.BakedMat, new Vector3(0, py + 0.02f, 0.62f));
            tray.SetActive(false);
            rig.Tray = tray.transform;

            // Curtains at the door.
            var cur = new GameObject("Curtains");
            cur.transform.SetParent(rig.Root, false);
            cur.transform.localPosition = new Vector3(0, py, DoorZ - 0.1f);
            rig.Curtains = cur.AddComponent<Curtains>();
            rig.Curtains.Init(DoorHalfW, DoorH, SanctumMaterials.Baked("KalpamCurtain", true), d.Gold);
        }

        // --------------------------------------------------------- colliders
        static void BuildColliders(SanctumRig rig, SanctumDressing d)
        {
            var root = new GameObject("Colliders").transform;
            root.SetParent(rig.Root, false);
            void Box(Vector3 c, Vector3 s)
            {
                var go = new GameObject("c");
                go.transform.SetParent(root, false);
                go.transform.localPosition = c;
                var bc = go.AddComponent<BoxCollider>();
                bc.size = s;
                rig.Colliders.Add(bc);
            }
            float py = d.PlatformY;
            Box(new Vector3(0, -0.05f, 0.8f), new Vector3(10f, 0.1f, 13f));
            Box(new Vector3(0, py / 2f, PlatformCenterZ), new Vector3(PlatformHalfW * 2f, py, PlatformDepth));
            float zFront = -d.Steps * StepDepth;
            for (int i = 0; i < d.Steps; i++)
            {
                float top = (i + 1) * d.StepRise;
                Box(new Vector3(0, top / 2f, zFront + i * StepDepth + StepDepth / 2f), new Vector3(1.9f, top, StepDepth));
            }
            Box(new Vector3(0, py + 0.17f, PeethamZ), new Vector3(1.15f, 0.34f, 0.95f));
            Box(new Vector3(0, py + 0.36f, PeethamZ), new Vector3(0.9f, 0.04f, 0.8f));
            // idol: torso capsule + lap
            var idolC = new GameObject("idol");
            idolC.transform.SetParent(root, false);
            idolC.transform.localPosition = rig.IdolCenter + new Vector3(0, 0.05f, 0.05f);
            var cap = idolC.AddComponent<CapsuleCollider>();
            cap.radius = 0.22f;
            cap.height = 0.9f;
            rig.Colliders.Add(cap);
            Box(new Vector3(0, rig.IdolBaseY + 0.2f, PeethamZ - 0.15f), new Vector3(0.5f, 0.36f, 0.3f));
            // back wall so flowers do not fall out of the sanctum
            Box(new Vector3(0, py + 1.5f, PlatformCenterZ + PlatformDepth / 2f), new Vector3(PlatformHalfW * 2f, 3f, 0.1f));
            // plates
            Box(new Vector3(0, py + 0.02f, 0.48f), new Vector3(0.26f, 0.04f, 0.26f));
        }
    }
}
