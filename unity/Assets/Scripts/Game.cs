using UnityEngine;

namespace UltimaZona
{
    // Ponto de entrada: roda sozinho ao iniciar qualquer cena e monta o jogo inteiro por código.
    public static class Game
    {
        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Boot()
        {
            QualitySettings.vSyncCount = 1;
            Application.targetFrameRate = 60;
            QualitySettings.shadows = ShadowQuality.Disable;
            QualitySettings.antiAliasing = 0;
            QualitySettings.pixelLightCount = 1;
            QualitySettings.anisotropicFiltering = AnisotropicFiltering.Disable;

            MapData map = MapData.Load();
            if (map == null) return;

            GameObject root = new GameObject("UltimaZona");

            // céu, névoa e luz
            Color sky = new Color(0.72f, 0.84f, 0.95f);
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogColor = sky;
            RenderSettings.fogStartDistance = 110f;
            RenderSettings.fogEndDistance = 300f;
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.8f, 0.8f, 0.8f);

            Camera cam = Camera.main;
            if (cam == null)
            {
                GameObject cg = new GameObject("Camera");
                cg.tag = "MainCamera";
                cam = cg.AddComponent<Camera>();
                cg.AddComponent<AudioListener>();
            }
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = sky;
            cam.fieldOfView = 70f;
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 360f;
            cam.allowHDR = false;
            cam.allowMSAA = false;

            WorldBuilder wb = new WorldBuilder();
            wb.Build(map, root.transform);
            Physics.SyncTransforms();

            // jogador
            PointDef sp = map.spawns[Random.Range(0, map.spawns.Count)];
            GameObject pg = new GameObject("Jogador");
            pg.transform.SetParent(root.transform, false);
            pg.AddComponent<CharacterController>();
            PlayerController pc = pg.AddComponent<PlayerController>();
            float y = sp.y + 1f;
            RaycastHit hit;
            if (Physics.Raycast(new Vector3(sp.x, sp.y + 40f, sp.z), Vector3.down, out hit, 120f))
                y = hit.point.y + 0.1f;
            pc.cc_Teleport(new Vector3(sp.x, y, sp.z));
            pc.cam = cam;
            pc.body = SimpleHumanoid.Create(pg.transform, new Color(0.15f, 0.17f, 0.30f), new Color(0.95f, 0.78f, 0.66f), new Color(0.12f, 0.12f, 0.14f));

            Hud hud = root.AddComponent<Hud>();
            hud.map = map;
            hud.player = pg.transform;
        }
    }
}
