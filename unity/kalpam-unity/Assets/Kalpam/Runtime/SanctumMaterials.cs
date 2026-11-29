using UnityEngine;
using UnityEngine.Rendering;

namespace Kalpam.Sanctum
{
    /// The three materials the whole sanctum renders with. Shaders ship in
    /// Resources/KalpamShaders so they are always in the build.
    public static class SanctumMaterials
    {
        static Shader _baked, _glow;

        public static Shader BakedShader => _baked != null ? _baked : (_baked = Load("KalpamShaders/KalpamBaked", "Kalpam/Baked"));
        public static Shader GlowShader => _glow != null ? _glow : (_glow = Load("KalpamShaders/KalpamGlow", "Kalpam/Glow"));

        static Shader Load(string resource, string name)
        {
            var s = Resources.Load<Shader>(resource);
            if (s == null) s = Shader.Find(name);
            if (s == null) Debug.LogError("[Kalpam] Missing shader " + name);
            return s;
        }

        public static Material Baked(string name, bool doubleSided = false)
        {
            var m = new Material(BakedShader) { name = name, enableInstancing = true };
            m.SetFloat("_Cull", doubleSided ? (float)CullMode.Off : (float)CullMode.Back);
            return m;
        }

        /// Additive glow (flames, sparks, lamp halos).
        public static Material Additive(string name, float shape, Color tint)
        {
            var m = new Material(GlowShader) { name = name };
            m.SetFloat("_Shape", shape);
            m.SetColor("_Color", tint);
            m.SetFloat("_SrcBlend", (float)BlendMode.One);
            m.SetFloat("_DstBlend", (float)BlendMode.One);
            m.renderQueue = 3100;
            return m;
        }

        /// Alpha-blended soft particles (smoke, milk, water).
        public static Material Soft(string name, Color tint)
        {
            var m = new Material(GlowShader) { name = name };
            m.SetFloat("_Shape", 0f);
            m.SetColor("_Color", tint);
            m.SetFloat("_SrcBlend", (float)BlendMode.One);
            m.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            m.renderQueue = 3000;
            return m;
        }
    }
}
