# 📋 Pendências do MVP — MedLog

> Levantamento de funcionalidades pendentes comparando o PRD (`prd_mvp.md`) com o código atual.
> Atualizado em: 2026-12-19 — branch `feature/finalizar-mvp`.

## ✅ O que já está implementado

- Cadastro/edição/exclusão de medicamentos (nome, dosagem, forma, horários, frequência, estoque, instruções).
- Tela **Hoje** com agenda de doses, silenciamento por dose, doses extras (SOS) e registro de tomada/pulada.
- Persistência SQLite com migrations versionadas (`v1` até `v10`) e repositories.
- Filtro de doses por data de início/duração do tratamento (`Medicamento.estaAtivoNaData`).
- Tela de detalhes com swipe para excluir e desfazer.
- Temas light/dark (`core/theme`).

---

## 🔴 Épico 1 — Cadastro e Gestão de Medicamentos

### 1.1 — Fotos da caixa e do comprimido ✅ Concluído
- **Status:** Implementado na branch `feature/finalizar-mvp`.
- **Entregue:**
  - Dependência `image_picker` adicionada ao `pubspec.yaml` e `MedicamentoFotoService` copiando imagens para `<docs>/medicamentos_fotos/` via `path_provider` (100% local).
  - Coluna `foto_comprimido_url` adicionada em `medicamentos` (migração SQLite `v9→v10`), reutilizando `foto_url` para a foto da caixa.
  - UI na etapa 4 do cadastro/edição para adicionar (câmera ou galeria) e remover até 2 fotos locais, além de exibição com preview/zoom na `DetalheMedicamentoPage`.

### 1.2 — Baixa automática de estoque ✅ Concluído (`001-baixa-automatica-estoque`)
- **Status:** Implementado.
- **Entregue:**
  - Calculadora de domínio pura (`estoque_dose_calculator.dart`) que desconta `doseValor` para consumo direto (`ml`, `gotas`, `comprimido`, formas líquidas) e `1.0` para unidades de concentração (`mg`, `mcg`, `g`, `UI`) ou dose omitida.
  - Saldo `estoqueAtual` migrado para `double` (`REAL` no SQLite v4) com coluna `estoque_consumido` em `registros_dose`, garantindo piso `0` na baixa e estorno exato ao desfazer dose agendada, em grupo ou extra/SOS.
  - Exibição formatada em pt-BR (`formatarEstoque`: inteiros sem decimais e frações com vírgula).

### 1.3 — Alerta de estoque baixo ✅ Concluído (`001-low-stock-alert`)
- **Status:** Implementado.
- **Entregue:**
  - Calculadora pura (`calcularAlertasEstoqueBaixo` e `formatarMensagemEstoqueBaixo` em `estoque_dose_calculator.dart`) avaliando medicamentos ativos no dia por limite mínimo (`estoqueAtual <= estoqueMinimo`) e por cobertura restante até `dataFim` em tratamentos temporários (`estoqueAtual < dosesRestantes * quantidadeConsumidaPorDose`), ordenados pela menor folga.
  - Banners acolhedores (`_BannerEstoqueBaixo`) no topo da tela **Hoje** (`doses_page.dart`) exibindo `"Atenção: Restam apenas X [unidade]. Hora de comprar!"` (com singular automático para `1`), atualizados reativamente ao tomar/estornar doses ou repor o estoque.

---

## 🟠 Épico 2 — Alertas Gentis e Seguros

