using UnityEngine;

namespace UltimaZona
{
    public class Hud : MonoBehaviour
    {
        public MapData map;
        public Transform player;
        float acc, shown, worst;
        int frames;
        float minDt = 999f, maxDt;
        GUIStyle style, small;

        void Update()
        {
            float dt = Time.unscaledDeltaTime;
            acc += dt;
            frames++;
            if (dt > maxDt) maxDt = dt;
            if (acc >= 0.5f)
            {
                shown = frames / acc;
                worst = 1f / Mathf.Max(maxDt, 0.0001f);
                acc = 0f; frames = 0; maxDt = 0f;
            }
            if (Input.GetKeyDown(KeyCode.F2))
            {
                QualitySettings.vSyncCount = QualitySettings.vSyncCount == 0 ? 1 : 0;
            }
        }

        void OnGUI()
        {
            if (style == null)
            {
                style = new GUIStyle(GUI.skin.label) { fontSize = 20, fontStyle = FontStyle.Bold };
                style.normal.textColor = Color.white;
                small = new GUIStyle(style) { fontSize = 14, fontStyle = FontStyle.Normal };
            }
            GUI.Label(new Rect(12, 8, 400, 28), Mathf.RoundToInt(shown) + " FPS  (pior quadro: " + Mathf.RoundToInt(worst) + ")", style);
            string reg = map != null && player != null ? map.RegionAt(player.position.x, player.position.z) : "";
            GUI.Label(new Rect(12, 34, 500, 24), "Região: " + reg, small);
            GUI.Label(new Rect(12, Screen.height - 30, 900, 24), "WASD mover  •  Shift correr  •  Espaço pular  •  Esc soltar o mouse  •  F2 liga/desliga V-Sync", small);
            float cx = Screen.width * 0.5f, cy = Screen.height * 0.5f;
            GUI.color = new Color(1f, 1f, 1f, 0.85f);
            GUI.DrawTexture(new Rect(cx - 1, cy - 8, 2, 16), Texture2D.whiteTexture);
            GUI.DrawTexture(new Rect(cx - 8, cy - 1, 16, 2), Texture2D.whiteTexture);
            GUI.color = Color.white;
        }
    }
}
