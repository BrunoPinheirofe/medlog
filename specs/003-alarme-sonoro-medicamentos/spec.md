# Feature Specification: Alarme sonoro de medicamentos

**Feature Branch**: `003-alarme-sonoro-medicamentos`

**Created**: 2026-10-28

**Status**: Draft

**Input**: User description: "vamos implementar o sistema de alarme dos medicamentos que tocam um som"

## Clarifications

### Session 2026-10-28

- Q: Quantas vezes o usuário pode adiar a mesma dose pelo alarme antes de o app parar de reagendar o alarme para ela? → A: Sem limite — o adiamento está sempre disponível; o alarme persiste até o usuário registrar a dose como tomada ou pular.
- Q: O que deve acontecer quando o alarme toca e o usuário simplesmente ignora (não toca em nada)? → A: Toca por ~60 segundos, para e re-toca automaticamente após ~5 minutos, repetindo esse ciclo até o usuário agir (registrar, adiar, pular ou interagir com a notificação).
- Q: Quando o alarme dispara com o aplicativo aberto em primeiro plano, o que o usuário deve ver além do som? → A: Uma tela de alarme dedicada em tela cheia, substituindo a notificação (que continua valendo para o app em segundo plano).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Alarme toca no horário de cada dose (Priority: P1)

Marta cadastra um medicamento com horário de dose às 08:00 e, mesmo sem abrir o aplicativo, ouve um alarme tocar no horário da dose, acompanhado de uma notificação com o nome do medicamento e a dose. O alarme é o último recurso para que ela não esqueça de tomar o remédio.

**Why this priority**: É o requisito central da feature: no contexto de saúde, perder uma dose por falta de alerta é o maior risco desta funcionalidade. O som resolve o caso de a notificação silenciosa passar despercebida (celular no bolso, notificações silenciadas).

**Independent Test**: Cadastrar um medicamento ativo com horário futuro comum (ex.: 2 minutos à frente), deixar o app em segundo plano e aguardar o horário. O alarme deve tocar e a notificação deve aparecer, sem necessidade das demais stories.

**Acceptance Scenarios**:

1. **Given** um medicamento ativo com dose às 08:00, **When** chega 08:00 com o aplicativo em segundo plano, **Then** um alarme audível toca e uma notificação com o nome do medicamento e a dose é exibida.
2. **Given** um medicamento ativo com dose às 08:00, **When** chega 08:00 com o aplicativo aberto (em primeiro plano), **Then** uma tela de alarme dedicada em tela cheia é exibida com o nome do medicamento, a hora e as ações "Tomei" e "Adiar 15 min", no lugar da notificação.
3. **Given** um medicamento em tratamento temporário cuja data de início/fim não inclui hoje, **When** chega o horário da dose hoje, **Then** nenhum alarme toca para esse medicamento (respeito ao filtro de doses ativas já existente).
4. **Given** uma dose cujo horário foi editado de 08:00 para 09:00, **When** o medicamento é salvo, **Then** o alarme passa a tocar às 09:00 e não toca mais às 08:00.

---

### User Story 2 - Silenciar/adiar o alarme no toque (Priority: P2)

Lucas recebe o alarme da dose de 12:00, mas está em uma reunião. Ele toca na ação "Adiar 15 min" da notificação: o alarme para imediatamente e volta a tocar às 12:15. Se ele registrar a dose como tomada ("Tomei"), o alarme para definitivamente e não volta a tocar para aquela dose. Ao tocar na notificação, o aplicativo abre na tela Hoje.

**Why this priority**: O alarme sem controle de parada transforma-se em ruído insuportável e induz a desligar o som do aparelho por completo (punição, contra o princípio de UX acolhedora). Ação rápida na notificação é o que torna o alarme utilizável no dia a dia.

**Independent Test**: Agendar uma dose minutos à frente, tocar "Adiar 15 min" na notificação e verificar que o som para; aguardar o adiamento e confirmar que o alarme re-toca. Não depende da story 1 além do próprio alarme.

**Acceptance Scenarios**:

