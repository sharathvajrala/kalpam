using UnityEditor;

namespace Kalpam.Sanctum.EditorTools
{
    /// Plate textures sized and compressed for phone screens (founder size
    /// fix, 29 Nov 2026): at most 2048 px on the long side, ASTC on iOS and
    /// Android, no mipmaps (the plates are drawn close to 1:1 on screen).
    /// Build 28 (bundle audit 2026-12-05): the 8x8 setting existed only on
    /// the unmerged trim branch and, with no committed .meta files and a CI
    /// Library cache keyed without this script, never reached a shipped
    /// build. GetVersion() below forces a reimport whenever this file's
    /// version is bumped, so a future settings change cannot silently
    /// freeze again.
    /// F3 (2026-12-05, founder-approved): the large low-detail backdrop
    /// surfaces — walls and the two curtains — compress harder, at ASTC
    /// 12x12; the idol and front plates keep ASTC 8x8. The rule is keyed by
    /// file name here AND recorded in each texture's committed .meta
    /// platform overrides, so the setting survives in version control, not
    /// in any machine's Library cache.
    public class KalpamTextureImport : AssetPostprocessor
    {
        public override uint GetVersion() => 3;

        static bool IsBackdrop(string fileName) =>
            fileName == "walls.png" || fileName == "curtain_l.png" || fileName == "curtain_r.png";

        void OnPreprocessTexture()
        {
            var path = assetPath.Replace('\\', '/');
            if (!path.Contains("/Resources/Plates/")) return;
            var fileName = path.Substring(path.LastIndexOf('/') + 1);
            var format = IsBackdrop(fileName)
                ? TextureImporterFormat.ASTC_12x12
                : TextureImporterFormat.ASTC_8x8;
            var ti = (TextureImporter)assetImporter;
            ti.mipmapEnabled = false;
            ti.maxTextureSize = 2048;
            ti.textureCompression = TextureImporterCompression.Compressed;
            ti.npotScale = TextureImporterNPOTScale.None;
            ti.alphaIsTransparency = true;
            foreach (var platform in new[] { "iPhone", "Android" })
            {
                var s = ti.GetPlatformTextureSettings(platform);
                s.overridden = true;
                s.maxTextureSize = 2048;
                s.format = format;
                s.compressionQuality = 50;
                ti.SetPlatformTextureSettings(s);
            }
        }
    }
}