### 2.1 — Notificações locais com botões de ação — ✅ ENTREGUE (feature 003-alarme-sonoro-medicamentos)
- **Status:** implementado em `lib/core/services/` (`NotificationService`, `AlarmeScheduler`, `NotificacaoAcoesRouter`, `AlarmeInappService`) + `lib/features/alarme/`.
- **Entregue:**
  - `NotificationService` com canal `alarme_doses` (`AudioAttributesUsage.alarm`) e agendamento exato (`exactAllowWhileIdle`); fallback `inexactAllowWhileIdle` quando a permissão exata é negada.
  - Permissões Android: `POST_NOTIFICATIONS` runtime, `SCHEDULE_EXACT_ALARM`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED` + receivers do plugin para reagendamento pós-reboot (research R2/R8 — sem `USE_EXACT_ALARM`).
  - Alarme por horário exceto doses tomadas/puladas/silenciadas; reagendamento ao criar/editar/excluir medicamento, ao tocar dose e ao configurar som.
  - Ações na notificação: **"Tomei"** (registra todo o grupo, respeitando a dose dupla) e **"Adiar 15 min"** (repetível, sem limite no app aberto; cadeia no background limitada a ~1 h/12 rodadas — research R3).
  - Tela cheia in-app com som (60 s, re-toque a cada 5 min, sem limite) e sons gentis configuráveis (`padrao`/`suave`/`sino`), pt-BR sem tom de cobrança.

### 2.2 — Prevenção de dose dupla ✅ Concluído
- **Status:** Implementado na branch `feature/finalizar-mvp`.
- **Entregue:**
  - Helpers puros em `lib/features/doses/domain/seguranca_dose_calculator.dart` detectando dose já tomada no mesmo horário ou turno (`manha`, `tarde`, `noite`).
  - Diálogo em destaque vermelho (`showAlertaDoseDuplaDialog`) com a mensagem *"Você já registrou esta dose hoje às HH:mm! Tem certeza?"* exigindo confirmação explícita antes de registrar dose extra (respeitando baixa/estorno de estoque).
  - Acionado tanto pelo menu **"Tomar novamente"** em uma dose já tomada quanto ao tentar registrar dose extra no mesmo horário/turno.

### 2.3 — Alertas críticos (furar "Não Perturbe") ✅ Concluído
- **Status:** Implementado na branch `feature/finalizar-mvp`.
- **Entregue:**
  - Campo `alertas_criticos` persistido em `alarme_config` (migração SQLite `v8→v9`), conectado a `AlarmeConfig`, `AlarmeConfigBloc`, `AlarmeScheduler` e `NotificationService`.
  - Canais Android dedicados com `bypassDnd: true` e permissão `ACCESS_NOTIFICATION_POLICY` no `AndroidManifest.xml`.
  - **Observação de plataforma:** no Android, o usuário precisa autorizar o acesso ao "Não Perturbe" nas configurações do sistema se o aparelho bloquear; no iOS, `critical` alerts exigem entitlement especial da Apple, mantendo `InterruptionLevel.timeSensitive` como alternativa segura.

### 2.4 — Aviso de estimulante à noite ✅ Concluído
- **Status:** Implementado na branch `feature/finalizar-mvp`.
- **Entregue:**
  - Campo `estimulante` (`INTEGER NOT NULL DEFAULT 0`) adicionado em `medicamentos` (migração SQLite `v7→v8`), model `Medicamento`, mappers e `CadastroMedicamentoBloc`.
  - Switch **"Este remédio é estimulante?"** na etapa 4 do cadastro/edição e indicador na tela de detalhes.
  - Ao tentar marcar "Tomei" (ou registrar dose extra) após `17:00`, exibe confirmação: *"Tomar este medicamento agora pode atrapalhar seu sono. Tem certeza?"*.

---

## 🟡 Épico 3 — Check-in (Diário Rápido) — ✅ ENTREGUE

- **Status:** Implementado em `lib/features/checkin/` (`CheckinPage`, `CheckinBloc`, `CheckinRepositorySqflite`, models `Checkin`, `EfeitoColateral`, `MetricasCheckin`) com migração SQLite v5→v6.
- **Entregue:**
  - **3.1 — Medidores visuais rápidos** (< 10 segundos, 1 toque por medidor via emojis/chips acolhedores): Humor, Ansiedade, Foco, Energia, Qualidade do Sono (escala 1 a 5 com suporte a toggle/desmarcar).
  - **3.2 — Efeitos colaterais específicos**: Chips dos sintomas mais comuns (náusea, insônia, boca seca, palpitação, tontura, apatia, dor de cabeça, falta de apetite, sonolência) + botão para adicionar outro sintoma personalizado, cada um com seleção de intensidade (**Leve**, **Médio**, **Forte**).
  - Seletor de data para navegação retroativa e campo de notas do dia livres e opcionais.
  - Tabela `checkins` e `checkin_efeitos_colaterais` persistidas no SQLite com `CASCADE` e suporte a transações atômicas de salvamento.
  - Suíte completa de testes automatizados (migração v5→v6, repositório Sqflite, CheckinBloc e widget tests da `CheckinPage`).

---

## ✅ Telas do MVP concluídas

### 4. Tela de Histórico ✅ Concluído
- Linha do tempo simples (`lib/features/historico/`) em ordem cronológica reversa combinando doses tomadas/puladas/extras e resumo dos check-ins diários (sem gráficos complexos).
- Nova aba **Histórico** no `MainLayout`.

### 5. Tela de Configurações ✅ Concluído
- `ConfiguracoesPage` (`lib/features/configuracoes/views/configuracoes_page.dart`) acessível pelo ícone de engrenagem na AppBar do `MainLayout`.
- Inclui toggle **"Alertas críticos (furar o Não Perturbe)"**, atalho para som/vibração/adiamento do alarme e card claro de privacidade 100% offline.

---

## 💡 Melhorias identificadas (fora do PRD)

- **Navegação de datas na tela Hoje ✅ Concluído** — cabeçalho compacto acima da faixa semanal com seletor livre de data/mês (`showDatePicker`), setas de semana anterior/próxima e atalho rápido **Hoje** quando em outro dia.
- **README atualizado ✅** — agora documenta a arquitetura real (feature-first com BLoC, repositories, SQLite v10 e `image_picker`).

---

## 🚫 Fora do escopo (V2/V3 — confirmado no PRD)

Backend/nuvem, escalonamento de contatos, botão SOS, gráficos complexos/correlações, geração de PDF, biometria, modo cuidador.

---

## 🗺️ Ordem sugerida (Concluída ✅)

1. ~~**Notificações (2.1)** + **dose dupla (2.2)**~~ — ✅ Concluído.
2. ~~**Baixa e alerta de estoque (1.2, 1.3)**~~ — ✅ Concluído.
3. ~~**Check-in (Épico 3)**~~ — ✅ Concluído.
4. ~~**Histórico + Configurações + estimulante/alertas críticos + fotos (1.1)**~~ — ✅ Concluído na branch `feature/finalizar-mvp`.
