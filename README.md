# 🐾Gatinhos Elementais🐾

---

## Sobre o Jogo

Em **Gatinhos Elementais**, os jogadores assumem o papel de quatro gatos com afinidades elementais (**Água**, **Terra**, **Fogo** e **Ar**). Para superar os obstáculos do cenário, derrotar inimigos e alcançar suas caminhas no final da fase, os jogadores devem cooperar e combinar suas habilidades em reações em cadeia interdependentes.

---

## Mecânicas Principais

### Os Quatro Elementos
- **Gato de Água**: Vira poça líquida para molhar paredes e chãos secos, além de afogar ratinhos inimigos.
- **Gato de Terra**: Transforma-se em bola pesada para quebrar estruturas amolecidas e realizar pancadas descendentes no ar.
- **Gato de Fogo**: Vira fogo vivo para destruir obstáculos inflamáveis, vaporizar poças e acender fogueiras.
- **Gato de Ar**: Dispara rajadas de ar, possui pulo duplo, planagem aérea, dash veloz e aciona botões com animações exclusivas.

### Combos Elementais
- **Água + Fogo = Nuvem de Vapor**: A poça d'água vaporiza e flutua verticalmente, funcionando como um elevador para botões no teto.
- **Água + Ar = Cubo de Gelo**: A água congela, permitindo deslizar em alta velocidade e criar pistas de gelo sobre o chão.
- **Ar + Terra = Super Salto (Mola de Vento)**: O Gato de Ar impulsiona a bola de pedra, permitindo quebrar paredes e chãos reforçados.
- **Ar + Fogo = Propagação de Fogo**: O vento da bola de ar espalha as chamas de obstáculos queimando para alvos distantes.

### Diretor de Dificuldade Dinâmica (Machine Learning)
O jogo conta com um modelo linear que monitora continuamente métricas da partida (mortes, danos recebidos, tempo e frequência de combos) e calibra o desafio em tempo real:
- **Iniciante**: Ratos lentos ($0.65\times$), 4 vidas por gatinho e maior tempo de energia ($7\text{ s}$).
- **Normal**: Ritmo balanceado ($1.0\times$), 3 vidas e $5\text{ s}$ de energia.
- **Avançado**: Ratos velozes ($1.35\times$), 2 vidas e $4.5\text{ s}$ de energia. (Passar uma fase sem morrer promove a equipe para Avançado automaticamente!).

---

## Controles

O jogo suporta **4 jogadores locais** simultâneos ou **2 jogadores com troca de elemento**:

### Modo 4 Jogadores
- Movimentação pelo analógico esquerdo e ativação do poder Y/Triângulo.

### Modo 2 Jogadores
- **Player 1**: Movimentação `WASD`, Poder `E`, **Trocar Elemento: tecla `Q`**
- **Player 2**: Movimentação `Setas`, Poder `Shift`, **Trocar Elemento: tecla `Enter`**

### Modo 2 Jogadores
- **Atalhos rápido**: `F2` alterna para 2 Players e `F4` para 4 Players.

---

## Tecnologias e Arquitetura

- **Engine**: [Godot Engine 4.7](https://godotengine.org/)
- **Resolução Nativa**: $320 \times 180$ (Viewport Canvas Items com filtro Nearest Pixel Art)
- **Câmera Cooperativa Inteligente**: Opera no ciclo de física (`_physics_process`), enquadra o centro da equipe, desconecta jogadores que já chegaram na casinha e abre plano geral de celebração no fim da fase.

---

## Como Executar o Projeto

1. Baixe e instale a [Godot Engine 4.7](https://godotengine.org/download/).
2. Clone este repositório:
   ```bash
   git clone https://github.com/SEU-USUARIO/gatinhos-elementais.git
   ```
3. Abra a Godot Engine, clique em **Importar** e selecione o arquivo.
4. Pressione `F5` para jogar a partir da tela de menu inicial!

---

## Documentação Técnica Detalhada

Para conferir toda a parte técnica do projeto, consulte o arquivo **[Baixar / Visualizar Documentação Técnica em PDF](Documenta%C3%A7%C3%A3o%20T%C3%A9cnica%20-%20ElemenCats.pdf)**.
# ElemenCats
# ElemenCats
