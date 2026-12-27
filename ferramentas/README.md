# Ferramentas

Scripts que geram texturas, modelos, mapa e sons do jogo. Rodam no Python do Blender, sem abrir a janela:

    blender -b --factory-startup --python gerar_texturas.py
    blender -b --factory-startup --python gerar_modelos.py
    blender -b --factory-startup --python gerar_mapa.py
    blender -b --factory-startup --python gerar_sons.py
    blender -b --factory-startup --python conferir_mapa.py    (procura defeitos no mapa, sem mudar nada)

Cada um grava direto na pasta `viela--beco-32`. Rodar de novo substitui o arquivo gerado, então
edições manuais nesses arquivos se perdem: mude o script ou salve a sua versão com outro nome.
