# 🎢 Não sabote meu parque (Roblox)

Um jogo completo de **Tycoon de Parque de Diversões** para Roblox (**Não sabote meu parque**), escrito em **Luau** com estrutura **Rojo** e arquivo `.rbxlx` pronto para abrir direto no **Roblox Studio**.

## ✨ Funcionalidades incluídas
- **Multiplayer até 4 jogadores**: 4 terrenos (plots) ao redor de uma Praça Central com fonte e calçadas.
- **Droppers, Esteira e Coletor**: 12 atrações e melhorias progressivas (Bilheteria Inicial, Barraca de Pipoca, Algodão-Doce, Esteira Turbo Neon, Carrossel, Pista Bate-Bate, Portal Multiplicador 1.5x, Roda-Gigante, Casa do Terror, Torre de Queda Livre, Mega Montanha-Russa e Castelo Mágico do Parque).
- **Save Automático (`DataStoreService`)**: salva dinheiro, rebirths, construções e upgrades a cada 60 segundos, ao sair do jogo e no `BindToClose`.
- **Loja de Upgrades Permanentes**: Tênis Turbo (velocidade), 2x Dinheiro, Coletor Automático e Passe VIP Dourado.
- **Sistema de Rebirth**: reinicia o parque mantendo seus upgrades da loja em troca de **+50% de multiplicador permanente** cumulativo.
- **HUD Completo**: barra superior de status, notificações animadas, painel da Loja e painel de Rebirth.

## 🚀 Como abrir no Roblox Studio
### Opção 1 — Direto pelo arquivo `.rbxlx` (mais rápido)
1. Baixe o arquivo `NaoSaboteMeuParque.rbxlx`.
2. Dê dois cliques para abrir no **Roblox Studio** e clique em **Play (F5)**!
3. *(Opcional para testar o Save)*: em **Game Settings → Security**, ative **Enable Studio Access to API Services**.

### Opção 2 — Usando Rojo
```bash
rojo serve default.project.json
```
Conecte o plugin do Rojo no Roblox Studio para sincronizar os arquivos de `src/` em tempo real.

## 🛠️ Regerar o `.rbxlx` após editar os scripts
```bash
python3 build_rbxlx.py
```
