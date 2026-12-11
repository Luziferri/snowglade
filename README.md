# Snowglade

Neve no Mac: acumula no topo das janelas, abanar uma janela sacode a neve e arrastá-la leva a neve com ela.
Inclui soterrar o ambiente de trabalho, limpa-neve, boneco de neve (⌥ + varrer), guerra de bolas de neve, globo de neve,
geada, Pai Natal com presente (papel de parede secreto), lareira, luzes nas janelas, 12 ícones de pasta,
tempo real (neve/chuva/nevoeiro/trovoada/noite limpa), 11 papéis de parede (8 + 3 secretos) com modo animado,
pausa (15 min / 1 h / até amanhã), 30 fps em bateria, Low Power ou Mac quente, pausa em ecrã inteiro. Sem permissões.

Baseado em [Griswold](https://github.com/chriskearney/griswold) (MIT, © Chris Kearney). Ver `LICENSE`.

## Build
```sh
scripts/build-app.sh 1.0.0 1 build --native   # só Apple silicon (Command Line Tools)
scripts/build-app.sh 1.0.0 1 build            # universal: precisa do Xcode completo
codesign --force --deep -s - build/Snowglade.app
```

## Licenças (venda)
A chave privada fica em `keys/` (não versionar). Gerar a chave de um comprador ou o link do email de boas-vindas:
```sh
swift scripts/license-tool.swift sign comprador@exemplo.com
swift scripts/license-tool.swift link comprador@exemplo.com   # snowglade://activate?key=…
```
Sem licença: neve, acumulação e luzes. Com licença: todos os extras de inverno.

## Ferramentas de desenvolvimento
```sh
.build/release/Griswold --snapshot out.png --surprise plough --lead 2   # bury, snowballFight, globe…
.build/release/Griswold --snapshot out.png --weather storm              # rain, fog, clearNight
.build/release/Griswold --render-art pasta/                             # papéis de parede e ícones
```
