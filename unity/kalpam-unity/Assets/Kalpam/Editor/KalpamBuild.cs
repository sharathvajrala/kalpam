using System;
using System.IO;
using System.Linq;
using Kalpam.Sanctum;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Kalpam.Sanctum.EditorTools
{
    /// Batch-mode entry points used by CI (.github/workflows/sanctum-unity.yml).
    /// The project is code-first: this script creates the scene and applies
    /// every player setting, then hands over to flutter_embed_unity's exporter
    /// (Assets/FlutterEmbed) which writes android/unityLibrary or
    /// ios/unityLibrary in the shape the Flutter plugin expects.
    ///
    ///   Unity -batchmode -nographics -quit -projectPath unity/kalpam-unity \
    ///     -buildTarget iOS -executeMethod Kalpam.Sanctum.EditorTools.KalpamBuild.ExportForFlutter \
    ///     -exportPath <flutter>/ios/unityLibrary [-kalpamSimulator] [-kalpamX86]
    public static class KalpamBuild
    {
        public const string ScenePath = "Assets/Kalpam/Scenes/Sanctum.unity";

        [MenuItem("Kalpam/Create sanctum scene")]
        public static void CreateScene()
        {
            Directory.CreateDirectory(Path.GetDirectoryName(ScenePath));
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var go = new GameObject(SanctumApp.ObjectName);
            go.AddComponent<SanctumApp>();
            EditorSceneManager.SaveScene(scene, ScenePath);
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
            AssetDatabase.SaveAssets();
            Debug.Log("[Kalpam] Scene written: " + ScenePath);
        }

        static bool HasArg(string a) => Environment.GetCommandLineArgs().Contains(a);

        static string ArgValue(string name)
        {
            var args = Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length - 1; i++)
                if (args[i] == name) return args[i + 1];
            return null;
        }

        static void CommonSettings(NamedBuildTarget nbt)
        {
            PlayerSettings.companyName = "Kalpam";
            PlayerSettings.productName = "Kalpam Sanctum";
            PlayerSettings.SetApplicationIdentifier(nbt, "com.kalpamapp.kalpam.sanctum");
            PlayerSettings.bundleVersion = "1.0.0";
            PlayerSettings.SplashScreen.show = false;
            PlayerSettings.runInBackground = false;
            // Gamma: cheaper on entry-level GPUs and what Kalpam/Baked is tuned for.
            PlayerSettings.colorSpace = ColorSpace.Gamma;
            PlayerSettings.SetScriptingBackend(nbt, ScriptingImplementation.IL2CPP);
            // Size first (founder size fix, 29 Nov 2026): smaller IL2CPP
            // code, more managed stripping (link.xml keeps what is reached
            // by reflection or by message name), unused engine code out.
            PlayerSettings.SetIl2CppCodeGeneration(nbt, Il2CppCodeGeneration.OptimizeSize);
            PlayerSettings.SetIl2CppCompilerConfiguration(nbt, Il2CppCompilerConfiguration.Release);
            PlayerSettings.SetManagedStrippingLevel(nbt, ManagedStrippingLevel.Medium);
            PlayerSettings.stripEngineCode = true;
            PlayerSettings.stripUnusedMeshComponents = true;
            EditorUserBuildSettings.development = false;
            EditorUserBuildSettings.allowDebugging = false;
        }

        /// CI entry point: configure, create the scene, export for Flutter.
        public static void ExportForFlutter()
        {
            var target = EditorUserBuildSettings.activeBuildTarget;
            Debug.Log($"[Kalpam] ExportForFlutter target={target} exportPath={ArgValue("-exportPath")}");
            if (target == BuildTarget.Android)
            {
                var nbt = NamedBuildTarget.Android;
                CommonSettings(nbt);
                var arch = AndroidArchitecture.ARMv7 | AndroidArchitecture.ARM64;
                // x86_64 only for the CI emulator capture build.
                if (HasArg("-kalpamX86")) arch |= AndroidArchitecture.X86_64;
                PlayerSettings.Android.targetArchitectures = arch;
                PlayerSettings.Android.applicationEntry = AndroidApplicationEntry.Activity;
                PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel25;
                PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto;
                PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
                PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { UnityEngine.Rendering.GraphicsDeviceType.OpenGLES3, UnityEngine.Rendering.GraphicsDeviceType.Vulkan });
                EditorUserBuildSettings.exportAsGoogleAndroidProject = true;
                EditorUserBuildSettings.buildAppBundle = false;
            }
            else if (target == BuildTarget.iOS)
            {
                var nbt = NamedBuildTarget.iOS;
                CommonSettings(nbt);
                PlayerSettings.iOS.targetOSVersionString = "15.0";
                PlayerSettings.iOS.sdkVersion = HasArg("-kalpamSimulator") ? iOSSdkVersion.SimulatorSDK : iOSSdkVersion.DeviceSDK;
                if (HasArg("-kalpamSimulator")) PlayerSettings.iOS.simulatorSdkArchitecture = AppleMobileArchitectureSimulator.ARM64;
                PlayerSettings.iOS.appleEnableAutomaticSigning = false;
                PlayerSettings.iOS.appleDeveloperTeamID = "DYPN57T535";
                EditorUserBuildSettings.iOSXcodeBuildConfig = XcodeBuildConfig.Release;
            }
            else
            {
                throw new Exception("[Kalpam] ExportForFlutter needs -buildTarget Android or iOS, got " + target);
            }

            CreateScene();
            AssetDatabase.Refresh();
            ProjectExporterBatchmode.ExportProject();
        }

        /// Desktop showcase build (Linux, Mono) used by CI to record the
        /// sanctum on its own, with -kalpamDemo replaying a Watch Mode pooja.
        public static void BuildLinuxDemo()
        {
            var nbt = NamedBuildTarget.Standalone;
            PlayerSettings.SetScriptingBackend(nbt, ScriptingImplementation.Mono2x);
            PlayerSettings.colorSpace = ColorSpace.Gamma;
            PlayerSettings.SplashScreen.show = false;
            PlayerSettings.fullScreenMode = FullScreenMode.Windowed;
            PlayerSettings.defaultScreenWidth = 600;
            PlayerSettings.defaultScreenHeight = 1200;
            PlayerSettings.resizableWindow = false;
            PlayerSettings.runInBackground = true;
            PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.StandaloneLinux64, false);
            PlayerSettings.SetGraphicsAPIs(BuildTarget.StandaloneLinux64, new[] { UnityEngine.Rendering.GraphicsDeviceType.OpenGLCore });
            CreateScene();
            string output = ArgValue("-kalpamOutput") ?? "Builds/Linux/KalpamSanctum.x86_64";
            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(output)));
            var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
            {
                scenes = new[] { ScenePath },
                target = BuildTarget.StandaloneLinux64,
                locationPathName = output,
                options = BuildOptions.None,
            });
            Debug.Log($"[Kalpam] Linux demo build: {report.summary.result}, {report.summary.totalSize} bytes, {report.summary.totalErrors} errors");
            if (report.summary.result != BuildResult.Succeeded)
                throw new Exception("[Kalpam] Linux demo build failed");
        }
    }
}
