using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Up to 8 dynamic "lamp lights" shared with the Kalpam/Baked shader as
    /// global arrays. Slot 0 is the devotee's deepam, slot 1 the aarti flame
    /// (both also drive the gold specular), the rest are standing lamps.
    public static class LampField
    {
        public const int Slots = 8;
        public const int Deepam = 0, Aarti = 1, LeftLamp = 2, RightLamp = 3, Steps = 4, Camphor = 5, Spare1 = 6, Spare2 = 7;

        static readonly Vector4[] _pos = new Vector4[Slots];
        static readonly Vector4[] _col = new Vector4[Slots];
        static readonly float[] _target = new float[Slots];
        static readonly float[] _flicker = new float[Slots];
        static readonly int PosId = Shader.PropertyToID("_KLampPos");
        static readonly int ColId = Shader.PropertyToID("_KLampCol");
        static readonly int AmbId = Shader.PropertyToID("_KAmbient");
        static readonly int FogColId = Shader.PropertyToID("_KFogColor");
        static readonly int FogId = Shader.PropertyToID("_KFog");

        static readonly int KeyDirId = Shader.PropertyToID("_KKeyDir");
        static readonly int KeyColId = Shader.PropertyToID("_KKeyCol");

        /// The sreekovil's warm key light: from above and in front of the
        /// deity (towards the devotee), so the face and ornaments read.
        public static Vector3 KeyDir = new Vector3(0.22f, 0.7f, -0.68f).normalized;
        public static Color KeyColor = new Color(1f, 0.8f, 0.52f) * 0.5f;

        public static Color Ambient = new Color(0.36f, 0.27f, 0.22f);
        public static Color AmbientTarget = new Color(0.36f, 0.27f, 0.22f);

        public static void Set(int slot, Vector3 pos, Color color, float intensity, float flicker = 0.08f)
        {
            _pos[slot] = new Vector4(pos.x, pos.y, pos.z, _pos[slot].w);
            _col[slot] = color;
            _target[slot] = intensity;
            _flicker[slot] = flicker;
        }

        public static void Move(int slot, Vector3 pos)
        {
            _pos[slot] = new Vector4(pos.x, pos.y, pos.z, _pos[slot].w);
        }

        public static void SetIntensity(int slot, float intensity) => _target[slot] = intensity;
        public static float Intensity(int slot) => _pos[slot].w;

        public static void Clear()
        {
            for (int i = 0; i < Slots; i++)
            {
                _pos[i] = Vector4.zero;
                _target[i] = 0;
            }
        }

        public static void SetFog(Color c, float start, float end)
        {
            Shader.SetGlobalColor(FogColId, c);
            Shader.SetGlobalVector(FogId, new Vector4(start, end, 0, 0));
        }

        /// Called once per frame by the sanctum.
        public static void Tick(float dt, float time)
        {
            for (int i = 0; i < Slots; i++)
            {
                float w = Mathf.MoveTowards(_pos[i].w, _target[i], dt * 1.6f);
                _pos[i].w = w;
                float f = 1f + _flicker[i] * (Mathf.PerlinNoise(time * 7.3f + i * 13.1f, i) - 0.5f) * 2f;
                Vector4 p = _pos[i];
                p.w = w * f;
                _shaderPos[i] = p;
            }
            Ambient = Color.Lerp(Ambient, AmbientTarget, 1f - Mathf.Exp(-dt * 1.5f));
            Shader.SetGlobalVectorArray(PosId, _shaderPos);
            Shader.SetGlobalVectorArray(ColId, _col);
            Shader.SetGlobalColor(AmbId, Ambient);
            Shader.SetGlobalVector(KeyDirId, KeyDir);
            Shader.SetGlobalColor(KeyColId, KeyColor);
        }

        static readonly Vector4[] _shaderPos = new Vector4[Slots];
    }
}
