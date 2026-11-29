using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Synthesised temple sounds (bell, shankh, coconut crack). PLACEHOLDER
    /// until licensed recordings land (ASSETS_TODO: sfx.sanctum.*): they are
    /// generated from sine partials and noise at startup, so there is no
    /// third-party audio in the build.
    public class SanctumAudio : MonoBehaviour
    {
        const int Rate = 22050;
        AudioSource _src;
        AudioSource _drone;
        AudioClip _bell, _shankh, _crack;
        public bool Muted;

        void Awake()
        {
            _src = gameObject.AddComponent<AudioSource>();
            _src.playOnAwake = false;
            _src.spatialBlend = 0f;
            _drone = gameObject.AddComponent<AudioSource>();
            _drone.playOnAwake = false;
            _drone.loop = false;
            _bell = Bell();
            _shankh = Shankh();
            _crack = Crack();
        }

        public void PlayBell(float volume = 0.7f) { if (!Muted) _src.PlayOneShot(_bell, volume); }
        public void PlayCrack(float volume = 0.8f) { if (!Muted) _src.PlayOneShot(_crack, volume); }

        /// Stop: silences every sanctum sound at once.
        public void StopAll()
        {
            _src.Stop();
            _drone.Stop();
        }

        public void PlayShankh(float volume = 0.6f)
        {
            if (Muted) return;
            _drone.clip = _shankh;
            _drone.volume = volume;
            _drone.Play();
        }

        static AudioClip Bell()
        {
            float dur = 3.2f;
            int n = (int)(Rate * dur);
            var data = new float[n];
            float f0 = 880f;
            float[] ratio = { 0.5f, 1f, 1.19f, 1.5f, 2f, 2.51f, 2.66f, 3.01f, 4.16f };
            float[] amp = { 0.35f, 0.6f, 0.4f, 0.25f, 0.35f, 0.18f, 0.15f, 0.1f, 0.06f };
            float[] decay = { 0.9f, 1.4f, 1.8f, 2.4f, 2.6f, 3.2f, 3.4f, 4f, 5f };
            for (int i = 0; i < n; i++)
            {
                float t = (float)i / Rate;
                float s = 0;
                for (int p = 0; p < ratio.Length; p++)
                    s += amp[p] * Mathf.Exp(-t * decay[p]) * Mathf.Sin(2 * Mathf.PI * f0 * ratio[p] * t + p);
                float strike = t < 0.004f ? t / 0.004f : 1f;
                data[i] = s * strike * 0.35f;
            }
            var clip = AudioClip.Create("KalpamBell", n, 1, Rate, false);
            clip.SetData(data, 0);
            return clip;
        }

        static AudioClip Shankh()
        {
            float dur = 3.0f;
            int n = (int)(Rate * dur);
            var data = new float[n];
            float f0 = 233f;
            float phase = 0;
            var rnd = new System.Random(5);
            for (int i = 0; i < n; i++)
            {
                float t = (float)i / Rate;
                float env = Mathf.Clamp01(t / 0.35f) * Mathf.Clamp01((dur - t) / 0.6f);
                float bend = 1f + 0.03f * Mathf.Clamp01(t / 0.6f) + 0.006f * Mathf.Sin(2 * Mathf.PI * 5.2f * t);
                phase += 2 * Mathf.PI * f0 * bend / Rate;
                float s = 0.55f * Mathf.Sin(phase) + 0.3f * Mathf.Sin(2 * phase + 0.3f) + 0.18f * Mathf.Sin(3 * phase + 0.7f)
                          + 0.1f * Mathf.Sin(4 * phase) + 0.06f * Mathf.Sin(5 * phase);
                float breath = ((float)rnd.NextDouble() * 2f - 1f) * 0.05f;
                data[i] = (s + breath) * env * 0.4f;
            }
            var clip = AudioClip.Create("KalpamShankh", n, 1, Rate, false);
            clip.SetData(data, 0);
            return clip;
        }

        static AudioClip Crack()
        {
            float dur = 0.5f;
            int n = (int)(Rate * dur);
            var data = new float[n];
            var rnd = new System.Random(9);
            float lp = 0;
            for (int i = 0; i < n; i++)
            {
                float t = (float)i / Rate;
                float noise = (float)rnd.NextDouble() * 2f - 1f;
                lp += (noise - lp) * 0.35f;
                float thud = Mathf.Sin(2 * Mathf.PI * 95f * t) * Mathf.Exp(-t * 18f);
                data[i] = (lp * Mathf.Exp(-t * 30f) * 0.9f + thud * 0.6f);
            }
            var clip = AudioClip.Create("KalpamCrack", n, 1, Rate, false);
            clip.SetData(data, 0);
            return clip;
        }
    }
}
