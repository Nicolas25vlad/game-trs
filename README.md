# Traficas Revolution Soccer — Remaster

Versão de Traficas Revolution Soccer para Godot, com partidas, seleção de times e modo Germinare.

## Como jogar

1. Instale o [Godot 4.7](https://godotengine.org/download/) (versão padrão; não é necessária a versão .NET).
2. Clone o repositório:

   ```bash
   git clone https://github.com/Nicolas25vlad/game-trs.git
   cd game-trs
   ```

3. Abra o editor apontando para o projeto e aguarde a importação dos recursos:

   ```bash
   godot --editor --path .
   ```

4. No editor, pressione **F5** para iniciar o projeto. Depois da primeira importação, também é possível executar diretamente:

   ```bash
   godot --path .
   ```

No gerenciador de projetos do Godot, também é possível importar o arquivo `project.godot` e iniciar o jogo pelo editor.

## Controles

Nos menus, use as setas e Enter ou o direcional e o botão de confirmação do controle. Durante a partida, o teclado padrão usa **WASD** para mover, **J** para passe, **K** para chute, **L** para cruzamento, **I** para passe em profundidade, **Shift** para sprint e **Esc** ou **P** para pausa. As demais ações e combinações estão em **Configurações → Controles**.

Para usar o controle virtual no celular, o jogo requer o servidor separado `trs-mobile-device-management` na porta 8080; ele não está incluído neste repositório.

## Músicas no menu

Coloque seus arquivos MP3 em `assets/audio/music/` antes de iniciar o jogo. Eles são selecionados automaticamente após entrar no menu principal. As opções de música ficam em **Configurações**. Os MP3 adicionados nessa pasta são locais e não são enviados ao Git; use apenas arquivos que você tenha autorização para utilizar.

## Testes

Após importar os recursos no editor, execute, por exemplo:

```bash
godot --headless --path . -s res://tests/test_trs_menu.gd
godot --headless --path . -s res://tests/test_trs_simulation.gd
```

## Licenças e referências

O catálogo brasileiro de 2026 vem do projeto original; consulte [`LICENSE`](LICENSE). Licenças e atribuições dos demais recursos estão em [`THIRD_PARTY_LICENSES/`](THIRD_PARTY_LICENSES/). O estado da migração e suas limitações estão em [`PARITY.md`](PARITY.md).

A versão original para navegador continua disponível neste repositório; consulte [README_WEB.md](README_WEB.md).
