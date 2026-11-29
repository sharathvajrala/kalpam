using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Two cloth panels that draw across the door when the nada closes
    /// (Harivarasanam for Ayyappa). Mesh vertices are animated directly:
    /// gentle folds, no cloth simulation.
    public class Curtains : MonoBehaviour
    {
        const int Cols = 18, Rows = 6;
        Mesh _left, _right;
        Vector3[] _baseL, _baseR, _work;
        float _halfW, _h;
        public float Closed;        // 0 open .. 1 closed
        public float Target;
        public float Speed = 0.22f;

        // Painted plate curtains: two cards that slide in from the sides.
        Transform _plateL, _plateR;
        Vector3 _plateLHome, _plateRHome;
        float _travel;

        public void InitPlate(Transform left, Transform right, float travel)
        {
            _plateL = left;
            _plateR = right;
            if (left != null) _plateLHome = left.localPosition;
            if (right != null) _plateRHome = right.localPosition;
            _travel = travel;
        }

        public void Init(float halfWidth, float height, Material mat, Color gold)
        {
            _halfW = halfWidth;
            _h = height;
            _left = Build(-1, gold, out _baseL);
            _right = Build(1, gold, out _baseR);
            _work = new Vector3[_baseL.Length];
            MeshKit.Spawn("CurtainL", transform, _left, mat);
            MeshKit.Spawn("CurtainR", transform, _right, mat);
            Apply();
        }

        Mesh Build(int side, Color gold, out Vector3[] baseVerts)
        {
            var k = new MeshKit();
            Color maroon = MeshKit.Fabric(SanctumDressing.Maroon);
            Color g = MeshKit.Fabric(gold);
            // one strip per column so the gold border bands stay crisp
            for (int c = 0; c < Cols; c++)
            {
                float u0 = (float)c / Cols, u1 = (float)(c + 1) / Cols;
                bool border = c == 0 || c == Cols - 1 || c % 6 == 3;
                for (int r = 0; r < Rows; r++)
                {
                    float v0 = (float)r / Rows;
                    bool band = r == 0;
                    Color col = (border || band) ? g : maroon;
                    var m = Matrix4x4.TRS(new Vector3((u0 + u1) * 0.5f, v0, 0), Quaternion.identity, Vector3.one);
                    k.Quad(m, (u1 - u0), 1f / Rows, col);
                }
            }
            var mesh = k.ToMesh(side < 0 ? "CurtainL" : "CurtainR");
            mesh.MarkDynamic();
            baseVerts = mesh.vertices;
            // store (u, v) in base verts; real positions are computed in Apply
            return mesh;
        }

        void Update()
        {
            Closed = Mathf.MoveTowards(Closed, Target, Time.deltaTime * Speed);
            Apply();
        }

        void Apply()
        {
            if (_plateL != null || _plateR != null)
            {
                float k = Mathf.SmoothStep(0, 1, Closed);
                // a slow breath in the cloth, stronger while it moves
                float moving = Mathf.Abs(Target - Closed) > 0.001f ? 1f : 0.3f;
                float sway = Mathf.Sin(Time.time * 0.7f) * 0.004f * moving;
                if (_plateL != null) _plateL.localPosition = _plateLHome + _plateL.right * (k * _travel + sway);
                if (_plateR != null) _plateR.localPosition = _plateRHome - _plateR.right * (k * _travel - sway);
                return;
            }
            if (_left == null) return;
            Shape(_left, _baseL, -1);
            Shape(_right, _baseR, 1);
        }

        void Shape(Mesh mesh, Vector3[] src, int side)
        {
            float open = Mathf.SmoothStep(0, 1, Closed);
            float width = Mathf.Lerp(0.07f, _halfW, open); // gathered at the post when open
            for (int i = 0; i < src.Length; i++)
            {
                float u = src[i].x, v = src[i].y;
                float x = side < 0 ? -_halfW + u * width : _halfW - u * width;
                float fold = Mathf.Sin(u * Mathf.PI * Mathf.Lerp(22f, 8f, open) + Time.time * 0.6f) * Mathf.Lerp(0.035f, 0.012f, open);
                _work[i] = new Vector3(x, v * _h, fold);
            }
            mesh.vertices = _work;
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
        }
    }
}
