# Última Zona — port para Unity (fase 1)

Projeto Unity **2022.3 LTS (2022.3.55f1)**, pipeline Built-in, só código (sem cenas/prefabs à mão).
Ao apertar Play (ou rodar o .exe) o `Game.cs` monta tudo sozinho.

## O que já tem
- Mapa exportado do Godot (`tools/export_map.py` → `Assets/Resources/map.json`): chão por células, estradas, 1098 prédios/blocos com colisão.
- Jogador em 3ª pessoa (WASD, Shift, Espaço, mouse) com os mesmos valores do Godot; boneco provisório de primitivas.
- Contador de FPS (inclui "pior quadro"), F2 liga/desliga V-Sync.
- Malhas mescladas por pedaço de 48 m, sem sombras em tempo real, shader de vértice (3 faixas de luz) → leve para GT 740.

## Ainda NÃO portado (próximas fases)
Peças/prédios texturizados (pecas.glb), personagens com esqueleto e roupas, armas, bots, loot, carros, zona/tempestade, avião, lobby, mobile.

## Abrir no PC
Unity Hub → Add → pasta `unity` → editor 2022.3.55f1. Abra qualquer cena e aperte Play.
(Se quiser uma cena salva: menu *Ultima Zona > Criar cena Main*.)

## Compilar no GitHub
Workflow `Unity (Windows)`. Precisa de licença (a Pessoal é grátis):
1. Actions → *Unity - gerar arquivo de ativação* → Run → baixe o `.alf`.
2. Envie o `.alf` em license.unity3d.com/manual para receber o `.ulf` (o site da Unity pode ter mudado; veja a doc do game-ci "activation").
3. Repo → Settings → Secrets → `UNITY_LICENSE` (conteúdo do .ulf), `UNITY_EMAIL`, `UNITY_PASSWORD`.
4. Rode *Unity (Windows)*; o .exe sai no artefato `UltimaZona-Unity-Windows`.
