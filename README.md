# Viela: Beco 32

FPS 3D low poly com visual de PlayStation 1, para Windows e Android. Godot 4.7.2, GDScript.

O projeto Godot fica em `viela--beco-32/`. Os geradores de arte e som ficam em `ferramentas/`.

## Estado

| Etapa | Situação |
|---|---|
| 1. Base | Publicada na 0.1.0, aguardando o retorno do Rafael |
| 2. Waves | Publicada na 0.2.0, aguardando o retorno do Rafael |
| 3. Capture | Publicada na 0.3.0, aguardando o retorno do Rafael |
| 4. Multiplayer | Publicada na 0.4.0 |
| 5. Acabamento | Começou na 0.4.1, com o polimento do mapa. Faltam sons finais, equilíbrio e FPS em celular real |

## Como testar

- **Waves:** *Waves: sozinho contra as ondas*. A loja abre com B (ou o botão LOJA) entre as ondas, e a qualquer hora ao lado da vendinha. E abre portões. Enter chama a próxima onda. 1, 2, 3 ou a roda do mouse trocam de arma.
- **Capture:** ache os reféns nos lugares indicados no alto da tela, solte com E e leve até o círculo verde do Largo. F manda esperar ou seguir. E nas caixas de luz apaga o setor. Ctrl agacha, e a faca elimina em silêncio quem não percebeu você.
- **Treino:** *Treinar no mapa aberto* tem o mapa todo, dinheiro de sobra e a loja sempre aberta. O Zé Treino anda perto da entrada do beco.
- **Com amigos:** *Jogar com amigos*. Em um aparelho, *Abrir sala*: o host escolhe modo, meta, tempo e dificuldade e começa. Nos outros, a sala aparece na lista, ou entre pelo IP. Windows com Android pede *Multiplataforma* ligada nos dois lados. Tab ou PLACAR mostra a tabela. O firewall do Windows pode pedir permissão no PC do host.
- **Casas:** cinco casas têm interior: a de tijolo (com escada até a laje), a amarela, a verde (do beco até a Rua de Cima), a azul e o vestiário do Campinho. As portas abrem quando alguém anda na direção delas, e correndo elas batem. E fecha ou abre.
- **Caixas de energia:** E desliga e liga a luz do setor, em todos os modos. No Waves, a luz volta no começo de cada onda.
- **Toque no PC:** rode com `-- --toque`.
- **Testes automáticos:** `godot --headless --path viela--beco-32 -- --sem-ajustes --treino --roteiro=res://testes/solo.gd`. Os roteiros `waves.gd` e `capture.gd` usam `--waves` e `--capture` no lugar de `--treino`, e com `--fixed-fps 60` antes do `--` terminam em segundos. `escadas.gd` sobe e desce todas as escadas procurando trancos, e `casas.gd` confere portas, casas e caixas de energia (os dois com `--treino`). `bots_presos.gd` (com `--waves`) procura inimigos presos em quinas. `equilibrio.gd` põe um jogador automático para medir a dificuldade (`--semente=N`). O roteiro `rede.gd` usa dois processos, um com `--host --modo=livre` e outro com `--entrar=127.0.0.1`. `salas.gd` usa três, com `--papel=host`, `a` e `b`. `ferramentas/rede_ruim.py` põe atraso e perda entre eles.
- **Depois de mudar o mapa:** rode `gerar_mapa.py`, `conferir_mapa.py` e `testes/gerar_navegacao.gd`, nessa ordem. O `conferir_mapa.py` olha de todos os lugares onde dá para pisar e acusa parede vista pelas costas, buraco, faces no mesmo plano, casas atravessadas, parede sem colisão e objeto solto no ar. As medidas em `gerar_mapa.py` são de uma planta reta, e `malha.Torto` curva tudo no fim. Nos roteiros, `lugar(x, y, z)` faz a mesma conta.

## Onde fica cada coisa

