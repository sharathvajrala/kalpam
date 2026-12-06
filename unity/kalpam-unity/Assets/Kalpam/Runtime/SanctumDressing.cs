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
        /// Shiva: Shivalingam on its yoni peetham instead of a figure.
        Lingam,
    }

    public enum Headwear { Kireetam, TallKireetam, HeadCloth, Jata, None }

    /// Everything god-specific about a sanctum. The geometry, lighting and
    /// interactions are shared; a dressing only changes the look. New gods
    /// get a dressing entry, never new interaction code.
    public class SanctumDressing
    {
        public string SceneId = "sanctum_generic";
        /// Deity id from the pack (ayyappa, shiva, sai_baba ...).
        public string God = "generic";
        public IdolStyle Idol = IdolStyle.GenericSeated;
        public Headwear Crown = Headwear.Kireetam;
        /// Idol stone / skin tone, and the waist cloth.
        public Color Skin = MeshKit.Hex("#4A3A30");
        public Color Cloth = MeshKit.Hex("#C2561E");
        /// Fully built sanctum (true only for Ayyappa today) vs re-dressed.
        public bool FullyBuilt;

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

        public static SanctumDressing For(string sceneId, Color? primary = null, Color? accent = null, string closingType = null, string god = null)
        {
            var d = new SanctumDressing { SceneId = string.IsNullOrEmpty(sceneId) ? "sanctum_generic" : sceneId };
            // Padi Pooja happens at Ayyappa's own sannidhanam (his plate set).
            if (d.SceneId == PadiScene.SceneId) god = "ayyappa";
            if (string.IsNullOrEmpty(god))
                god = d.SceneId.StartsWith("sanctum_") ? d.SceneId.Substring(8) : d.SceneId;
            d.God = god;
            switch (god)
            {
                case "ayyappa":
                    d.Idol = IdolStyle.AyyappaYogapatta;
                    d.FullyBuilt = true;
                    d.Steps = 18;
                    d.StepRise = 0.06f;
                    d.StepLamps = true;
                    d.Cloth = MeshKit.Hex("#1E1C3E");
                    break;
                case "shiva":
                    d.Idol = IdolStyle.Lingam;
                    d.Crown = Headwear.None;
                    d.Skin = MeshKit.Hex("#3A3536");
                    break;
                case "ganapathy":
                    d.Skin = MeshKit.Hex("#C9663A"); // sindhura-coated
                    d.Cloth = MeshKit.Hex("#B3122B");
                    break;
                case "hanuman":
                    d.Skin = MeshKit.Hex("#D2552A"); // sindoor
                    d.Cloth = MeshKit.Hex("#E39B1E");
                    break;
                case "venkateswara":
                    d.Crown = Headwear.TallKireetam;
                    d.Skin = MeshKit.Hex("#3B3646");
                    d.Cloth = MeshKit.Hex("#E3B23C"); // pitambaram
                    break;
                case "lakshmi":
                    d.Skin = MeshKit.Hex("#C98C5A");
                    d.Cloth = MeshKit.Hex("#C0245A");
                    break;
                case "durga":
                    d.Skin = MeshKit.Hex("#B8794C");
                    d.Cloth = MeshKit.Hex("#B3122B");
                    break;
                case "subrahmanya":
                    d.Skin = MeshKit.Hex("#3A2E2A");
                    d.Cloth = MeshKit.Hex("#1F5E7A");
                    break;
                case "sai_baba":
                    d.Crown = Headwear.HeadCloth;
                    d.Skin = MeshKit.Hex("#CDB8A0");
                    d.Cloth = MeshKit.Hex("#F3EEE2");
                    break;
                case "surya":
                    d.Skin = MeshKit.Hex("#B07A3E");
                    d.Cloth = MeshKit.Hex("#D9481E");
                    break;
            }
            if (primary.HasValue) d.Primary = primary.Value;
            if (accent.HasValue) d.Accent = accent.Value;
            if (!string.IsNullOrEmpty(closingType)) d.ClosingType = closingType;
            return d;
        }
    }
}
