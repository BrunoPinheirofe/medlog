# 💊 MedLog

**MedLog** é um aplicativo de lembrete de medicação e check-in de saúde mental. Ele foi projetado para ser **100% offline**, empático (sem sistema de "ofensivas" punitivas ou gatilhos de culpa) e focado em evitar erros graves, como esquecimentos ou doses duplas.

---

## ✨ Principais Funcionalidades

- **⏰ Lembretes Confiáveis:** Notificações locais que ajudam o usuário a tomar a medicação na hora certa.
- **🛡️ Prevenção de Dose Dupla:** Avisos e confirmações de segurança caso o usuário tente registrar o mesmo medicamento em um curto espaço de tempo.
- **🧠 Check-in de Saúde Mental:** Diário rápido e registro de efeitos colaterais para acompanhamento diário.
- **📴 100% Offline e Privado:** Todos os dados (remédios, horários, diários) ficam salvos **apenas** no seu dispositivo. Nenhuma informação de saúde vai para a nuvem.
- **🎨 Interface Limpa e Responsiva:** Design baseado em Material 3, com suporte a múltiplos temas (como Dracula e Tokyo Night) e interface totalmente adaptável a qualquer tamanho de tela.

---

## 🛠️ Stack Tecnológica

- **Framework:** [Flutter](https://flutter.dev/)
- **Gerenciamento de Estado:** [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) (BLoC)
- **Banco de Dados Local:** [`sqflite`](https://pub.dev/packages/sqflite) (SQLite com migrations versionadas até v10)
- **Notificações:** [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications)
- **Fotos Locais:** [`image_picker`](https://pub.dev/packages/image_picker) + [`path_provider`](https://pub.dev/packages/path_provider)
- **Temas:** [`flex_color_scheme`](https://pub.dev/packages/flex_color_scheme)

---

## 🏛️ Arquitetura do Projeto

O aplicativo segue o padrão **Feature-First com BLoC e Repositories**, separando o código por funcionalidade com responsabilidades claras:

1. **Views (Apresentação):** Widgets e telas usando `package:material_ui/material_ui.dart`. Consomem estados e disparam eventos.
2. **BLoC (Lógica de Estado):** Utiliza `flutter_bloc` (`Bloc`, `Events`, `States`) para orquestrar regras de negócio e conectar a UI aos Repositories e Services.
3. **Domain (Regras Puras):** Calculadoras testáveis sem dependência de UI (ex.: horários, consumo/alerta de estoque, segurança de dose dupla e estimulante).
4. **Repository (Acesso a Dados):** Camada de persistência local em SQLite (`sqflite`) com migrations versionadas em `AppDatabase`.
5. **Service:** Integração com recursos nativos do dispositivo (ex.: notificações/alarmes, armazenamento local de fotos).

### Estrutura de Pastas

```text
lib/
├── core/                       # Código compartilhado por todo o app
│   ├── database/               # Configuração e migrations do SQLite (v1..v10)
│   ├── layout/                 # Navegação principal (MainLayout)
│   ├── services/               # Alarmes, notificações e roteamento de ações
│   └── theme/                  # Temas claro e escuro
└── features/                   # Módulos do app por funcionalidade
    ├── alarme/                 # Configuração e tela cheia do alarme
    ├── checkin/                # Diário rápido e efeitos colaterais
    ├── configuracoes/          # Alertas críticos e privacidade 100% offline
    ├── doses/                  # Agenda diária, prevenção de dose dupla e estimulante
    ├── historico/              # Linha do tempo simples de doses e check-ins
    └── medicamentos/           # CRUD, estoque, horários e fotos locais
```

---

## 🚀 Como Rodar o Projeto

### Pré-requisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado (versão mais recente recomendada).
- Um dispositivo físico ou emulador (Android/iOS) configurado.

### Passos

1. Clone o repositório:

   ```bash
   git clone https://github.com/BrunoPinheirofe/medlog
   cd medlog
   ```

2. Instale as dependências:

   ```bash
   flutter pub get
   ```

3. Execute o aplicativo:
   ```bash
   flutter run
   ```

---

_Desenvolvido com Flutter 💙_
