# Plano Futuro — Portal da Família e das Crianças (Talento Digital)

Este documento guarda o planejamento completo para uma futura implementação do **Portal da Família e das Crianças** dentro do mesmo aplicativo **Talento Digital**, sem necessidade de criar um segundo aplicativo e sem alterar o fluxo principal do Modo Totem.

---

## 1. Objetivo
Permitir que crianças e responsáveis consultem de forma **100% somente leitura** o saldo de talentos, o histórico recente e os itens disponíveis no **Cantinho da Alegria**, direto pelo navegador (celular dos pais via link/QR Code) ou por um acesso discreto no próprio Totem.

---

## 2. Canais de Acesso (Sem Atrapalhar o Totem)
- **Inicialização padrão (`/`):** continua abrindo **direto no Modo Totem (Zero-Touch)** com zero cliques extras.
- **Rota direta Web (`/#/familia`):** suporte no `MaterialApp` (`onGenerateRoute` / `initialRoute`) para abrir diretamente o `PortalFamiliaScreen` quando o link for compartilhado no WhatsApp da igreja ou via QR Code.
- **Atalho discreto no Totem:** botão opcional no canto superior esquerdo (**"Vitrine / Família"**) para consulta rápida no dispositivo da igreja.

---

## 3. Funcionalidades do `PortalFamiliaScreen`
Tela limpa, responsiva e **100% somente leitura** (sem PIN, sem botões de edição, sem débito/crédito):

1. **Aba "Meu Saldo":**
   - Busca rápida pelo nome da criança, filtro por turma ou aproximação de cartão NFC (quando disponível).
   - Exibição do avatar customizado do aluno e do saldo atual utilizando o `SaldoAnimadoWidget`.
   - Lista somente leitura das últimas movimentações (`ENTRADA` / `SAIDA` com motivo e data).
2. **Aba "Cantinho da Alegria":**
   - Vitrine somente leitura dos produtos cadastrados (`TalentosRepository.listarProdutos`), exibindo foto/ícone, nome, preço em talentos e status (disponível / esgotado).
   - **Selo motivador inteligente:** caso uma criança esteja selecionada na aba "Meu Saldo", cada item exibe automaticamente:
     - `"Já dá pra pegar! ✨"` se `saldoTalentos >= valorTalentos`
     - `"Faltam X T"` caso contrário.

---

## 4. Segurança e Arquitetura
- **Somente leitura:** nenhuma operação de escrita (`adicionarTalentos`, `processarVenda`, edição de cadastro) é exposta ou importada no `PortalFamiliaScreen`.
- **Reuso total:** consome o mesmo `TalentosRepository` já existente (Firestore offline-first na Web/Android e SQLite fallback no desktop).
- **Performance:** utiliza `SliverGrid` / `ListView.builder` e `ImageHelperService.decodeBase64Cached` para manter fluidez em celulares modestos.
