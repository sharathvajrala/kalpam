using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace Kalpam.Sanctum
{
    /// Procedural low-poly geometry. Everything in the sanctum is generated
    /// from these primitives at runtime: no model files, no textures, so no
    /// third-party art to license. Vertex colour carries albedo and baked
    /// light; vertex alpha carries gloss (0 stone, 1 gold).
    public class MeshKit
    {
        readonly List<Vector3> _v = new List<Vector3>();
        readonly List<Vector3> _n = new List<Vector3>();
        readonly List<Color> _c = new List<Color>();
        readonly List<Vector2> _uv = new List<Vector2>();
        readonly List<Vector2> _uv1 = new List<Vector2>();
        readonly List<int> _t = new List<int>();

        public int VertexCount => _v.Count;

        /// Smoothness of curved surfaces; set from the quality tier.
        public int Detail = 16;

        public static Color Gold(Color c) { c.a = 1f; return c; }
        public static Color Matte(Color c) { c.a = 0f; return c; }
        // Surface kinds the Kalpam/Baked shader reads from vertex alpha:
        // 0 matte, 0.2 stone grain, 0.4 woven cloth, 0.5..1 metal/polish
        // (gloss = (a - 0.5) * 2).
        public static Color Stone(Color c) { c.a = 0.2f; return c; }
        public static Color Fabric(Color c) { c.a = 0.4f; return c; }
        public static Color Polished(Color c, float gloss = 0.35f) { c.a = 0.5f + 0.5f * Mathf.Clamp01(gloss); return c; }

        int AddVertex(Vector3 p, Vector3 n, Color c, Vector2 uv, float order = 0f)
        {
            _v.Add(p);
            _n.Add(n);
            _c.Add(c);
            _uv.Add(uv);
            _uv1.Add(new Vector2(order, 0f));
            return _v.Count - 1;
        }

        void Tri(int a, int b, int c) { _t.Add(a); _t.Add(b); _t.Add(c); }

        // ------------------------------------------------------------- boxes
        public void Box(Matrix4x4 m, Vector3 center, Vector3 size, Color c)
        {
            Vector3 h = size * 0.5f;
            Vector3[] dirs = { Vector3.right, Vector3.left, Vector3.up, Vector3.down, Vector3.forward, Vector3.back };
            foreach (var d in dirs)
            {
                Vector3 u = Mathf.Abs(d.y) > 0.5f ? Vector3.right : Vector3.up;
                Vector3 w = Vector3.Cross(d, u);
                Vector3 fc = center + Vector3.Scale(d, h);
                Vector3 du = Vector3.Scale(u, h);
                Vector3 dw = Vector3.Scale(w, h);
                Vector3 n = m.MultiplyVector(d).normalized;
                int i0 = AddVertex(m.MultiplyPoint3x4(fc - du - dw), n, c, new Vector2(0, 0));
                int i1 = AddVertex(m.MultiplyPoint3x4(fc + du - dw), n, c, new Vector2(0, 1));
                int i2 = AddVertex(m.MultiplyPoint3x4(fc + du + dw), n, c, new Vector2(1, 1));
                int i3 = AddVertex(m.MultiplyPoint3x4(fc - du + dw), n, c, new Vector2(1, 0));
                Tri(i0, i1, i2);
                Tri(i0, i2, i3);
            }
        }

        public void Box(Vector3 center, Vector3 size, Color c) => Box(Matrix4x4.identity, center, size, c);

        // ------------------------------------------------------------- lathe
        /// Revolves a (radius, height) profile around the local Y axis.
        public void Lathe(Matrix4x4 m, Vector2[] profile, Color c, int segments = 0, float arcDeg = 360f, bool smooth = true)
        {
            int seg = segments > 0 ? segments : Detail;
            int rings = profile.Length;
            int start = _v.Count;
            for (int s = 0; s <= seg; s++)
            {
                float a = arcDeg * Mathf.Deg2Rad * s / seg;
                float ca = Mathf.Cos(a), sa = Mathf.Sin(a);
                for (int r = 0; r < rings; r++)
                {
                    Vector2 p = profile[r];
                    // profile tangent -> normal
                    Vector2 prev = profile[Mathf.Max(0, r - 1)];
                    Vector2 next = profile[Mathf.Min(rings - 1, r + 1)];
                    Vector2 tan = (next - prev);
                    if (tan.sqrMagnitude < 1e-8f) tan = Vector2.up;
                    Vector2 pn = new Vector2(tan.y, -tan.x).normalized; // outward in (r,y)
                    Vector3 pos = new Vector3(p.x * ca, p.y, p.x * sa);
                    Vector3 nrm = new Vector3(pn.x * ca, pn.y, pn.x * sa);
                    AddVertex(m.MultiplyPoint3x4(pos), m.MultiplyVector(nrm).normalized, c, new Vector2((float)s / seg, (float)r / (rings - 1)));
                }
            }
            for (int s = 0; s < seg; s++)
            {
                for (int r = 0; r < rings - 1; r++)
                {
                    int a = start + s * rings + r;
                    int b = start + (s + 1) * rings + r;
                    Tri(a, a + 1, b + 1);
                    Tri(a, b + 1, b);
                }
            }
        }

        public void Cylinder(Matrix4x4 m, float rBottom, float rTop, float height, Color c, int segments = 0, bool caps = true)
        {
            if (caps)
                Lathe(m, new[] { new Vector2(0, 0), new Vector2(rBottom, 0), new Vector2(rBottom, 0.0001f), new Vector2(rTop, height - 0.0001f), new Vector2(rTop, height), new Vector2(0, height) }, c, segments);
            else
                Lathe(m, new[] { new Vector2(rBottom, 0), new Vector2(rTop, height) }, c, segments);
        }

        public void Sphere(Matrix4x4 m, float radius, Color c, int lat = 0, int lon = 0)
        {
            int la = lat > 0 ? lat : Mathf.Max(4, Detail / 2);
            var prof = new Vector2[la + 1];
            for (int i = 0; i <= la; i++)
            {
                float t = Mathf.PI * i / la - Mathf.PI / 2f;
                prof[i] = new Vector2(Mathf.Cos(t) * radius, Mathf.Sin(t) * radius);
            }
            prof[0].x = 0;
            prof[la].x = 0;
            Lathe(m, prof, c, lon);
        }

        public void Torus(Matrix4x4 m, float major, float minor, Color c, int segMajor = 0, int segMinor = 0, float arcDeg = 360f)
        {
            int sm = segMinor > 0 ? segMinor : Mathf.Max(4, Detail / 2);
            var prof = new Vector2[sm + 1];
            for (int i = 0; i <= sm; i++)
            {
                float t = 2 * Mathf.PI * i / sm;
                prof[i] = new Vector2(major + Mathf.Cos(t) * minor, Mathf.Sin(t) * minor);
            }
            Lathe(m, prof, c, segMajor > 0 ? segMajor : Detail * 2, arcDeg);
        }

        /// Tapered round limb between two points (cylinder + sphere joints).
        public void Limb(Vector3 a, Vector3 b, float ra, float rb, Color c, bool joints = true)
        {
            Vector3 d = b - a;
            float len = d.magnitude;
            if (len < 1e-4f) return;
            var m = Matrix4x4.TRS(a, Quaternion.FromToRotation(Vector3.up, d / len), Vector3.one);
            Cylinder(m, ra, rb, len, c, 0, false);
            if (joints)
            {
                Sphere(Matrix4x4.Translate(a), ra, c);
                Sphere(Matrix4x4.Translate(b), rb, c);
            }
        }

        // -------------------------------------------------------------- flat
        public void Quad(Matrix4x4 m, float w, float h, Color c, float order = 0f, bool doubleSided = false)
        {
            Vector3 n = m.MultiplyVector(Vector3.back).normalized;
            int i0 = AddVertex(m.MultiplyPoint3x4(new Vector3(-w / 2, 0, 0)), n, c, new Vector2(0, 0), order);
            int i1 = AddVertex(m.MultiplyPoint3x4(new Vector3(-w / 2, h, 0)), n, c, new Vector2(0, 1), order);
            int i2 = AddVertex(m.MultiplyPoint3x4(new Vector3(w / 2, h, 0)), n, c, new Vector2(1, 1), order);
            int i3 = AddVertex(m.MultiplyPoint3x4(new Vector3(w / 2, 0, 0)), n, c, new Vector2(1, 0), order);
            Tri(i0, i1, i2);
            Tri(i0, i2, i3);
            if (doubleSided)
            {
                Tri(i0, i2, i1);
                Tri(i0, i3, i2);
            }
        }

        /// Two crossed quads: reads as a flame from any angle (pradakshina).
        public void FlameCross(Vector3 basePos, float w, float h, Color c, float order = 0f)
        {
            Quad(Matrix4x4.TRS(basePos, Quaternion.identity, Vector3.one), w, h, c, order);
            Quad(Matrix4x4.TRS(basePos, Quaternion.Euler(0, 90, 0), Vector3.one), w, h, c, order);
        }

        /// A ring of petals (lotus peetham, flower heads).
        public void Petals(Matrix4x4 m, int count, float radius, float length, float width, float tilt, Color c)
        {
            for (int i = 0; i < count; i++)
            {
                float a = 360f * i / count;
                var pm = m * Matrix4x4.TRS(Vector3.zero, Quaternion.Euler(0, a, 0), Vector3.one)
                           * Matrix4x4.TRS(new Vector3(0, 0, radius), Quaternion.Euler(-tilt, 0, 0), new Vector3(width, length * 0.35f, length));
                Sphere(pm * Matrix4x4.Translate(new Vector3(0, 0, 0.5f)), 0.5f, c, 4, 6);
            }
        }

        // -------------------------------------------------------------- bake
        public delegate Color BakeFn(Vector3 worldPos, Vector3 worldNormal, Color albedo);

        /// Burns static lighting into the vertex colours (keeps alpha = gloss).
        public void Bake(BakeFn fn)
        {
            for (int i = 0; i < _v.Count; i++)
            {
                Color src = _c[i];
                Color baked = fn(_v[i], _n[i], src);
                baked.a = src.a;
                _c[i] = baked;
            }
        }

        public Mesh ToMesh(string name)
        {
            var mesh = new Mesh { name = name };
            if (_v.Count > 65000) mesh.indexFormat = IndexFormat.UInt32;
            mesh.SetVertices(_v);
            mesh.SetNormals(_n);
            mesh.SetColors(_c);
            mesh.SetUVs(0, _uv);
            mesh.SetUVs(1, _uv1);
            mesh.SetTriangles(_t, 0);
            mesh.RecalculateBounds();
            mesh.UploadMeshData(false);
            return mesh;
        }

        public void Clear()
        {
            _v.Clear(); _n.Clear(); _c.Clear(); _uv.Clear(); _uv1.Clear(); _t.Clear();
        }

        // ---------------------------------------------------------- helpers
        public static GameObject Spawn(string name, Transform parent, Mesh mesh, Material mat, Vector3 localPos = default)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPos;
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = mat;
            mr.shadowCastingMode = ShadowCastingMode.Off;
            mr.receiveShadows = false;
            mr.lightProbeUsage = LightProbeUsage.Off;
            mr.reflectionProbeUsage = ReflectionProbeUsage.Off;
            return go;
        }

        public static Color Hex(string hex, float gloss = 0f)
        {
            if (!ColorUtility.TryParseHtmlString(hex, out Color c)) c = Color.magenta;
            c.a = gloss;
            return c;
        }
    }
}
