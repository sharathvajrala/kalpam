using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Darshan camera: a fixed devotee's-eye view up the steps to the idol,
    /// a slow push-in for "focus idol", and the pradakshina orbit (clockwise
    /// seen from above, keeping the deity on the devotee's right).
    public class CameraRig : MonoBehaviour
    {
        public Camera Cam;
        Vector3 _homePos, _target, _pivot, _orbitHome;
        float _focus, _focusTarget;
        public float Orbit;        // turns, 0..n (fractional = mid-round)
        public float OrbitTarget;
        public bool OrbitAuto;
        float _breath;

        public void Init(SanctumRig rig)
        {
            if (Cam == null)
            {
                Cam = gameObject.AddComponent<Camera>();
                Cam.clearFlags = CameraClearFlags.SolidColor;
                Cam.backgroundColor = new Color(0.16f, 0.07f, 0.04f);
                Cam.nearClipPlane = 0.05f;
                Cam.farClipPlane = 40f;
                Cam.allowHDR = false;
                Cam.allowMSAA = true;
                Cam.fieldOfView = 38f;
            }
            float py = rig.PlatformY;
            float midY = 0.5f * (py + 1.5f) + 0.2f;
            // Darshan view: in close and low, at the deity's chest height,
            // standing at the top of the steps, so the idol fills the frame
            // (above the step panel) with the prabhavali and both deepam
            // stands around it.
            _target = new Vector3(0, rig.IdolBaseY + 0.22f, 1.35f);
            _homePos = new Vector3(0, rig.IdolBaseY + 0.45f, -1.55f);
            _orbitHome = new Vector3(0, midY + 0.2f, -4.6f);
            _pivot = new Vector3(0, py + 0.9f, 1.25f);
            Orbit = OrbitTarget = 0;
            _focus = _focusTarget = 0;
            Apply(0);
        }

        public void Focus(float seconds = 3f)
        {
            _focusTarget = 1f;
            CancelInvoke(nameof(Unfocus));
            Invoke(nameof(Unfocus), seconds);
        }

        void Unfocus() => _focusTarget = 0f;

        /// Hands-on: the devotee's sweep sets how far round they have walked.
        public void SetWalk(float fractionOfRound)
        {
            OrbitAuto = false;
            Orbit = Mathf.Floor(Orbit) + Mathf.Clamp01(fractionOfRound);
            OrbitTarget = Orbit;
        }

        /// Watch Mode: walk one full round by itself.
        public void WalkRound()
        {
            OrbitAuto = true;
            OrbitTarget = Mathf.Floor(OrbitTarget + 0.001f) + 1f;
        }

        public void Home()
        {
            Orbit = OrbitTarget = Mathf.Round(Orbit);
            OrbitAuto = false;
            _focusTarget = 0;
        }

        void LateUpdate()
        {
            // Tall phone views: widen just enough that the two deepam stands
            // (about 0.8 m either side of the deity) stay in the frame.
            if (Cam != null && Cam.aspect > 0.01f)
            {
                float hHalf = Mathf.Atan(0.82f / 2.45f);
                float vFov = 2f * Mathf.Atan(Mathf.Tan(hHalf) / Cam.aspect) * Mathf.Rad2Deg;
                Cam.fieldOfView = Mathf.Clamp(vFov, 38f, 60f);
            }
            Apply(Time.deltaTime);
        }

        void Apply(float dt)
        {
            if (OrbitAuto) Orbit = Mathf.MoveTowards(Orbit, OrbitTarget, dt * 0.2f);
            _focus = Mathf.MoveTowards(_focus, _focusTarget, dt * 0.5f);
            _breath += dt;

            float turn = Orbit - Mathf.Floor(Orbit);
            float angle = Mathf.SmoothStep(0, 1, turn) * 360f;
            bool walking = turn > 0.0001f && turn < 0.9999f;
            Vector3 home = _homePos + new Vector3(Mathf.Sin(_breath * 0.35f) * 0.03f, Mathf.Sin(_breath * 0.5f) * 0.02f, 0);
            Vector3 pos, look;
            if (walking)
            {
                // Pradakshina walks the wider path outside the sreekovil.
                Vector3 off = Quaternion.Euler(0, angle, 0) * (_orbitHome - _pivot);
                off *= 0.9f;
                Vector3 walk = _pivot + off + new Vector3(0, Mathf.Sin(turn * Mathf.PI) * 1.1f, 0);
                float step = Mathf.SmoothStep(0, 1, Mathf.Clamp01(Mathf.Min(turn, 1f - turn) / 0.1f));
                pos = Vector3.Lerp(home, walk, step);
                look = Vector3.Lerp(_target, _pivot, Mathf.Sin(turn * Mathf.PI));
            }
            else
            {
                pos = Vector3.Lerp(home, _target + (home - _target) * 0.55f, Mathf.SmoothStep(0, 1, _focus));
                look = _target + new Vector3(0, 0.25f * _focus, 0.4f * _focus);
            }
            transform.position = pos;
            transform.rotation = Quaternion.LookRotation(look - pos, Vector3.up);
        }
    }
}
