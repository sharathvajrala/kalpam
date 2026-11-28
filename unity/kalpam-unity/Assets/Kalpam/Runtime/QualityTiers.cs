using System.Reflection;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Three tiers, chosen from device RAM and then adapted to the measured
    /// frame rate. Tier 0 targets a ₹10,000 Android phone (3–4 GB RAM,
    /// Mali/Adreno entry GPUs): 30 fps, 0.7 render scale, no MSAA, small
    /// particle and flower budgets. The look stays the same in every tier
    /// because the lighting is baked into vertex colours.
    public struct QualityTier
    {
        public int Tier;
        public int TargetFps;
        public float RenderScale;
        public int Msaa;
        public int Detail;          // curve segments for generated geometry
        public int FlowerCap;
        public bool FlowerSelfCollide;
        public float ParticleScale; // multiplies particle counts
        public bool Motes;

        public static QualityTier For(int tier)
        {
            switch (Mathf.Clamp(tier, 0, 2))
            {
                case 0:
                    return new QualityTier { Tier = 0, TargetFps = 30, RenderScale = 0.7f, Msaa = 1, Detail = 10, FlowerCap = 70, FlowerSelfCollide = false, ParticleScale = 0.45f, Motes = false };
                case 1:
                    return new QualityTier { Tier = 1, TargetFps = 60, RenderScale = 0.85f, Msaa = 2, Detail = 16, FlowerCap = 150, FlowerSelfCollide = true, ParticleScale = 0.75f, Motes = true };
                default:
                    return new QualityTier { Tier = 2, TargetFps = 60, RenderScale = 1f, Msaa = 4, Detail = 22, FlowerCap = 260, FlowerSelfCollide = true, ParticleScale = 1f, Motes = true };
            }
        }

        /// RAM is the best cheap signal for the ₹10k class.
        public static int AutoTier()
        {
            int ram = SystemInfo.systemMemorySize;
            if (ram <= 0) return 1;
            if (ram <= 4200 || SystemInfo.processorCount <= 4) return 0;
            if (ram <= 6500) return 1;
            return 2;
        }

        public void Apply()
        {
            Application.targetFrameRate = TargetFps;
            QualitySettings.vSyncCount = 0;
            int levels = QualitySettings.names.Length;
            if (levels > 0) QualitySettings.SetQualityLevel(Mathf.Clamp(Tier == 0 ? 0 : levels - 1, 0, levels - 1), true);
            // URP asset knobs via reflection, so this assembly does not need a
            // compile-time reference to the URP runtime.
            var rp = QualitySettings.renderPipeline != null ? QualitySettings.renderPipeline : UnityEngine.Rendering.GraphicsSettings.defaultRenderPipeline;
            if (rp != null)
            {
                SetProp(rp, "renderScale", RenderScale);
                SetProp(rp, "msaaSampleCount", Msaa);
                SetProp(rp, "supportsHDR", false);
                SetProp(rp, "shadowDistance", 0f);
            }
        }

        static void SetProp(object target, string name, object value)
        {
            var p = target.GetType().GetProperty(name, BindingFlags.Instance | BindingFlags.Public);
            if (p == null || !p.CanWrite) return;
            try { p.SetValue(target, System.Convert.ChangeType(value, p.PropertyType)); }
            catch (System.Exception) { /* property type differs on this URP version */ }
        }
    }
}
