using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Per-god re-dressing of the shared seated idol: the attributes that make
    /// each god recognisable at a glance (Ganapathy's trunk and ears,
    /// Hanuman's gada, Venkateswara's namam with shankh and chakra, Devi's four
    /// arms, Subrahmanya's vel, Surya's sun disc, Sai Baba's head cloth) and
    /// Shiva's lingam. Stylised primitives only; the commissioned idols in
    /// ASSETS_TODO replace these. Interactions never depend on the god.
    public static class IdolDressings
    {
        static readonly Color White = MeshKit.Matte(MeshKit.Hex("#F4EFE4"));
        static readonly Color Red = MeshKit.Matte(MeshKit.Hex("#D2302A"));
        static readonly Color LotusPink = MeshKit.Matte(MeshKit.Hex("#E58BA6"));
        static readonly Color Bilva = MeshKit.Matte(MeshKit.Hex("#4E7A2E"));
        static readonly Color Steel = MeshKit.Hex("#B9B4AA", 0.8f);

        /// Shivalingam on its yoni peetham, tripundra and a bilva garland.
        public static void Lingam(MeshKit k, SanctumDressing d, float y0, float z, Color gold)
        {
            Color stone = MeshKit.Matte(d.Skin);
            var c = new Vector3(0, y0, z - 0.06f);
            // Yoni peetham with its spout towards the north (devotee's left).
            k.Lathe(Matrix4x4.Translate(c), new[] {
                new Vector2(0, 0), new Vector2(0.3f, 0), new Vector2(0.32f, 0.05f), new Vector2(0.27f, 0.08f),
                new Vector2(0.29f, 0.13f), new Vector2(0.2f, 0.15f), new Vector2(0, 0.15f) }, stone);
            k.Box(Matrix4x4.TRS(c + new Vector3(-0.36f, 0.1f, 0), Quaternion.Euler(0, 0, -8), Vector3.one), Vector3.zero, new Vector3(0.22f, 0.05f, 0.1f), stone);
            // The lingam.
            k.Lathe(Matrix4x4.Translate(c + new Vector3(0, 0.15f, 0)), new[] {
                new Vector2(0.13f, 0), new Vector2(0.13f, 0.3f), new Vector2(0.12f, 0.38f), new Vector2(0.09f, 0.44f),
                new Vector2(0.05f, 0.47f), new Vector2(0, 0.48f) }, stone);
            // Tripundra (three ash lines) with a red dot.
            for (int i = 0; i < 3; i++)
                k.Torus(Matrix4x4.TRS(c + new Vector3(0, 0.42f + i * 0.035f, 0), Quaternion.identity, new Vector3(1, 0.25f, 1)), 0.124f, 0.008f, White, 0, 4, 120f);
            k.Sphere(Matrix4x4.Translate(c + new Vector3(0, 0.455f, -0.125f)), 0.014f, Red, 4, 6);
            // Gold band and a bilva garland round the base of the lingam.
            k.Torus(Matrix4x4.Translate(c + new Vector3(0, 0.18f, 0)), 0.135f, 0.012f, gold, 0, 4);
            for (int b = 0; b < 18; b++)
            {
                float t = b / 18f * Mathf.PI * 2f;
                var p = c + new Vector3(Mathf.Sin(t) * 0.15f, 0.25f, -Mathf.Cos(t) * 0.15f);
                k.Sphere(Matrix4x4.TRS(p, Quaternion.Euler(0, -t * Mathf.Rad2Deg, 30), new Vector3(1.4f, 0.4f, 0.8f)), 0.03f, Bilva, 3, 5);
            }
            // Naga hood rising behind.
            var hood = c + new Vector3(0, 0.5f, 0.12f);
            k.Limb(c + new Vector3(0, 0.15f, 0.14f), hood, 0.03f, 0.035f, MeshKit.Matte(MeshKit.Hex("#2E3A2A")));
            k.Sphere(Matrix4x4.TRS(hood + new Vector3(0, 0.06f, -0.02f), Quaternion.Euler(-15, 0, 0), new Vector3(1.6f, 1.3f, 0.35f)), 0.08f, MeshKit.Matte(MeshKit.Hex("#2E3A2A")));
        }

        /// Attributes added to the shared seated figure.
        public static void Add(MeshKit k, SanctumDressing d, float y0, float z, Vector3 hip, Vector3 chest, Vector3 neck, Vector3 head, Color skin, Color gold)
        {
            switch (d.God)
            {
                case "ganapathy": Ganapathy(k, z, head, chest, skin, gold); break;
                case "hanuman": Hanuman(k, y0, z, head, skin, gold); break;
                case "venkateswara": Venkateswara(k, y0, z, head, gold); break;
                case "lakshmi": FourArms(k, y0, z, skin, gold, LotusPink, LotusPink); LotusSeat(k, y0, z); break;
                case "durga": FourArms(k, y0, z, skin, gold, Steel, gold, trishul: true); break;
                case "subrahmanya": Vel(k, y0, z, gold); break;
                case "surya": SunDisc(k, head, gold); Lotus(k, new Vector3(-0.07f, y0 + 0.24f, z - 0.2f)); Lotus(k, new Vector3(0.07f, y0 + 0.24f, z - 0.2f)); break;
                case "sai_baba": SaiBaba(k, head, skin); break;
            }
        }

        static void Ganapathy(MeshKit k, float z, Vector3 head, Vector3 chest, Color skin, Color gold)
        {
            // Large head, fan ears, curled trunk, single tusk, round belly.
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, 0.0f, -0.02f), Quaternion.identity, new Vector3(1.05f, 1f, 1f)), 0.16f, skin);
            foreach (float sx in new[] { -1f, 1f })
                k.Sphere(Matrix4x4.TRS(head + new Vector3(0.17f * sx, -0.01f, 0.02f), Quaternion.Euler(0, 20 * sx, 0), new Vector3(0.9f, 1.15f, 0.18f)), 0.15f, skin);
            Vector3 a = head + new Vector3(0, -0.05f, -0.14f), b = head + new Vector3(0.02f, -0.18f, -0.17f), c = head + new Vector3(0.07f, -0.27f, -0.13f), e = head + new Vector3(0.11f, -0.26f, -0.08f);
            k.Limb(a, b, 0.05f, 0.038f, skin);
            k.Limb(b, c, 0.038f, 0.028f, skin);
            k.Limb(c, e, 0.028f, 0.02f, skin);
            k.Limb(head + new Vector3(-0.06f, -0.08f, -0.12f), head + new Vector3(-0.1f, -0.13f, -0.17f), 0.014f, 0.006f, White, false);
            k.Sphere(Matrix4x4.TRS(chest + new Vector3(0, -0.2f, -0.08f), Quaternion.identity, new Vector3(1.1f, 1f, 0.95f)), 0.2f, skin);
            // Modak in the hand.
            k.Sphere(Matrix4x4.TRS(new Vector3(-0.07f, head.y - 0.55f, z - 0.24f), Quaternion.identity, new Vector3(1, 1.2f, 1)), 0.035f, MeshKit.Matte(MeshKit.Hex("#F1E2BE")));
        }

        static void Hanuman(MeshKit k, float y0, float z, Vector3 head, Color skin, Color gold)
        {
            // Gada (mace) at his right side, tail curling over his head.
            Vector3 g0 = new Vector3(0.34f, y0 + 0.02f, z - 0.12f), g1 = new Vector3(0.34f, y0 + 0.5f, z - 0.1f);
            k.Limb(g0, g1, 0.016f, 0.016f, gold, false);
            k.Sphere(Matrix4x4.Translate(g1 + new Vector3(0, 0.08f, 0)), 0.085f, gold);
            k.Lathe(Matrix4x4.Translate(g1 + new Vector3(0, 0.15f, 0)), new[] { new Vector2(0.03f, 0), new Vector2(0.01f, 0.07f), new Vector2(0, 0.08f) }, gold);
            Vector3 prev = new Vector3(-0.15f, y0 + 0.1f, z + 0.12f);
            for (int i = 1; i <= 8; i++)
            {
                float t = i / 8f;
                var p = new Vector3(-0.3f + 0.3f * Mathf.Sin(t * Mathf.PI), y0 + 0.1f + t * 0.95f, z + 0.14f);
                k.Limb(prev, p, 0.03f, 0.026f, skin);
                prev = p;
            }
            // Muzzle.
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, -0.05f, -0.08f), Quaternion.identity, new Vector3(1.1f, 0.8f, 0.9f)), 0.07f, skin);
        }

        static void Venkateswara(MeshKit k, float y0, float z, Vector3 head, Color gold)
        {
            // Thiru namam: white U with the red line, covering the eyes as at Tirumala.
            var f = head + new Vector3(0, 0.0f, -0.11f);
            k.Limb(f + new Vector3(-0.035f, -0.02f, 0), f + new Vector3(-0.035f, 0.08f, 0.01f), 0.012f, 0.012f, White, false);
            k.Limb(f + new Vector3(0.035f, -0.02f, 0), f + new Vector3(0.035f, 0.08f, 0.01f), 0.012f, 0.012f, White, false);
            k.Torus(Matrix4x4.TRS(f + new Vector3(0, -0.02f, 0), Quaternion.Euler(90, 0, 0), new Vector3(1, 1, 0.6f)), 0.035f, 0.012f, White, 0, 4, 180f);
            k.Limb(f + new Vector3(0, -0.01f, -0.006f), f + new Vector3(0, 0.08f, 0.004f), 0.008f, 0.008f, Red, false);
            FourArms(k, y0, z, MeshKit.Matte(MeshKit.Hex("#1C1A22")), gold, White, gold, chakra: true);
        }

        /// Two raised rear arms holding emblems (shankh left / chakra or lotus right).
        static void FourArms(MeshKit k, float y0, float z, Color skin, Color gold, Color left, Color right, bool chakra = false, bool trishul = false)
        {
            foreach (float sx in new[] { -1f, 1f })
            {
                Vector3 sh = new Vector3(0.2f * sx, y0 + 0.58f, z + 0.04f), el = new Vector3(0.33f * sx, y0 + 0.62f, z + 0.02f), h = new Vector3(0.33f * sx, y0 + 0.82f, z);
                k.Limb(sh, el, 0.05f, 0.04f, skin);
                k.Limb(el, h, 0.04f, 0.033f, skin);
                k.Torus(Matrix4x4.TRS(el + (h - el) * 0.8f, Quaternion.identity, Vector3.one), 0.036f, 0.009f, gold, 10, 4);
                var top = h + new Vector3(0, 0.07f, 0);
                if (sx < 0)
                {
                    if (trishul) Trishul(k, h, right);
                    else if (left == White) k.Sphere(Matrix4x4.TRS(top, Quaternion.Euler(0, 0, 30), new Vector3(0.7f, 1.2f, 0.7f)), 0.05f, White);
                    else Lotus(k, top);
                }
                else
                {
                    if (chakra || trishul)
                    {
                        k.Torus(Matrix4x4.TRS(top + new Vector3(0, 0.02f, 0), Quaternion.Euler(90, 0, 0), Vector3.one), 0.065f, 0.012f, chakra ? gold : left, 0, 4);
                        for (int s = 0; s < 6; s++)
                        {
                            float a = s * Mathf.PI / 3f;
                            k.Limb(top + new Vector3(0, 0.02f, 0), top + new Vector3(Mathf.Cos(a) * 0.06f, 0.02f + Mathf.Sin(a) * 0.06f, 0), 0.006f, 0.006f, chakra ? gold : left, false);
                        }
                    }
                    else Lotus(k, top);
                }
            }
        }

        static void Trishul(MeshKit k, Vector3 hand, Color gold)
        {
            Vector3 b = hand + new Vector3(0, -0.5f, 0), t = hand + new Vector3(0, 0.3f, 0);
            k.Limb(b, t, 0.012f, 0.012f, gold, false);
            k.Lathe(Matrix4x4.Translate(t), new[] { new Vector2(0.022f, 0), new Vector2(0.008f, 0.11f), new Vector2(0, 0.12f) }, gold);
            foreach (float sx in new[] { -1f, 1f })
            {
                var p = t + new Vector3(0.06f * sx, -0.02f, 0);
                k.Limb(t + new Vector3(0, -0.04f, 0), p, 0.01f, 0.01f, gold, false);
                k.Lathe(Matrix4x4.Translate(p), new[] { new Vector2(0.016f, 0), new Vector2(0.005f, 0.08f), new Vector2(0, 0.09f) }, gold);
            }
        }

        static void Vel(MeshKit k, float y0, float z, Color gold)
        {
            Vector3 b = new Vector3(0.3f, y0 + 0.0f, z - 0.05f), t = new Vector3(0.3f, y0 + 1.05f, z - 0.05f);
            k.Limb(b, t, 0.012f, 0.012f, gold, false);
            k.Sphere(Matrix4x4.TRS(t + new Vector3(0, 0.1f, 0), Quaternion.identity, new Vector3(0.75f, 1.8f, 0.2f)), 0.06f, gold);
            // Peacock-feather fan behind the seat.
            for (int i = 0; i < 9; i++)
            {
                float a = Mathf.Lerp(-70f, 70f, i / 8f) * Mathf.Deg2Rad;
                var p = new Vector3(Mathf.Sin(a) * 0.42f, y0 + 0.2f + Mathf.Cos(a) * 0.42f, z + 0.18f);
                k.Sphere(Matrix4x4.TRS(p, Quaternion.Euler(0, 0, -a * Mathf.Rad2Deg), new Vector3(0.45f, 1f, 0.12f)), 0.09f, MeshKit.Matte(MeshKit.Hex("#1F6C6A")), 4, 6);
                k.Sphere(Matrix4x4.Translate(p + new Vector3(0, 0, -0.015f)), 0.025f, MeshKit.Matte(MeshKit.Hex("#1B2C7A")), 3, 5);
            }
        }

        static void SunDisc(MeshKit k, Vector3 head, Color gold)
        {
            var c = head + new Vector3(0, 0.02f, 0.12f);
            k.Cylinder(Matrix4x4.TRS(c, Quaternion.Euler(90, 0, 0), Vector3.one), 0.24f, 0.24f, 0.02f, MeshKit.Gold(MeshKit.Hex("#E9A52A")));
            for (int i = 0; i < 16; i++)
            {
                float a = i * Mathf.PI / 8f;
                k.Limb(c + new Vector3(Mathf.Cos(a) * 0.24f, Mathf.Sin(a) * 0.24f, 0), c + new Vector3(Mathf.Cos(a) * 0.34f, Mathf.Sin(a) * 0.34f, 0), 0.02f, 0.004f, gold, false);
            }
        }

        static void SaiBaba(MeshKit k, Vector3 head, Color skin)
        {
            // White head cloth tied at the left, kafni collar, short grey beard.
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, 0.05f, 0.01f), Quaternion.identity, new Vector3(1.05f, 0.75f, 1.05f)), 0.125f, White);
            k.Limb(head + new Vector3(-0.1f, 0.0f, 0.06f), head + new Vector3(-0.15f, -0.2f, 0.12f), 0.035f, 0.02f, White, false);
            k.Sphere(Matrix4x4.TRS(head + new Vector3(0, -0.08f, -0.05f), Quaternion.identity, new Vector3(1f, 0.7f, 0.8f)), 0.075f, MeshKit.Matte(MeshKit.Hex("#9C968E")));
        }

        static void LotusSeat(MeshKit k, float y0, float z)
        {
            k.Petals(Matrix4x4.Translate(new Vector3(0, y0 - 0.02f, z - 0.06f)), 12, 0.2f, 0.18f, 0.1f, 25f, LotusPink);
        }

        static void Lotus(MeshKit k, Vector3 at)
        {
            k.Petals(Matrix4x4.Translate(at), 8, 0.0f, 0.06f, 0.035f, 55f, LotusPink);
            k.Sphere(Matrix4x4.Translate(at + new Vector3(0, 0.01f, 0)), 0.014f, MeshKit.Matte(MeshKit.Hex("#E9B83A")), 3, 5);
        }
    }
}
