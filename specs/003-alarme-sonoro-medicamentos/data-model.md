# Data Model: Alarme sonoro de medicamentos

Data: 2026-10-28 | Feature: 003-alarme-sonoro-medicamentos

## Entidades

### AlarmeConfig (NOVA — tabela `alarme_config`)

Preferências locais do alarme (linha única, `id = 1`).

| Campo       | Tipo    | Regras                                                          |
|-------------|---------|-----------------------------------------------------------------|
| `id`        | int     | constante 1 (singleton)                                         |
| `som`       | TEXT    | id do som embutido (`"padrao"`, `"suave"`, `"sino"`); default `padrao` |
| `habilitado`| INTEGER | 1 = alarme sonoro ativo (default), 0 = apenas notificação sem som|

- **Validações**: `som` ∈ conjunto de assets embutidos; unknown → fallback `padrao`.
- **Ciclo de vida**: criada preenchida com defaults na migração v4→v5; atualizada pela tela de configuração; nunca removida.
- **Relacionamentos**: nenhuma (config independente da agenda).

Sem mudança nas entidades existentes — `medicamentos`, `medicamento_horarios`, `registros_dose` continuam intactos; o motor de alarmes **lê** a agenda ativa via `ScheduleCalculator`/`DoseRepository` e não a modifica.

## State transitions (dose/agenda → alarmes)

| Evento (fontes: doses bloc / medicamentos bloc / app start / boot) | Efeito nos alarmes                                                     |
|---------------------------------------------------------------------|------------------------------------------------------------------------|
| Dose tomada ou pulada (trial)                                       | cancela cadeia do (data, horário) (FR-010)                              |
| Dose extra criada                                                   | agenda alarme no horário informado (edge case)                          |
| Dose extra removida                                                 | cancela alarme do horário                                               |
| Medicamento criado/editado/excluído/desativado                      | re-agenda cadeia completa do dia (FR-002); excluído cancela imediatamente|
| "Adiar 15 min" na notificação/tela                                  | cancela cadeia atual; re-agenda em +15 min com nova cadeia (repetível)   |
| Alarme ignorado (background)                                        | cadeia pré-agendada re-toca a cada +5 min (`timeoutAfter` 60 s, máx. 12) |
| Alarme ignorado (in-app)                                            | Timer re-toca a cada +5 min, sem limite                                 |
| Dispositivo reiniciado                                              | plugin re-agenda pendentes no boot (receiver do manifest)               |
| Config `habilitado=0`                                               | próximos disparos ficam sem som; notificação silenciosa (FR-005)        |
| Config `som` alterado                                               | próximos disparos usam o som escolhido; prévia não agenda nada (FR-006) |

## Dados derivados (não persistidos)

- **Disparo**: `(data ISO, horário HH:mm, medicamentoIds[])` — calculado em memória por `AlarmeCalculator` a partir de medicamentos ativos + horários + doses extras + registros pendentes.
- **Cadeia**: ids de notificação derivados do índice (ex.: `hash(data+horário)+i`), para cancelar toda a cadeia sem tabela própria.
