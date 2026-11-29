using System;
using System.Reflection;
using UnityEngine;

namespace Kalpam.Sanctum
{
    /// Flame glow. Tier 1-2 phones get URP bloom (Resources/KalpamGlowProfile:
    /// warm-tinted bloom, soft vignette) on the sanctum camera; the ₹10k tier
    /// keeps the cheap additive halo sprites only, which every tier draws.
    /// Set up by reflection so this assembly does not need compile-time
    /// references to the URP runtime (types preserved in link.xml).
    public static class PostFx
    {
        static GameObject _volume;

        public static void Apply(Camera cam, bool bloom)
        {
            try
            {
                var camDataType = Type.GetType("UnityEngine.Rendering.Universal.UniversalAdditionalCameraData, Unity.RenderPipelines.Universal.Runtime");
                if (camDataType != null && cam != null)
                {
                    var data = cam.GetComponent(camDataType) ?? cam.gameObject.AddComponent(camDataType);
                    camDataType.GetProperty("renderPostProcessing", BindingFlags.Instance | BindingFlags.Public)?.SetValue(data, bloom);
                }
                if (!bloom)
                {
                    if (_volume != null) _volume.SetActive(false);
                    return;
                }
                if (_volume == null)
                {
                    var volumeType = Type.GetType("UnityEngine.Rendering.Volume, Unity.RenderPipelines.Core.Runtime");
                    var profile = Resources.Load<ScriptableObject>("KalpamGlowProfile");
                    if (volumeType == null || profile == null)
                    {
                        Debug.LogWarning("[Kalpam] bloom unavailable (volume type or profile missing)");
                        return;
                    }
                    _volume = new GameObject("KalpamGlowVolume");
                    UnityEngine.Object.DontDestroyOnLoad(_volume);
                    var v = _volume.AddComponent(volumeType);
                    volumeType.GetField("isGlobal", BindingFlags.Instance | BindingFlags.Public)?.SetValue(v, true);
                    volumeType.GetProperty("sharedProfile", BindingFlags.Instance | BindingFlags.Public)?.SetValue(v, profile);
                    Debug.Log("[Kalpam] bloom on");
                }
                _volume.SetActive(true);
            }
            catch (Exception e)
            {
                Debug.LogWarning("[Kalpam] bloom setup failed: " + e.Message);
            }
        }
    }
}
