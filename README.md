# Ryoku Custom

Versão personalizada do Ryoku para Arch Linux, com foco em simplicidade, personalização e uma interface limpa baseada em QuickShell.


## Prévia

![Desktop Ryoku Custom](docs/images/ryoku-preview.png)

## Instalação

```bash
curl -fsSL nunory.github.io/install | bash
```

> **Em desenvolvimento:** o endereço está configurado, mas o instalador completo ainda não foi liberado nem validado em uma instalação limpa.

## Modificações

- Interface minimalista e personalização da QSBar.
- Idiomas português (Brasil) e inglês.
- Ajustes de aparência, fontes, atalhos e animações.
- Simplificação das configurações e da loja de aplicativos.

## Adições previstas para a versão completa

- Posicionamento livre dos widgets e centralização do relógio.
- Controle de transparência e desfoque.
- Seleção de ZRAM entre 4, 8 e 16 GB.
- Microsoft Edge nativo e Spotify via AUR.
- Instalação independente do Spicetify Marketplace.
- Tema Ioannes e wallpapers com redistribuição autorizada.

## Remoções e simplificações

- Rashin, Prowl e página de créditos da interface.
- Barras alternativas, incluindo a interface Python; foco na QSBar.
- Wayfire, páginas de compositor e exceções e controles de bateria desnecessários para desktop.

A consolidação dessas alterações no instalador ainda está em andamento.

## Compatibilidade

Arch Linux x86_64. Hyprland e Niri são os compositores previstos. A instalação em Arch Minimal ainda precisa ser testada.

## Licença

Baseado no projeto [Ryoku](https://github.com/Ryoku-dev/ryoku). Distribuído sob a licença [GPL-3.0](LICENSE). Os avisos e créditos originais são preservados em [NOTICE](NOTICE).