1. **Given** um alarme tocando na hora da dose, **When** o usuário toca "Adiar 15 min" na notificação, **Then** o som para imediatamente e um novo alarme toca em 15 minutos para a mesma dose.
2. **Given** um alarme tocando na hora da dose, **When** o usuário toca "Tomei" na notificação, **Then** o som para, a dose é registrada como tomada e nenhum alarme volta a tocar para essa dose.
3. **Given** um alarme tocando, **When** o usuário abre o app pela notificação, **Then** o som para e a tela Hoje é exibida com a dose em destaque.
4. **Given** uma dose adiada duas vezes seguidas, **When** chega o horário do segundo adiamento, **Then** o alarme toca novamente (adiamento repetível).

---

### User Story 3 - Som e horas de silêncio controláveis (Priority: P3)

Cláudia, cuidadora do pai (usuário do app), quer controlar como o alarme se comporta: prévia de teste para conferir que funciona, seletor de som entre opções gentis e opção de desativar o alarme sonoro (mantendo a notificação silenciosa) para quem prefere não ser avisado por som.

**Why this priority**: Dá autonomia e confiança ao usuário final (testar antes de depender do alarme) e respeita perfis que não desejam som; melhora a experiência, mas o app continua seguro sem ela.

**Independent Test**: Abrir as configurações de alarme, tocar em "Testar som" e ouvir a prévia; alternar o alarme sonoro para desligado e confirmar que as doses passam a chamar apenas notificação sem som. Independente das demais stories.

**Acceptance Scenarios**:

1. **Given** as configurações de alarme do app, **When** o usuário toca em "Testar", **Then** o som selecionado toca por alguns segundos como prévia, sem agendar nada.
2. **Given** o usuário escolheu outro som entre as opções disponíveis, **When** o próximo alarme de dose toca, **Then** o som tocado é o selecionado.
3. **Given** o alarme sonoro desativado nas configurações (o estado inicial é ativado), **When** chega o horário de uma dose, **Then** apenas a notificação silenciosa é exibida, sem som.

---

### Edge Cases

- Alarme agendado em horário já passado (ex.: app reaberto depois do horário, dose pendente): o sistema não toca alarme de um horário no passado; a dose apenas fica registrada como pendente na agenda, sem alarme retroativo.
- Doses extras/pontuais: também geram alarme no horário definido.
- Vários medicamentos no mesmo horário: o sistema agrupa em um único alarme no horário compartilhado (com todos os medicamentos na notificação) em vez de tocar em sequência.
- Dispositivo reiniciado: os alarmes sobrevivem à reinicialização (reagendados automaticamente na inicialização do sistema).
- Permissões recusadas (notificação/exato no Android): o app comunica educadamente que o alarme pode não tocar no horário exato, sem bloquear o uso, e orienta a liberar a permissão.
- Data/hora do dispositivo no passado ou adiantado pelo usuário: alarmes avaliam contra a hora do sistema do dispositivo (não há sincronização externa, dado o apêndice offline).
- Fim de tratamento temporário: a dose do último dia ainda dispara alarme; a partir de amanhã nada é agendado.
- Alarme cujo medicamento é excluído/desativado: alarmes daquele medicamento são cancelados imediatamente.


## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: O sistema MUST tocar um alarme audível no horário agendado de cada dose ativa do dia, acompanhado de notificação com nome do medicamento e dose, mesmo quando o aplicativo não estiver aberto.
- **FR-002**: O sistema MUST agendar/adiar/cancelar alarmes automaticamente nas mudanças de agenda: criação, edição, exclusão ou desativação de medicamento e adiação de dose.
- **FR-003**: A notificação do alarme MUST oferecer as ações "Tomei" e "Adiar 15 min"; "Adiar" é repetível e "Tomei" encerra os alarmes daquela dose.
- **FR-004**: O som do alarme MUST parar imediatamente quando o usuário interage com a notificação (qualquer ação ou toque) ou registra a dose dentro do app.
- **FR-005**: O sistema MUST permitir desativar o alarme sonoro nas configurações (mantendo a notificação silenciosa); o estado padrão é ativado.
- **FR-006**: O sistema MUST oferecer seleção de som entre alternativas gentis e uma prévia sonora de teste nas configurações.
- **FR-007**: O sistema MUST reagendar todos os alarmes pendentes após a reinicialização do dispositivo, sem intervenção do usuário.
- **FR-008**: O sistema MUST respeitar as doses realmente ativas na data (medicamento ativo, dentro do intervalo de tratamento e/ou doses extras) ao agendar alarmes, sem alarme para dias fora do tratamento.
- **FR-009**: O sistema MUST agrupar medicamentos com dose no mesmo horário em um único alarme, listando todos os medicamentos daquele horário.
- **FR-010**: O sistema MUST cancelar alarmes de doses já tomadas ou puladas no dia.
- **FR-011**: O sistema MUST solicitar as permissões necessárias do sistema operacional (notificações; alarme exato quando aplicável) no primeiro agendamento, explicando o motivo em linguagem gentil, e degradar educadamente se negadas.
- **FR-012**: Todos os textos de notificação MUST usar linguagem acolhedora, sem tom de cobrança (ex.: "Hora do seu medicamento X" em vez de "Você esqueceu!"), em pt-BR.
- **FR-013**: O sistema MUST operar integralmente offline; nem agenda, nem alarmes, nem som dependem de rede.
- **FR-014**: Quando o alarme é ignorado, o sistema MUST tocar por cerca de 60 segundos, interromper e re-tocar automaticamente após cerca de 5 minutos, repetindo esse ciclo até o usuário agir; ao tocar "Adiar 15 min", o ciclo cede lugar ao adiamento explícito.
- **FR-015**: Quando o alarme dispara com o aplicativo em primeiro plano, o sistema MUST exibir uma tela de alarme dedicada em tela cheia (com medicamento, hora e as ações "Tomei" e "Adiar 15 min") no lugar da notificação; em segundo plano, permanece som + notificação.

### Key Entities *(include if feature involves data)*

- **Dose agendada**: horário previsto (do horário do medicamento ou de dose extra), status (pendente/tomada/adiada/pulada) e quantidade; de onde o alarme deriva a hora de disparo.
- **Configurações de alarme (entidade de dados local)**: som selecionado, alarme sonoro ativado/desativado; persistidas no dispositivo junto às demais preferências locais.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% das doses ativas do dia geram alarme audível no horário agendado, desde que as permissões do sistema estejam concedidas.
- **SC-002**: O alarme dispara no horário agendado com tolerância de até 2 minutos; nenhum alarme dispara mais de 2 minutos fora do horário.
- **SC-003**: Tocar em qualquer ação da notificação ("Tomei", "Adiar") interrompe o som em menos de 3 segundos.
- **SC-004**: Após criar, editar, remover ou desativar um medicamento, os alarmes refletem a nova agenda na sessão sem precisar reiniciar o app.
- **SC-005**: Após reinicialização do dispositivo, os alarmes do dia voltam a funcionar sem que o usuário precise abrir o aplicativo.
- **SC-006**: Em entrevistas de validação com usuários-alvo, a maioria relata que o alarme é útil e educado (sem ansiedade induzida).

## Assumptions

- O aplicativo é monocanal (mobile Android/iOS como alvo primário); builds desktop/web herdam o comportamento que o sistema operacional permitir e não têm requisitos próprios nesta versão.
- Alarmes operam via o mecanismo local de notificações/alarmes do próprio sistema operacional (não via servidor ou rede), alinhado ao princípio offline-first.
- O som utilizável vem de um conjunto pequeno de sons gentis embutidos no app; não há importação de sons próprios nesta versão (fora de escopo).
- Fora de escopo nesta versão: furar o modo "Não Perturbe" (alertas críticos com alarme repetido crescente — item 2.3 do backlog em separado) e lembretes de reposição de estoque (feature 001 já coberta por banner).

## Dependencies

- Agenda de doses já implementada (horários de medicamentos ativos, doses extras, status tomada/adiada/pulada) — fundação desta feature.
- Permissões do sistema operacional: notificações locais e, no Android, alarme exato.
- Serviço de notificações locais ainda não existe no app e será construído junto com esta feature (a notificação silenciosa já atende quando o som está desativado).