| Pasta | Conteúdo |
|---|---|
| `armas/` | `DadosArma` e um `.tres` por arma. Para equilibrar, edite o `.tres` no Inspetor |
| `jogador/` | `jogador.gd` é a simulação em ticks. `visao.gd` e `boneco.gd` são só aparência. `controle.gd` junta teclado, mouse e toque |
| `loja/` | Coletes, melhorias e `catalogo.gd`, a lista do que existe para comprar. Itens novos entram no fim da lista |
| `bots/` | Um `.tres` por inimigo, e os cérebros: `cerebro.gd` (luta), `cerebro_vigia.gd` (patrulha, suspeita, busca e combate) e `cerebro_refem.gd` |
| `ondas/` | `waves.tres`: ritmo, dificuldade, mistura de inimigos e recompensas |
| `resgate/` | `capture.tres`: inimigos, alcance da visão e de cada barulho, bônus |
| `disputa/` | `disputa.tres`: dinheiro, tempos e dificuldade de Player vs Player e Player vs Bots |
| `partida/` | `partida.gd`: host, previsão, fotos do estado, tiros e dano |
| `modos/` | Regras de cada modo, herdando de `Modo`. Rodam só no host |
| `mapas/` | `mapa.gd` é a interface de qualquer mapa, `luz_vertices.gd` calcula a luz |
| `rede/` | `rede.gd` é a sessão e a sala, `busca.gd` acha salas na rede local. `Transporte` isola a conexão, e hoje só existe `TransporteENet` |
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
- **Testes no pacote exportado:** o workflow roda os roteiros em um pacote exportado. Na 0.2.0, uma lista com valor inicial `[]` sumia só na exportação, e os testes no projeto não viam.
- **Sala:** `Rede.sala` é o que todos sabem: regras, jogadores e se há partida. O host muda e reenvia tudo. A partida nasce e morre dentro da sala, sem reconectar.
- **PvP igual para todos:** mesmo dinheiro, loja só nos segundos depois de nascer e em qualquer lugar, e a arma comprada se perde ao cair. Nomes de inimigos não aparecem.
- **Busca de salas:** quem procura pergunta por broadcast na porta 24533 e o host responde direto. Só o host precisa de permissão no firewall.
- **Dados de regra em `static var`, não `const`:** o GDScript copia os números de um `const` ao compilar.
- **Energia por setor:** cada lâmpada tem um setor no nome, e a caixa do setor apaga todas de uma vez. A visão dos inimigos usa a mesma luz que aparece na tela.
- **Humor dos bots:** um byte do estado diz se ele patrulha, suspeita, busca ou combate, e o que o refém faz. É o que a tela mostra, também para clientes.
- **Colete não protege a cabeça,** e absorve parte do dano até acabar.
- **Jogadores não se empurram,** para a previsão não errar.
- **Mapas por nome:** o modelo traz `Pedaco_*`, `Lampada_*`, `Nasce_*`, `Bot_*`, `Portao_*`, `Loja_*`, `Caixa_*`, `Refem_*`, `Ronda_*`, `Extracao_*` e colisores com o nome do piso. As regras estão no topo de `ferramentas/gerar_mapa.py`.
- **Pacote Android:** `br.com.addes.vielabeco32`. Não pode mudar depois de publicado.

## Publicar

Suba `config/version` em `viela--beco-32/project.godot`, atualize `NOVIDADES.md` e envie para `main`. O GitHub Actions testa, exporta, assina com a chave dos Secrets `ANDROID_CHAVE_BASE64` e `ANDROID_SENHA` e publica a Release. O `version code` vem do número: 0.1.0 vira 100. Guarde uma cópia da chave fora do GitHub, porque os Secrets não podem ser baixados.

## Próximos passos

1. Ouvir o retorno sobre as etapas 1 a 4: movimento, armas, dificuldade, legibilidade no escuro, uma partida pelo Radmin VPN e FPS em um celular real.
2. Etapa 5: sons finais, menus, desempenho e equilíbrio.
3. Depois: mapa inspirado na rua do Rafael e online entre amigos, como outra classe de `Transporte`.
