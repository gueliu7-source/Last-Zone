#if UNITY_EDITOR
using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;

// Chamado pelo GitHub Actions (game-ci): -executeMethod BuildScript.BuildWindows
public static class BuildScript
{
    const string ScenePath = "Assets/Scenes/Main.unity";

    static string Arg(string name, string fallback)
    {
        string[] a = Environment.GetCommandLineArgs();
        for (int i = 0; i < a.Length - 1; i++) if (a[i] == name) return a[i + 1];
        return fallback;
    }

    static void MakeScene()
    {
        Directory.CreateDirectory("Assets/Scenes");
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        EditorSceneManager.SaveScene(scene, ScenePath);
    }

    public static void BuildWindows()
    {
        MakeScene();
        PlayerSettings.companyName = "UltimaZona";
        PlayerSettings.productName = "Ultima Zona";
        PlayerSettings.defaultScreenWidth = 1280;
        PlayerSettings.defaultScreenHeight = 720;
        PlayerSettings.fullScreenMode = UnityEngine.FullScreenMode.Windowed;
        PlayerSettings.SetGraphicsAPIs(BuildTarget.StandaloneWindows64, new[] { UnityEngine.Rendering.GraphicsDeviceType.Direct3D11 });
        string dir = Arg("-customBuildPath", "Build/Windows");
        if (dir.EndsWith(".exe")) dir = Path.GetDirectoryName(dir);
        Directory.CreateDirectory(dir);
        var opts = new BuildPlayerOptions
        {
            scenes = new[] { ScenePath },
            locationPathName = Path.Combine(dir, "UltimaZona.exe"),
            target = BuildTarget.StandaloneWindows64,
            options = BuildOptions.None
        };
        BuildReport rep = BuildPipeline.BuildPlayer(opts);
        if (rep.summary.result != BuildResult.Succeeded) EditorApplication.Exit(1);
    }

    [MenuItem("Ultima Zona/Criar cena Main")]
    public static void CreateScene() { MakeScene(); }
}
#endif
