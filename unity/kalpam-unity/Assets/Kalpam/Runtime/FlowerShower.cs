using System.Collections.Generic;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Physics flowers: pushpam showers fall over the idol and settle on the
    /// peetham, steps and floor; archana offers one flower per name, laid in
    /// an arc at the idol's feet whose size comes from the pack's name count.
    /// Pooled with a per-tier cap; resting flowers go kinematic (no CPU).
    public class FlowerShower : MonoBehaviour
    {
        public const int FlowerLayer = 8;

        class Flower
        {
            public Rigidbody Body;
            public Transform T;
            public float Age;
            public float Still;
            public bool Resting;
            public float SwayPhase;
        }

        readonly List<Flower> _live = new List<Flower>();
        readonly Queue<Flower> _free = new Queue<Flower>();
        Mesh[] _meshes;
        Material _mat;
        SanctumRig _rig;
        public int Cap = 160;
        public bool SelfCollide = true;
        int _archanaOffered;
        int _archanaCount = 108;

        static readonly Color[] Palette =
        {
            MeshKit.Hex("#F2A33A"), MeshKit.Hex("#E8762A"), MeshKit.Hex("#F7E07A"),
            MeshKit.Hex("#F7F1DC"), MeshKit.Hex("#C8324A"), MeshKit.Hex("#D94B6A"),
        };

        public void Init(SanctumRig rig, int cap, bool selfCollide)
        {
            _rig = rig;
            _mat = rig.BakedMat;
            Cap = cap;
            SelfCollide = selfCollide;
            Physics.IgnoreLayerCollision(FlowerLayer, FlowerLayer, !selfCollide);
            _meshes = new Mesh[Palette.Length];
            for (int i = 0; i < Palette.Length; i++)
            {
                var k = new MeshKit { Detail = 8 };
                Color c = MeshKit.Matte(Palette[i]);
                if (i == 3)
                {
                    // jasmine: small white bud cluster
                    k.Sphere(Matrix4x4.TRS(Vector3.zero, Quaternion.identity, new Vector3(1, 0.7f, 1)), 0.018f, c, 4, 6);
                    k.Petals(Matrix4x4.identity, 5, 0.01f, 0.028f, 0.018f, 10f, c);
                }
                else
                {
                    // marigold / rose head: dome + petal ring
                    k.Sphere(Matrix4x4.TRS(new Vector3(0, 0.004f, 0), Quaternion.identity, new Vector3(1, 0.55f, 1)), 0.026f, c, 4, 8);
                    k.Petals(Matrix4x4.identity, 7, 0.012f, 0.03f, 0.026f, 12f, c * 0.92f);
                }
                k.Bake((p, n, col) => col * (0.8f + 0.2f * n.y));
                _meshes[i] = k.ToMesh("Flower" + i);
            }
        }

        public void SetArchanaCount(int count) => _archanaCount = Mathf.Max(1, count);
        public void ResetArchana() => _archanaOffered = 0;
        public int ArchanaOffered => _archanaOffered;

        Flower Get()
        {
            Flower f;
            if (_free.Count > 0) f = _free.Dequeue();
            else if (_live.Count < Cap) f = Create();
            else
            {
                // recycle the oldest resting flower first, else the oldest
                int idx = _live.FindIndex(x => x.Resting);
                if (idx < 0) idx = 0;
                f = _live[idx];
                _live.RemoveAt(idx);
            }
            f.T.gameObject.SetActive(true);
            f.Body.isKinematic = false;
            f.Body.WakeUp();
            f.Age = 0;
            f.Still = 0;
            f.Resting = false;
            f.SwayPhase = Random.value * 10f;
            _live.Add(f);
            return f;
        }

        Flower Create()
        {
            var go = MeshKit.Spawn("Flower", transform, _meshes[Random.Range(0, _meshes.Length)], _mat);
            go.layer = FlowerLayer;
            var col = go.AddComponent<SphereCollider>();
            col.radius = 0.024f;
            var rb = go.AddComponent<Rigidbody>();
            rb.mass = 0.01f;
            rb.linearDamping = 3.2f;
            rb.angularDamping = 1.5f;
            rb.interpolation = RigidbodyInterpolation.Interpolate;
            rb.collisionDetectionMode = CollisionDetectionMode.Discrete;
            return new Flower { Body = rb, T = go.transform };
        }

        /// A handful of flowers thrown over the idol (pushpam, mantrapushpam).
        public void Shower(int n)
        {
            if (_rig == null) return;
            Vector3 c = _rig.IdolCenter;
            for (int i = 0; i < n; i++)
            {
                var f = Get();
                f.T.position = c + new Vector3(Random.Range(-0.55f, 0.55f), Random.Range(0.75f, 1.25f), Random.Range(-0.45f, 0.15f));
                f.T.rotation = Random.rotation;
                f.Body.position = f.T.position;
                f.Body.rotation = f.T.rotation;
                f.Body.linearVelocity = new Vector3(Random.Range(-0.15f, 0.15f), Random.Range(-0.2f, 0.1f), Random.Range(-0.1f, 0.1f));
                f.Body.angularVelocity = Random.insideUnitSphere * 6f;
            }
        }

        /// A devotee's flick toward the idol: flowers fly up from the bottom of
        /// the screen in an arc and land on and around the idol.
        public void Toss(int n)
        {
            if (_rig == null) return;
            Vector3 from = new Vector3(0, _rig.PlatformY + 0.35f, 0.35f);
            for (int i = 0; i < n; i++)
            {
                var f = Get();
                f.T.position = from + new Vector3(Random.Range(-0.35f, 0.35f), Random.Range(-0.05f, 0.1f), 0);
                f.Body.position = f.T.position;
                f.Body.linearVelocity = new Vector3(Random.Range(-0.4f, 0.4f), Random.Range(2.6f, 3.4f), Random.Range(1.4f, 2.1f));
                f.Body.angularVelocity = Random.insideUnitSphere * 8f;
            }
        }

        /// Archana: one flower for the name being offered, falling from the
        /// devotee's hand to its place in the arc at the idol's feet.
        public void OfferArchana(int index = -1)
        {
            if (_rig == null) return;
            int i = index >= 0 ? index : _archanaOffered;
            _archanaOffered = Mathf.Max(_archanaOffered, i + 1);
            // Rows of an arc in front of the feet; spacing adapts to the count
            // so 16 names and 108 names both fill the same arc.
            int perRow = Mathf.Clamp(Mathf.CeilToInt(Mathf.Sqrt(_archanaCount) * 2.2f), 8, 28);
            int row = i / perRow, col = i % perRow;
            float a = Mathf.Lerp(-70f, 70f, perRow == 1 ? 0.5f : (float)col / (perRow - 1)) * Mathf.Deg2Rad;
            float radius = 0.18f + row * 0.055f;
            Vector3 feet = _rig.IdolFeet;
            Vector3 spot = feet + new Vector3(Mathf.Sin(a) * radius * 1.6f, 0.02f, -Mathf.Cos(a) * radius * 0.55f);
            var f = Get();
            f.T.position = spot + new Vector3(Random.Range(-0.01f, 0.01f), 0.55f, -0.05f);
            f.Body.position = f.T.position;
            f.Body.linearVelocity = new Vector3(0, -0.4f, 0.05f);
            f.Body.angularVelocity = Random.insideUnitSphere * 3f;
        }

        public void ClearAll()
        {
            foreach (var f in _live)
            {
                f.T.gameObject.SetActive(false);
                _free.Enqueue(f);
            }
            _live.Clear();
            _archanaOffered = 0;
        }

        void FixedUpdate()
        {
            float t = Time.time;
            for (int i = 0; i < _live.Count; i++)
            {
                var f = _live[i];
                if (f.Resting) continue;
                f.Age += Time.fixedDeltaTime;
                // flutter: a sideways sway while airborne
                if (f.Body.linearVelocity.y < -0.05f)
                    f.Body.AddForce(new Vector3(Mathf.Sin(t * 3f + f.SwayPhase) * 0.012f, 0, Mathf.Cos(t * 2.3f + f.SwayPhase) * 0.006f), ForceMode.Force);
                if (f.Body.linearVelocity.sqrMagnitude < 0.0025f) f.Still += Time.fixedDeltaTime; else f.Still = 0;
                if (f.Still > 0.6f || f.Age > 9f)
                {
                    f.Resting = true;
                    f.Body.isKinematic = true;
                }
                if (f.T.position.y < -1f)
                {
                    f.T.gameObject.SetActive(false);
                    _live.RemoveAt(i);
                    _free.Enqueue(f);
                    i--;
                }
            }
        }
    }
}
