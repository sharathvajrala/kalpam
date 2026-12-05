using UnityEditor;

namespace Kalpam.Sanctum.EditorTools
{
    /// Plate textures sized and compressed for phone screens (founder size
    /// fix, 29 Nov 2026): at most 2048 px on the long side, ASTC 8x8 on iOS
    /// and Android, no mipmaps (the plates are drawn close to 1:1 on screen).
    /// Build 28 (bundle audit 2026-12-05): the 8x8 setting existed only on
    /// the unmerged trim branch and, with no committed .meta files and a CI
    /// Library cache keyed without this script, never reached a shipped
    /// build. GetVersion() below forces a reimport whenever this file's
    /// version is bumped, so a future settings change cannot silently
    /// freeze again.
    public class KalpamTextureImport : AssetPostprocessor
    {
        public override uint GetVersion() => 2;

        void OnPreprocessTexture()
        {
            if (!assetPath.Replace('\\', '/').Contains("/Resources/Plates/")) return;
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
                s.format = TextureImporterFormat.ASTC_8x8;
                s.compressionQuality = 50;
                ti.SetPlatformTextureSettings(s);
            }
        }
    }
}
