import 'dart:async';

import 'package:agent_surface/agent_surface.dart';
import 'package:flutter/material.dart';

import 'branded_step_cards.dart';
import 'creative_headless_view.dart';
import 'demo_steps.dart';
import 'stress_lab_view.dart';

void main() {
  runApp(const AgentSurfaceShowcaseApp());
}

enum _ShowcaseTab { presets, customSteps, headless, stressTest }

final class AgentSurfaceShowcaseApp extends StatefulWidget {
  const AgentSurfaceShowcaseApp({super.key});

  @override
  State<AgentSurfaceShowcaseApp> createState() => _AgentSurfaceShowcaseAppState();
}

final class _AgentSurfaceShowcaseAppState extends State<AgentSurfaceShowcaseApp> {
  final AgentRunController _controller = AgentRunController();
  late final FlightAgentSimulator _simulator = FlightAgentSimulator(_controller);

  _ShowcaseTab _tab = _ShowcaseTab.presets;
  bool _darkMode = true;
  bool _largeFontScale = false;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final agentTheme = _darkMode
        ? AgentSurfaceThemeData.dark(
            accentColor: const Color(0xFF60A5FA),
          ).copyWith(
            surfaceColor: const Color(0xFF111114),
            elevatedSurfaceColor: const Color(0xFF18181B),
            pillBackgroundColor: const Color(0xFF18181B),
            pillForegroundColor: const Color(0xFFFAFAFA),
            borderColor: const Color(0xFF27272A),
          )
        : AgentSurfaceThemeData.light(accentColor: const Color(0xFF18181B));

    final themeData = _darkMode
        ? ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF09090B),
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFFFAFAFA),
              onPrimary: Color(0xFF09090B),
              secondary: Color(0xFF27272A),
              onSecondary: Color(0xFFFAFAFA),
              surface: Color(0xFF09090B),
              onSurface: Color(0xFFFAFAFA),
              onSurfaceVariant: Color(0xFFA1A1AA),
              surfaceContainerLow: Color(0xFF111114),
              surfaceContainerHighest: Color(0xFF18181B),
              outlineVariant: Color(0xFF27272A),
              primaryContainer: Color(0xFF1E293B),
              onPrimaryContainer: Color(0xFF93C5FD),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF09090B),
              surfaceTintColor: Colors.transparent,
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: const Color(0xFF09090B),
              surfaceTintColor: Colors.transparent,
              indicatorColor: const Color(0xFF27272A),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                return IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? const Color(0xFFFAFAFA)
                      : const Color(0xFFA1A1AA),
                );
              }),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                return TextStyle(
                  fontSize: 12,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: states.contains(WidgetState.selected)
                      ? const Color(0xFFFAFAFA)
                      : const Color(0xFFA1A1AA),
                );
              }),
            ),
          )
        : ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorSchemeSeed: const Color(0xFF18181B),
          );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'agent_surface v0.1.0 Showcase',
      theme: themeData,
      // Placing AssistantHost in MaterialApp.builder keeps AssistantPill mounted
      // across pushed routes (system Back interception requires an enclosing
      // ModalRoute or ancestor Router).
      builder: (context, child) {
        final appChild = child ?? const SizedBox.shrink();

        Widget host = _tab == _ShowcaseTab.headless
            ? AgentRunScope(controller: _controller, child: appChild)
            : AssistantHost(
                controller: _controller,
                theme: agentTheme,
                // Sit above the Material 3 NavigationBar (80px height).
                bottomOffset: 84,
                showConnectors: true,
                onRetry: _simulator.runFlightSearch,
                stepBuilder: _tab == _ShowcaseTab.customSteps
                    ? buildCustomStepCard
                    : null,
                sheetFooterBuilder: (context, state, collapse) {
                  if (state.status != AgentRunStatus.completed) return null;
                  return SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: collapse,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('View Best Match · ₹5,420'),
                    ),
                  );
                },
                child: appChild,
              );

        if (_largeFontScale) {
          final mq = MediaQuery.of(context);
          host = MediaQuery(
            data: mq.copyWith(textScaler: const TextScaler.linear(1.4)),
            child: host,
          );
        }

        return host;
      },
      home: _ShowcaseShell(
        tab: _tab,
        darkMode: _darkMode,
        largeFontScale: _largeFontScale,
        controller: _controller,
        simulator: _simulator,
        onTabChanged: (t) => setState(() => _tab = t),
        onToggleTheme: () => setState(() => _darkMode = !_darkMode),
        onToggleLargeFont: () =>
            setState(() => _largeFontScale = !_largeFontScale),
      ),
    );
  }
}

