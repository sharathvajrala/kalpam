using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Darshan camera: a fixed devotee's-eye view up the steps to the idol,
    /// a slow push-in for "focus idol", and the pradakshina orbit (clockwise
    /// seen from above, keeping the deity on the devotee's right).
    public class CameraRig : MonoBehaviour
    {
        public Camera Cam;
        /// Another scene (Padi Pooja) drives the camera itself; this rig only
        /// keeps the insets.
        public bool External;
        Vector3 _homePos, _target, _pivot, _orbitHome;
        float _focus, _focusTarget;
        public float Orbit;        // turns, 0..n (fractional = mid-round)
        public float OrbitTarget;
        public bool OrbitAuto;
        float _breath;

        // Painted plate sanctum: the camera holds the plate's darshan view and
        // gives depth by parallax: the devotee's drag, the phone's tilt, a
        // slow breath, and the pradakshina as a gentle sway round the idol.
        PlateView _plate;
        Vector2 _look, _lookTarget, _tilt, _tiltRest;
        bool _tiltInit;
        Vector2 _pointerStart;
        bool _pointerDown;

        /// Flutter's touch layer: drag offset in screen fractions (0,0 = released).
        public void Look(float dx, float dy) => _lookTarget = new Vector2(Mathf.Clamp(dx, -1, 1), Mathf.Clamp(dy, -1, 1));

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
            _plate = rig.Plate;
            if (_plate != null)
            {
                Orbit = OrbitTarget = 0;
                _focus = _focusTarget = 0;
                Cam.farClipPlane = 60f;
                Apply(0);
                return;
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
            if (External) return;
            if (_plate != null)
            {
                FitPlate();
                Apply(Time.deltaTime);
                return;
            }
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

        /// Fit the plate to the view: the whole plate width on tall phones
        /// (the walls and floor run on above and below), the whole height on
        /// wider screens; a little overscan leaves room for the parallax.
        void FitPlate()
        {
            if (Cam == null || Cam.aspect < 0.01f) return;
            // The app draws its title chips over the top of the sanctum and the
            // step strip over the bottom: keep the whole plate (floor, deepam,
            // prabhavali flames) inside the band between them.
            float t = _plate.TanHalf, a = _plate.Aspect, over = 0.96f;
            float band = Mathf.Clamp(1f - InsetTop - InsetBottom, 0.35f, 1f);
            float tanFitH = t * a * over / Cam.aspect;   // plate width fills the view
            float tanFitV = t / band;                    // plate height fills the band
            float tanV = Mathf.Max(tanFitH, tanFitV);
            Cam.fieldOfView = 2f * Mathf.Atan(tanV) * Mathf.Rad2Deg;
            Cam.ResetProjectionMatrix();
            var m = Cam.projectionMatrix;
            m.m12 = -(InsetBottom - InsetTop);           // centre the plate in the band
            Cam.projectionMatrix = m;
        }

        /// Screen fractions covered by the app's overlays (top chips, bottom strip).
        public float InsetTop, InsetBottom;
        public void SetInsets(float top, float bottom)
        {
            InsetTop = Mathf.Clamp(top, 0f, 0.3f);
            // Build 28: was 0.4 — on small phones the app's bottom panel
            // truly covers more than 40% of the sanctum view, and clamping
            // here (and in Flutter) shrank the band the plate is fitted
            // into, hiding the deepam row and the flower landing zone
            // behind the panel. 0.55 matches the Flutter-side cap.
            InsetBottom = Mathf.Clamp(bottom, 0f, 0.55f);
        }

        void ApplyPlate(float dt)
        {
            if (OrbitAuto) Orbit = Mathf.MoveTowards(Orbit, OrbitTarget, dt * 0.2f);
            _focus = Mathf.MoveTowards(_focus, _focusTarget, dt * 0.5f);
            _breath += dt;

            // pointer drag inside Unity (desktop showcase; the app sends Look from Flutter)
            if (Input.GetMouseButtonDown(0)) { _pointerDown = true; _pointerStart = Input.mousePosition; }
            if (Input.GetMouseButtonUp(0)) { _pointerDown = false; _lookTarget = Vector2.zero; }
            if (_pointerDown && Screen.width > 0)
            {
                Vector2 d = ((Vector2)Input.mousePosition - _pointerStart) / Screen.width;
                _lookTarget = new Vector2(Mathf.Clamp(d.x, -1, 1), Mathf.Clamp(-d.y, -1, 1));
            }
            _look = Vector2.Lerp(_look, _lookTarget, 1f - Mathf.Exp(-dt * 6f));

            // phone tilt, relative to how it was first held, slowly re-centred
            Vector3 acc = Input.acceleration;
            if (acc.sqrMagnitude > 0.01f)
            {
                var a2 = new Vector2(acc.x, acc.y);
                if (!_tiltInit) { _tiltRest = a2; _tiltInit = true; }
                _tiltRest = Vector2.Lerp(_tiltRest, a2, 1f - Mathf.Exp(-dt * 0.25f));
                _tilt = Vector2.Lerp(_tilt, Vector2.ClampMagnitude(a2 - _tiltRest, 0.4f), 1f - Mathf.Exp(-dt * 5f));
            }

            float turn = Orbit - Mathf.Floor(Orbit);
            float walk = Mathf.SmoothStep(0, 1, turn);
            // pradakshina: round to the right of the deity and back, as a sway
            float sway = Mathf.Sin(walk * Mathf.PI * 2f);
            float walkLift = Mathf.Sin(walk * Mathf.PI);

            Vector3 r = _plate.Right, u = _plate.Up, f = _plate.Forward;
            Vector3 offset =
                r * (Mathf.Sin(_breath * 0.31f) * 0.025f + _look.x * -0.22f + _tilt.x * 0.35f + sway * 0.3f) +
                u * (Mathf.Sin(_breath * 0.47f) * 0.012f + _look.y * 0.1f + _tilt.y * 0.15f + walkLift * 0.04f) +
                f * (-walkLift * 0.12f + Mathf.SmoothStep(0, 1, _focus) * 0.7f);
            Vector3 pos = _plate.CamPos + offset;
            // keep the idol's chest where the plate puts it: turn by the
            // change in direction to it (the cards stay put, so they slide
            // past each other: parallax)
            Vector3 homeDir = (_plate.LookPoint - _plate.CamPos).normalized;
            Vector3 dir = (_plate.LookPoint - pos).normalized;
            transform.position = pos;
            transform.rotation = Quaternion.FromToRotation(homeDir, dir) * _plate.CamRot;
        }

        void Apply(float dt)
        {
            if (_plate != null) { ApplyPlate(dt); return; }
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
