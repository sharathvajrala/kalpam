using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Living flame: flicker, sway, and lean against the direction of travel
    /// (the aarti flame trails behind the plate as it circles).
    public class FlameFlicker : MonoBehaviour
    {
        public float Lean = 0f;
        Vector3 _baseScale;
        Vector3 _lastPos;
        Vector3 _vel;
        float _seed;

        void Awake()
        {
            _baseScale = transform.localScale;
            _seed = Random.value * 100f;
            _lastPos = transform.position;
        }

        void LateUpdate()
        {
            float t = Time.time + _seed;
            float dt = Mathf.Max(Time.deltaTime, 1e-4f);
            Vector3 v = (transform.position - _lastPos) / dt;
            _lastPos = transform.position;
            _vel = Vector3.Lerp(_vel, v, 1f - Mathf.Exp(-dt * 8f));
            float flick = 1f + 0.12f * (Mathf.PerlinNoise(t * 9f, 0.3f) - 0.5f) * 2f;
            float sway = (Mathf.PerlinNoise(t * 2.2f, 4.1f) - 0.5f) * 8f;
            float lean = Mathf.Clamp(-_vel.x * 40f, -35f, 35f) * Lean;
            transform.localRotation = Quaternion.Euler(Mathf.Clamp(_vel.z * 30f, -25f, 25f) * Lean, 0, sway + lean);
            transform.localScale = new Vector3(_baseScale.x * (2f - flick) , _baseScale.y * flick, _baseScale.z * (2f - flick));
        }
    }
}
