# Viela: Beco 32

FPS 3D low poly com visual de PlayStation 1, para Windows e Android. Godot 4.7.2, GDScript.

O projeto Godot fica em `viela--beco-32/`. Os geradores de arte e som ficam em `ferramentas/`.

## Estado

| Etapa | Situação |
|---|---|
| 1. Base | Publicada na 0.1.0, aguardando o retorno do Rafael |
| 2. Waves | Pronta na 0.2.0, aguardando o retorno do Rafael |
| 3. Capture | A fazer |
| 4. Multiplayer | A fazer. Já existem: entrada por IP, recusa de versão diferente e queda do host |
| 5. Acabamento | A fazer |

## Como testar

- **Waves:** *Waves: sozinho contra as ondas*. A loja abre com B (ou o botão LOJA) entre as ondas, e a qualquer hora ao lado da vendinha. E abre portões. Enter chama a próxima onda. 1, 2, 3 ou a roda do mouse trocam de arma.
- **Treino:** *Treinar no mapa aberto* tem o mapa todo, dinheiro de sobra e a loja sempre aberta. O Zé Treino anda perto da entrada do beco.
- **Dois aparelhos:** em um, *Abrir sala*. O IP aparece na tela e na pausa. No outro, digite o IP e a porta e escolha *Entrar*. O firewall do Windows pode pedir permissão no PC do host.
- **Toque no PC:** rode com `-- --toque`.
- **Testes automáticos:** `godot --headless --path viela--beco-32 -- --sem-ajustes --treino --roteiro=res://testes/solo.gd`. O roteiro `waves.gd` usa `--waves` no lugar de `--treino`, e com `--fixed-fps 60` antes do `--` termina em segundos. `equilibrio.gd` põe um jogador automático para medir a dificuldade (`--semente=N`). O roteiro `rede.gd` usa dois processos, um com `--host` e outro com `--entrar=127.0.0.1`. `ferramentas/rede_ruim.py` põe atraso e perda entre eles.

## Onde fica cada coisa

| Pasta | Conteúdo |
|---|---|
| `armas/` | `DadosArma` e um `.tres` por arma. Para equilibrar, edite o `.tres` no Inspetor |
| `jogador/` | `jogador.gd` é a simulação em ticks. `visao.gd` e `boneco.gd` são só aparência. `controle.gd` junta teclado, mouse e toque |
| `loja/` | Coletes, melhorias e `catalogo.gd`, a lista do que existe para comprar. Itens novos entram no fim da lista |
| `bots/` | Um `.tres` por inimigo, e `cerebro.gd`, que decide os comandos deles |
| `ondas/` | `waves.tres`: ritmo, dificuldade, mistura de inimigos e recompensas |
| `partida/` | `partida.gd`: host, previsão, fotos do estado, tiros e dano |
| `modos/` | Regras de cada modo, herdando de `Modo`. Rodam só no host |
| `mapas/` | `mapa.gd` é a interface de qualquer mapa, `luz_vertices.gd` calcula a luz |
| `rede/` | `rede.gd` é a sessão. `Transporte` isola a conexão, e hoje só existe `TransporteENet` |
| `visual/` | Shaders e materiais de PS1 |
| `interface/` | Menu, opções, informações na tela e toque |
| `testes/` | Roteiros automáticos, fora das versões publicadas |

## Decisões

- **Renderizador Compatibility (OpenGL ES 3):** é o que tem suporte mais amplo em celulares intermediários. O jogo não usa recurso que exija Vulkan.
- **Luz nos vértices, sem luz em tempo real:** ao abrir o mapa, cada poste calcula por raio quanto ilumina cada vértice. Quebrar uma lâmpada refaz só os pedaços que ela tocava. `mapa.luz_em(ponto)` devolve a luz de um lugar, e a visão dos bots usa esse valor: no escuro eles enxergam bem menos.
- **Cores em espaço gama:** no Compatibility, medimos que `ALBEDO` vai para a tela sem conversão. Não converta para linear nos shaders.
- **Rede:** 60 ticks por segundo. O cliente envia só comandos (`Comando`), prevê o próprio corpo e refaz a previsão se o host discordar. O host envia 30 fotos por segundo. Os outros jogadores aparecem 100 ms no passado, e o host volta no tempo até 400 ms ao julgar um tiro.
- **Simulação sem efeitos:** `Jogador.simular()` não lê teclado nem toca som, porque é repetida nas correções.
- **Bots são jogadores:** têm o mesmo corpo e as mesmas armas e recebem `Comando` de `Cerebro`, só no host. Por isso já aparecem pela rede.
- **Navegação pré-calculada:** `mapas/beco/navegacao.res` é feita com os portões fechados, e cada portão aberto liga os dois lados. Se mudar o mapa, rode `testes/gerar_navegacao.gd`.
- **Colete não protege a cabeça,** e absorve parte do dano até acabar.
- **Jogadores não se empurram,** para a previsão não errar.
- **Mapas por nome:** o modelo traz `Pedaco_*`, `Lampada_*`, `Nasce_*`, `Bot_*`, `Portao_*`, `Loja_*` e colisores com o nome do piso. As regras estão no topo de `ferramentas/gerar_mapa.py`.
- **Pacote Android:** `br.com.addes.vielabeco32`. Não pode mudar depois de publicado.

## Publicar

Suba `config/version` em `viela--beco-32/project.godot`, atualize `NOVIDADES.md` e envie para `main`. O GitHub Actions testa, exporta, assina com a chave dos Secrets `ANDROID_CHAVE_BASE64` e `ANDROID_SENHA` e publica a Release. O `version code` vem do número: 0.1.0 vira 100. Guarde uma cópia da chave fora do GitHub, porque os Secrets não podem ser baixados.

## Próximos passos

1. Ouvir o retorno sobre as etapas 1 e 2: movimento, armas, dificuldade das ondas, legibilidade no escuro e FPS em um celular real com 8 inimigos.
2. Etapa 3: Capture.
