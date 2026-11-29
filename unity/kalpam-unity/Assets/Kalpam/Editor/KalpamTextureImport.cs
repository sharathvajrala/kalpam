using UnityEditor;

namespace Kalpam.Sanctum.EditorTools
{
    /// Plate textures sized and compressed for phone screens (founder size
    /// fix, 29 Nov 2026): at most 2048 px on the long side, ASTC 6x6 on iOS
    /// and Android, no mipmaps (the plates are drawn close to 1:1 on screen).
    public class KalpamTextureImport : AssetPostprocessor
    {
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
                s.format = TextureImporterFormat.ASTC_6x6;
                s.compressionQuality = 50;
                ti.SetPlatformTextureSettings(s);
            }
        }
    }
}
