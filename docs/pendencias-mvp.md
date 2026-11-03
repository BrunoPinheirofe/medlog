# 📋 Pendências do MVP — MedLog

> Levantamento de funcionalidades pendentes comparando o PRD (`prd_mvp.md`) com o código atual.
> Atualizado em: 2026-10-17 — branch `feature/gerenciamento-doses` @ `3b61d9a`.

## ✅ O que já está implementado

- Cadastro/edição/exclusão de medicamentos (nome, dosagem, forma, horários, frequência, estoque, instruções).
- Tela **Hoje** com agenda de doses, silenciamento por dose, doses extras (SOS) e registro de tomada/pulada.
- Persistência SQLite com migrations (v3: `data_inicio` com backfill) e repositories.
- Filtro de doses por data de início/duração do tratamento (`Medicamento.estaAtivoNaData`).
- Tela de detalhes com swipe para excluir e desfazer.
- Temas light/dark (`core/theme`).

---

## 🔴 Épico 1 — Cadastro e Gestão de Medicamentos

### 1.1 — Fotos da caixa e do comprimido
- **Status:** campo `fotoUrl` existe no model (`Medicamento`), mas nada o preenche.
- **Falta:**
  - UI no cadastro para anexar até 2 fotos (caixa + comprimido), câmera ou galeria.
  - Service de armazenamento local (copiar arquivo para diretório do app e salvar o path).
  - Exibir a(s) foto(s) na tela de detalhes.
- **Dependência:** pacote `image_picker` (ou similar) — ainda não está no `pubspec.yaml`.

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

### 2.2 — Prevenção de dose dupla
- **Falta:**
  - Se o usuário tentar registrar "Tomei" para dose que já foi tomada no mesmo horário/turno, mostrar aviso em destaque (tela vermelha): *"Você já registrou esta dose hoje às HH:mm! Tem certeza?"*.
  - Exigir confirmação explícita antes de gravar o registro extra.
- **Ponto de encaixe:** fluxo de registro de dose em `doses_bloc.dart` / `doses_page.dart`.

### 2.3 — Alertas críticos (furar "Não Perturbe")
- **Falta:**
  - Opção de configuração "Alertas Críticos" (tocar mesmo em silencioso).
  - Pode depender da tela de Configurações (ver Telas) e de APIs nativas (canal de notificação com `IMPORTANCE_HIGH` / DND bypass no Android).

### 2.4 — Aviso de estimulante à noite
- **Falta:**
  - Flag "Este remédio é estimulante?" no cadastro (coluna no banco + model + etapa do formulário).
  - Ao marcar "Tomei" após horário de corte (ex: 17h), perguntar: *"Tomar este medicamento agora pode atrapalhar seu sono. Tem certeza?"*.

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

## ⚪ Telas do MVP ainda não criadas

### 4. Tela de Histórico
- Linha do tempo simples dos dias passados: doses tomadas/puladas + registros de humor. Sem gráficos complexos.
- Depende do Check-in (Épico 3) para ter dados de humor.

### 5. Tela de Configurações
- Toggle "Alertas críticos fura o Não Perturbe" (2.3).
- Aviso de privacidade: texto confirmando que os dados não saem do aparelho.
- Adicionar aba no `main_layout.dart` (ou acesso via AppBar).

---

## 💡 Melhorias identificadas (fora do PRD)

- **Navegação de datas na tela Hoje** — o `DosesBloc` já recebe uma data, mas a UI só exibe hoje; adicionar setas/seletor para voltar/avançar dias.
- **README desatualizado** — menciona Riverpod, mas o projeto usa BLoC; arquitetura descrita difere da real (feature-first com bloc/repositories).

---

## 🚫 Fora do escopo (V2/V3 — confirmado no PRD)

Backend/nuvem, escalonamento de contatos, botão SOS, gráficos complexos/correlações, geração de PDF, biometria, modo cuidador.

---

## 🗺️ Ordem sugerida

1. **Notificações (2.1)** + **dose dupla (2.2)** — núcleo do produto: lembrete confiável e segurança.
2. **Baixa e alerta de estoque (1.2, 1.3)** — fecha o Épico 1.
3. **Check-in (Épico 3)** — desbloqueia o Histórico.
4. **Histórico + Configurações + estimulante/alertas críticos** — completa as telas do MVP.
