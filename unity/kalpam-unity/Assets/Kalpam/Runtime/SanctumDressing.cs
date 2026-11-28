using UnityEngine;

namespace Kalpam.Sanctum
{
    public enum IdolStyle
    {
        /// Ayyappa: seated in utkutikasana with the yogapatta band, chin mudra.
        AyyappaYogapatta,
        /// Any other god until its own sanctum is dressed (Phase B): a seated
        /// figure in padmasana tinted by the pack's colours.
        GenericSeated,
    }

    /// Everything god-specific about a sanctum. The geometry, lighting and
    /// interactions are shared; a dressing only changes the look. New gods
    /// get a dressing entry, never new interaction code.
    public class SanctumDressing
    {
        public string SceneId = "sanctum_generic";
        public IdolStyle Idol = IdolStyle.GenericSeated;

        /// Pathinettam Padi for Ayyappa; a short sopanam elsewhere.
        public int Steps = 5;
        public float StepRise = 0.08f;
        public bool StepLamps = false;

        public Color Primary = MeshKit.Hex("#1B1A3A");
        public Color Accent = MeshKit.Hex("#D4AF37");
        public string ClosingType = "curtains";

        // Frozen UI palette (maroon / gold / ivory).
        public static readonly Color Maroon = MeshKit.Hex("#5E1224");
        public static readonly Color MaroonDeep = MeshKit.Hex("#3A0A14");
        public static readonly Color Ivory = MeshKit.Hex("#FAF5EC");
        public static readonly Color Stone = MeshKit.Hex("#DCCFB4");
        public static readonly Color StoneDark = MeshKit.Hex("#A8987A");
        public static readonly Color Wood = MeshKit.Hex("#3B2416");

        public Color Gold => MeshKit.Gold(Color.Lerp(MeshKit.Hex("#C9A227"), Accent, 0.35f));
        public Color Brass => MeshKit.Gold(MeshKit.Hex("#B8892E"));

        public float PlatformY => Steps * StepRise;

        public static SanctumDressing For(string sceneId, Color? primary = null, Color? accent = null, string closingType = null)
        {
            var d = new SanctumDressing { SceneId = string.IsNullOrEmpty(sceneId) ? "sanctum_generic" : sceneId };
            if (d.SceneId == "sanctum_ayyappa")
            {
                d.Idol = IdolStyle.AyyappaYogapatta;
                d.Steps = 18;
                d.StepRise = 0.06f;
                d.StepLamps = true;
            }
            if (primary.HasValue) d.Primary = primary.Value;
            if (accent.HasValue) d.Accent = accent.Value;
            if (!string.IsNullOrEmpty(closingType)) d.ClosingType = closingType;
            return d;
        }
    }
}
