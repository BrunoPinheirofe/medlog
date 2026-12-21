import 'package:material_ui/material_ui.dart';

import '../services/alarme_inapp_service.dart';
import '../widgets/mascote_coruja.dart';
import '../../features/checkin/checkin_page.dart';
import '../../features/configuracoes/views/configuracoes_page.dart';
import '../../features/doses/doses_page.dart';
import '../../features/historico/views/historico_page.dart';
import '../../features/medicamentos/medicamentos_page.dart';
import '../../features/medicamentos/views/cadastro_medicamento_page.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;
  int _medicamentosRefreshKey = 0;
  late int _ultimaRevisaoAgenda = AlarmeInappService.instance.revisaoAgenda;

  @override
  void initState() {
    super.initState();
    AlarmeInappService.instance.addListener(_aoAtualizarAgendaAlarme);
  }

  @override
  void dispose() {
    AlarmeInappService.instance.removeListener(_aoAtualizarAgendaAlarme);
    super.dispose();
  }

  void _aoAtualizarAgendaAlarme() {
    final revisaoAtual = AlarmeInappService.instance.revisaoAgenda;
    if (revisaoAtual != _ultimaRevisaoAgenda && mounted) {
      _ultimaRevisaoAgenda = revisaoAtual;
      setState(() {
        _medicamentosRefreshKey++;
      });
    }
  }

  static const List<String> _titles = [
    'Hoje',
    'Remédios',
    'Check-in',
    'Histórico',
  ];

  Future<void> _abrirNovoMedicamento() async {
    final salvo = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CadastroMedicamentoPage(),
      ),
    );
    if (salvo != null && mounted) {
      setState(() {
        _medicamentosRefreshKey++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DosesPage(
        key: ValueKey('doses_$_medicamentosRefreshKey'),
      ),
      MedicamentosPage(
        key: ValueKey('meds_$_medicamentosRefreshKey'),
        onCadastrarPrimeiro: _abrirNovoMedicamento,
      ),
      const CheckinPage(),
      HistoricoPage(key: ValueKey('hist_$_medicamentosRefreshKey')),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        centerTitle: false,
        actions: [
          IconButton(
            key: const Key('btn_configuracoes'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Configurações',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ConfiguracoesPage(),
                ),
              );
              if (mounted) {
                setState(() {
                  _medicamentosRefreshKey++;
                });
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          pages[_currentIndex],
          MascoteEspiandoOverlay(
            visivel: _currentIndex != 1,
            tamanho: 74,
            margemInferior: 12,
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton.extended(
              key: const Key('fab_novo_remedio'),
              onPressed: _abrirNovoMedicamento,
              label: const Text('Novo remédio'),
              icon: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Hoje',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: 'Remédios',
          ),
          NavigationDestination(
            icon: Icon(Icons.mood_outlined),
            selectedIcon: Icon(Icons.mood),
            label: 'Check-in',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Histórico',
          ),
        ],
      ),
    );
  }
}