final class _ShowcaseShell extends StatelessWidget {
  const _ShowcaseShell({
    required this.tab,
    required this.darkMode,
    required this.largeFontScale,
    required this.controller,
    required this.simulator,
    required this.onTabChanged,
    required this.onToggleTheme,
    required this.onToggleLargeFont,
  });

  final _ShowcaseTab tab;
  final bool darkMode;
  final bool largeFontScale;
  final AgentRunController controller;
  final FlightAgentSimulator simulator;
  final ValueChanged<_ShowcaseTab> onTabChanged;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLargeFont;

  @override
  Widget build(BuildContext context) {
    final title = switch (tab) {
      _ShowcaseTab.presets => 'Presets',
      _ShowcaseTab.customSteps => 'Custom steps',
      _ShowcaseTab.headless => 'Headless',
      _ShowcaseTab.stressTest => 'Stress test',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle Light / Dark',
            onPressed: onToggleTheme,
            icon: Icon(darkMode ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: switch (tab) {
        _ShowcaseTab.presets || _ShowcaseTab.customSteps => _FlightBrowseTab(
            isCustomSteps: tab == _ShowcaseTab.customSteps,
            onRunSearch: simulator.runFlightSearch,
            onRunFailure: () => simulator.runFlightSearch(simulateError: true),
          ),
        _ShowcaseTab.headless => CreativeHeadlessView(
            controller: controller,
            onRunSearch: simulator.runFlightSearch,
            onRunError: () => simulator.runFlightSearch(simulateError: true),
          ),
        _ShowcaseTab.stressTest => StressTestView(
            controller: controller,
            largeFontScale: largeFontScale,
            onToggleLargeFont: onToggleLargeFont,
            onRunTokenStorm: simulator.runTokenStorm,
            onRunParallelBurst: simulator.runParallelBurst,
            onRunCancelRestart: simulator.runLongHeadlineAndCancelRestart,
          ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (i) => onTabChanged(_ShowcaseTab.values[i]),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.flight_takeoff_outlined),
            selectedIcon: Icon(Icons.flight_takeoff),
            label: 'Presets',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_fix_high_outlined),
            selectedIcon: Icon(Icons.auto_fix_high),
            label: 'Custom steps',
          ),
          NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers),
            label: 'Headless',
          ),
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed),
            label: 'Stress test',
          ),
        ],
      ),
    );
  }
}

final class _FlightBrowseTab extends StatelessWidget {
  const _FlightBrowseTab({
    required this.isCustomSteps,
    required this.onRunSearch,
    required this.onRunFailure,
  });

  final bool isCustomSteps;
  final VoidCallback onRunSearch;
  final VoidCallback onRunFailure;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Thu, 24 Dec · 1 Adult · Non-stop',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    letterSpacing: 0.1,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isCustomSteps
                              ? 'Airline fare assistant'
                              : 'Smart flight search',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton(
                      onPressed: onRunSearch,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Find Best Flight',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: onRunFailure,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Error Demo'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _FlightCard(
          airline: 'IndiGo 6E-2134',
          time: '07:15 → 10:00',
          duration: '2h 45m · Non-stop · T1 → T3',
          price: '₹5,420',
          badge: 'Best Value',
        ),
        const SizedBox(height: 10),
        const _FlightCard(
          airline: 'Akasa Air QP-1352',
          time: '08:10 → 11:00',
          duration: '2h 50m · Non-stop · T1 → T2',
          price: '₹5,890',
        ),
        const SizedBox(height: 10),
        const _FlightCard(
          airline: 'Air India AI-506',
          time: '09:30 → 12:15',
          duration: '2h 45m · Non-stop · T2 → T3',
          price: '₹6,300',
        ),
      ],
    );
  }
}

final class _FlightCard extends StatelessWidget {
  const _FlightCard({
    required this.airline,
    required this.time,
    required this.duration,
    required this.price,
    this.badge,
  });

  final String airline;
  final String time;
  final String duration;
  final String price;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _FlightDetailScreen(
              airline: airline,
              time: time,
              duration: duration,
              price: price,
            ),
          ),
        );
      },
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        airline,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (badge != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(time, style: Theme.of(context).textTheme.bodyMedium),
                  Text(
                    duration,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            Text(
              price,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pushed secondary route where `AssistantPill` persists across navigation
/// and stays above the keyboard when typing.
final class _FlightDetailScreen extends StatelessWidget {
  const _FlightDetailScreen({
    required this.airline,
    required this.time,
    required this.duration,
    required this.price,
  });

  final String airline;
  final String time;
  final String duration;
  final String price;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(airline)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$time · $price',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(duration, style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 12),
                const Text(
                  'Your flight assistant stays active while you review details or add notes.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const TextField(
            decoration: InputDecoration(
              labelText: 'Passenger note or seat preference',
              hintText: 'e.g. Window seat near front, vegan meal',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
