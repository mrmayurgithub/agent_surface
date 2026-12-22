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

const Color _darkCanvas = Color(0xFF07070A);
const Color _darkCard = Color(0xFF111116);
const Color _darkRaised = Color(0xFF15151B);
const Color _darkBorder = Color(0xFF1A1A22);
const Color _darkInk = Color(0xFFFAFAFA);
const Color _darkMuted = Color(0xFFA1A1AA);
const Color _blue = Color(0xFF60A5FA);
const Color _green = Color(0xFF34D399);

const Color _lightCanvas = Color(0xFFF8F9FA);
const Color _lightCard = Color(0xFFFFFFFF);
const Color _lightRaised = Color(0xFFF4F4F5);
const Color _lightBorder = Color(0xFFE4E4E7);
const Color _lightInk = Color(0xFF09090B);
const Color _lightMuted = Color(0xFF52525B);

enum _ShowcaseTab { presets, customSteps, headless, stressTest }

final class AgentSurfaceShowcaseApp extends StatefulWidget {
  const AgentSurfaceShowcaseApp({super.key});

  @override
  State<AgentSurfaceShowcaseApp> createState() =>
      _AgentSurfaceShowcaseAppState();
}

final class _AgentSurfaceShowcaseAppState
    extends State<AgentSurfaceShowcaseApp> {
  final AgentRunController _controller = AgentRunController();
  late final FlightAgentSimulator _simulator = FlightAgentSimulator(
    _controller,
  );

  _ShowcaseTab _tab = _ShowcaseTab.presets;
  bool _darkMode = true;
  bool _largeFontScale = false;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  AgentSurfaceThemeData get _agentTheme {
    final isDark = _darkMode;
    final surface = isDark ? _darkCard : _lightCard;
    final raised = isDark ? _darkRaised : _lightRaised;
    final border = isDark ? _darkBorder : _lightBorder;
    final pillBackground = isDark ? _darkRaised : _lightInk;
    final pillForeground = isDark ? _darkInk : _lightCard;

    final base = isDark
        ? AgentSurfaceThemeData.dark(accentColor: _blue)
        : AgentSurfaceThemeData.light(accentColor: const Color(0xFF2563EB));

    return base.copyWith(
      surfaceColor: surface,
      elevatedSurfaceColor: raised,
      pillBackgroundColor: pillBackground,
      pillForegroundColor: pillForeground,
      borderColor: border,
      textPrimaryColor: isDark ? _darkInk : _lightInk,
      textSecondaryColor: isDark ? _darkMuted : _lightMuted,
      textMutedColor: isDark ? const Color(0xFF71717A) : const Color(0xFF71717A),
      accentColor: isDark ? _blue : const Color(0xFF2563EB),
      successColor: isDark ? _green : const Color(0xFF059669),
      errorColor: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      warningColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      pillRadius: 999,
      sheetRadius: 28,
      cardRadius: 16,
      pillDecoration: BoxDecoration(
        color: pillBackground,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      sheetDecoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: border),
          left: BorderSide(color: border),
          right: BorderSide(color: border),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
            blurRadius: 32,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      strings: const AgentSurfaceStrings(agentActivity: 'Flight agent'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = _buildThemeData(
      brightness: _darkMode ? Brightness.dark : Brightness.light,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'agent_surface showcase',
      theme: themeData,
      // Keeping AssistantHost in MaterialApp.builder keeps AssistantPill
      // mounted across pushed routes and above the soft keyboard.
      builder: (context, child) {
        final appChild = child ?? const SizedBox.shrink();

        Widget host = _tab == _ShowcaseTab.headless
            ? AgentRunScope(controller: _controller, child: appChild)
            : AssistantHost(
                controller: _controller,
                theme: _agentTheme,
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                // Clear the 72px NavigationBar and its top hairline.
                bottomOffset: 84,
                sheetMaxHeightFactor: 0.72,
                showConnectors: true,
                onRetry: _simulator.retryFlightSearch,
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

ThemeData _buildThemeData({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final scheme = isDark ? _darkScheme : _lightScheme;
  final canvas = isDark ? _darkCanvas : _lightCanvas;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
  );
  final source = base.textTheme;
  final textTheme = source
      .copyWith(
        headlineSmall: source.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.9,
        ),
        titleLarge: source.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        titleMedium: source.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
        titleSmall: source.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
        bodyLarge: source.bodyLarge?.copyWith(height: 1.45),
        bodyMedium: source.bodyMedium?.copyWith(height: 1.45),
        bodySmall: source.bodySmall?.copyWith(height: 1.4),
        labelLarge: source.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        labelSmall: source.labelSmall?.copyWith(letterSpacing: 0.6),
      )
      .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: scheme.outlineVariant),
  );

  return base.copyWith(
    scaffoldBackgroundColor: canvas,
    canvasColor: canvas,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      leadingWidth: 64,
      titleSpacing: 2,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 20),
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: scheme.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.surfaceContainerHighest,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
        return IconThemeData(
          size: 21,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          letterSpacing: 0.1,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.secondary, width: 1.4),
      ),
      labelStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
      floatingLabelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: scheme.secondary,
      ),
      hintStyle: TextStyle(
        fontSize: 13,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
      helperStyle: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.onSurface,
        textStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );
}

const ColorScheme _darkScheme = ColorScheme.dark(
  primary: _darkInk,
  onPrimary: Color(0xFF09090B),
  secondary: _blue,
  onSecondary: Color(0xFF06121F),
  tertiary: _green,
  onTertiary: Color(0xFF04140D),
  surface: _darkCard,
  onSurface: _darkInk,
  onSurfaceVariant: _darkMuted,
  surfaceContainerLowest: _darkCanvas,
  surfaceContainerLow: Color(0xFF0D0D12),
  surfaceContainer: _darkCard,
  surfaceContainerHigh: _darkRaised,
  surfaceContainerHighest: Color(0xFF1A1A22),
  outline: Color(0xFF2A2A33),
  outlineVariant: _darkBorder,
  error: Color(0xFFF87171),
  onError: Color(0xFF1A0505),
  primaryContainer: Color(0xFF1C2530),
  onPrimaryContainer: Color(0xFFBFDBFE),
  secondaryContainer: Color(0xFF16283D),
  onSecondaryContainer: Color(0xFFBFDBFE),
  tertiaryContainer: Color(0xFF10281F),
  onTertiaryContainer: Color(0xFFA7F3D0),
);

const ColorScheme _lightScheme = ColorScheme.light(
  primary: _lightInk,
  onPrimary: Color(0xFFFFFFFF),
  secondary: Color(0xFF2563EB),
  onSecondary: Color(0xFFFFFFFF),
  tertiary: Color(0xFF059669),
  onTertiary: Color(0xFFFFFFFF),
  surface: _lightCard,
  onSurface: _lightInk,
  onSurfaceVariant: _lightMuted,
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: _lightCanvas,
  surfaceContainer: _lightCard,
  surfaceContainerHigh: _lightRaised,
  surfaceContainerHighest: Color(0xFFEFEFF1),
  outline: Color(0xFFD4D4D8),
  outlineVariant: _lightBorder,
  error: Color(0xFFDC2626),
  onError: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFEFF6FF),
  onPrimaryContainer: Color(0xFF1D4ED8),
  secondaryContainer: Color(0xFFEFF6FF),
  onSecondaryContainer: Color(0xFF1D4ED8),
  tertiaryContainer: Color(0xFFECFDF5),
  onTertiaryContainer: Color(0xFF047857),
);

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
    final cs = Theme.of(context).colorScheme;
    final title = switch (tab) {
      _ShowcaseTab.presets => 'Presets',
      _ShowcaseTab.customSteps => 'Custom steps',
      _ShowcaseTab.headless => 'Headless',
      _ShowcaseTab.stressTest => 'Stress test',
    };

    return Scaffold(
      appBar: AppBar(
        leading: const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 20),
            child: SizedBox(width: 32, height: 32, child: _BrandMark()),
          ),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _ThemeToggle(darkMode: darkMode, onTap: onToggleTheme),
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
            onRetry: simulator.retryFlightSearch,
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
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: NavigationBar(
          selectedIndex: tab.index,
          onDestinationSelected: (i) => onTabChanged(_ShowcaseTab.values[i]),
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.flight_takeoff_outlined),
              selectedIcon: Icon(Icons.flight_takeoff),
              label: 'Presets',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune),
              label: 'Custom steps',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'Headless',
            ),
            NavigationDestination(
              icon: Icon(Icons.speed_outlined),
              selectedIcon: Icon(Icons.speed),
              label: 'Stress test',
            ),
          ],
        ),
      ),
    );
  }
}

final class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[cs.secondary, cs.tertiary],
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: cs.secondary.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        Icons.near_me_rounded,
        size: 17,
        color: isDark ? const Color(0xFF06121F) : Colors.white,
      ),
    );
  }
}

final class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.darkMode, required this.onTap});

  final bool darkMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Switch theme',
      child: Material(
        color: cs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: cs.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              darkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 17,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

final class _FlightOffer {
  const _FlightOffer({
    required this.airline,
    required this.code,
    required this.fromCode,
    required this.fromCity,
    required this.fromTerminal,
    required this.toCode,
    required this.toCity,
    required this.toTerminal,
    required this.depart,
    required this.arrive,
    required this.duration,
    required this.price,
    required this.onTime,
    this.badge,
  });

  final String airline;
  final String code;
  final String fromCode;
  final String fromCity;
  final String fromTerminal;
  final String toCode;
  final String toCity;
  final String toTerminal;
  final String depart;
  final String arrive;
  final String duration;
  final int price;
  final int onTime;
  final String? badge;

  String get monogram => code.split('-').first;
}

const List<_FlightOffer> _offers = <_FlightOffer>[
  _FlightOffer(
    airline: 'IndiGo',
    code: '6E-2134',
    fromCode: 'BLR',
    fromCity: 'Bengaluru',
    fromTerminal: 'T1',
    toCode: 'DEL',
    toCity: 'New Delhi',
    toTerminal: 'T3',
    depart: '07:15',
    arrive: '10:00',
    duration: '2h 45m',
    price: 5420,
    onTime: 94,
    badge: 'Best value',
  ),
  _FlightOffer(
    airline: 'Akasa Air',
    code: 'QP-1352',
    fromCode: 'BLR',
    fromCity: 'Bengaluru',
    fromTerminal: 'T1',
    toCode: 'DEL',
    toCity: 'New Delhi',
    toTerminal: 'T2',
    depart: '08:10',
    arrive: '11:00',
    duration: '2h 50m',
    price: 5890,
    onTime: 88,
  ),
  _FlightOffer(
    airline: 'Air India',
    code: 'AI-506',
    fromCode: 'BLR',
    fromCity: 'Bengaluru',
    fromTerminal: 'T2',
    toCode: 'DEL',
    toCity: 'New Delhi',
    toTerminal: 'T3',
    depart: '09:30',
    arrive: '12:15',
    duration: '2h 45m',
    price: 6300,
    onTime: 91,
  ),
];

const List<String> _filters = <String>[
  'Non-stop',
  'Morning',
  'Refundable',
  'Under ₹6,500',
];

final class _FlightBrowseTab extends StatefulWidget {
  const _FlightBrowseTab({
    required this.isCustomSteps,
    required this.onRunSearch,
    required this.onRunFailure,
  });

  final bool isCustomSteps;
  final VoidCallback onRunSearch;
  final VoidCallback onRunFailure;

  @override
  State<_FlightBrowseTab> createState() => _FlightBrowseTabState();
}

final class _FlightBrowseTabState extends State<_FlightBrowseTab> {
  final Set<String> _selectedFilters = <String>{'Non-stop'};

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 150),
      children: <Widget>[
        const _RouteHero(),
        const SizedBox(height: 18),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final label = _filters[index];
              return _FilterPill(
                label: label,
                selected: _selectedFilters.contains(label),
                onTap: () {
                  setState(() {
                    if (!_selectedFilters.remove(label)) {
                      _selectedFilters.add(label);
                    }
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        _AgentActionBar(
          agentName: widget.isCustomSteps
              ? 'Airline fare assistant'
              : 'Flight agent',
          onRunSearch: widget.onRunSearch,
          onRunFailure: widget.onRunFailure,
        ),
        const SizedBox(height: 24),
        Row(
          children: <Widget>[
            Text(
              'Best fares',
              style: textTheme.titleMedium?.copyWith(fontSize: 15),
            ),
            const Spacer(),
            Text(
              '3 of 9',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final offer in _offers)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _FlightCard(
              key: ValueKey<String>('flight-${offer.code}'),
              offer: offer,
            ),
          ),
      ],
    );
  }
}

final class _RouteHero extends StatelessWidget {
  const _RouteHero();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[const Color(0xFF15151B), const Color(0xFF0D0D12)]
              : <Color>[const Color(0xFFFFFFFF), const Color(0xFFF1F5F9)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  'ONE WAY · ECONOMY',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Thu, 24 Dec',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'BLR',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.2,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Bengaluru',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  children: <Widget>[
                    const _RouteLine(),
                    const SizedBox(height: 6),
                    Text(
                      '2h 45m',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: cs.onSurfaceVariant,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      'DEL',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.2,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'New Delhi',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Thu, 24 Dec · 1 Adult · Non-stop',
            style: TextStyle(
              fontSize: 11.5,
              color: cs.onSurfaceVariant,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

final class _RouteLine extends StatelessWidget {
  const _RouteLine();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dot = Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cs.onSurfaceVariant.withValues(alpha: 0.7),
      ),
    );
    return Row(
      children: <Widget>[
        dot,
        Expanded(child: Container(height: 1, color: cs.outlineVariant)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: RotatedBox(
            quarterTurns: 1,
            child: Icon(
              Icons.flight,
              size: 12,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: Container(height: 1, color: cs.outlineVariant)),
        dot,
      ],
    );
  }
}

final class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final background = selected ? cs.onSurface : cs.surface;
    final foreground = selected ? cs.surface : cs.onSurfaceVariant;
    final border = selected ? cs.onSurface : cs.outlineVariant;

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: foreground,
              fontFeatures: const <FontFeature>[
                FontFeature.tabularFigures(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _AgentActionBar extends StatelessWidget {
  const _AgentActionBar({
    required this.agentName,
    required this.onRunSearch,
    required this.onRunFailure,
  });

  final String agentName;
  final VoidCallback onRunSearch;
  final VoidCallback onRunFailure;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.2;

    final primary = FilledButton(
      onPressed: onRunSearch,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: const _ActionLabel(
        icon: Icons.search_rounded,
        label: 'Find Best Flight',
      ),
    );
    final secondary = OutlinedButton(
      onPressed: onRunFailure,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: const _ActionLabel(
        icon: Icons.warning_amber_rounded,
        label: 'Error Demo',
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: cs.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: 17,
                  color: cs.secondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      agentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fares, baggage, punctuality',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (stacked) ...<Widget>[
            SizedBox(width: double.infinity, child: primary),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: secondary),
          ] else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(flex: 3, child: primary),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: secondary),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

final class _ActionLabel extends StatelessWidget {
  const _ActionLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 17),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

final class _FlightCard extends StatelessWidget {
  const _FlightCard({super.key, required this.offer});

  final _FlightOffer offer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final airlineColor = _airlineColor(offer.code, cs);

    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _FlightDetailScreen(offer: offer),
            ),
          );
        },
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _AirlineBadge(
                    monogram: offer.monogram,
                    color: airlineColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          offer.airline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${offer.code} · ${offer.fromTerminal} to '
                          '${offer.toTerminal}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        _inr(offer.price),
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: cs.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'per adult',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        offer.depart,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: cs.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${offer.fromCode} · ${offer.fromTerminal}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: cs.onSurfaceVariant,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        children: <Widget>[
                          Text(
                            offer.duration,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: cs.onSurfaceVariant,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const _RouteLine(),
                        ],
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        offer.arrive,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: cs.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${offer.toCode} · ${offer.toTerminal}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: cs.onSurfaceVariant,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  const _Tag('Non-stop'),
                  _Tag('${offer.onTime}% on-time', tone: cs.tertiary),
                  if (offer.badge != null) _Tag(offer.badge!, tone: cs.tertiary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _AirlineBadge extends StatelessWidget {
  const _AirlineBadge({required this.monogram, required this.color});

  final String monogram;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        monogram,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: color,
        ),
      ),
    );
  }
}

final class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.tone});

  final String label;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = tone ?? cs.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: color,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Pushed secondary route where `AssistantPill` persists across navigation
/// and stays above the keyboard when typing.
final class _FlightDetailScreen extends StatelessWidget {
  const _FlightDetailScreen({required this.offer});

  final _FlightOffer offer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '${offer.airline} ${offer.code}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'Thu, 24 Dec · Economy',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 170),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DetailHero(offer: offer),
            const SizedBox(height: 20),
            const _SectionLabel('ITINERARY'),
            const SizedBox(height: 8),
            _ItineraryCard(offer: offer),
            const SizedBox(height: 20),
            const _SectionLabel('FARE AND BAGGAGE'),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _InfoChip(
                  icon: Icons.backpack_outlined,
                  label: 'Cabin bag 7 kg',
                ),
                _InfoChip(icon: Icons.luggage_outlined, label: 'Check-in 15 kg'),
                _InfoChip(icon: Icons.replay_rounded, label: 'Refundable'),
                _InfoChip(
                  icon: Icons.airline_seat_recline_normal_rounded,
                  label: 'Seat selection',
                ),
              ],
            ),
            const SizedBox(height: 16),
            _FareSummaryCard(offer: offer),
            const SizedBox(height: 20),
            const _SectionLabel('PASSENGER NOTE'),
            const SizedBox(height: 8),
            const TextField(
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                labelText: 'Passenger note or seat preference',
                hintText: 'e.g. Window seat near front, vegan meal',
                helperText: 'The flight agent keeps this note with the itinerary.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.offer});

  final _FlightOffer offer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[const Color(0xFF15151B), const Color(0xFF0D0D12)]
              : <Color>[const Color(0xFFFFFFFF), const Color(0xFFF1F5F9)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _Tag('${offer.onTime}% on-time', tone: cs.tertiary),
              _Tag(offer.badge ?? 'Non-stop'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Flexible(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        offer.depart,
                        style: TextStyle(
                          fontSize: 24,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: cs.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      offer.fromCode,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    children: <Widget>[
                      Text(
                        offer.duration,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: cs.onSurfaceVariant,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      const _RouteLine(),
                    ],
                  ),
                ),
              ),
              Flexible(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        offer.arrive,
                        style: TextStyle(
                          fontSize: 24,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: cs.onSurface,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      offer.toCode,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${offer.fromCity} to ${offer.toCity} · Thu, 24 Dec',
            style: TextStyle(
              fontSize: 11.5,
              color: cs.onSurfaceVariant,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

final class _ItineraryCard extends StatelessWidget {
  const _ItineraryCard({required this.offer});

  final _FlightOffer offer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: 10,
              child: Column(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.secondary,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Container(width: 1.5, color: cs.outlineVariant),
                    ),
                  ),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.tertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _ItineraryStop(
                    time: offer.depart,
                    title: 'Kempegowda International',
                    subtitle: '${offer.fromCity} · ${offer.fromTerminal}',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.flight_takeoff_rounded,
                          size: 13,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${offer.duration} · Non-stop',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  _ItineraryStop(
                    time: offer.arrive,
                    title: 'Indira Gandhi International',
                    subtitle: '${offer.toCity} · ${offer.toTerminal}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ItineraryStop extends StatelessWidget {
  const _ItineraryStop({
    required this.time,
    required this.title,
    required this.subtitle,
  });

  final String time;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 52,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              time,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

final class _FareSummaryCard extends StatelessWidget {
  const _FareSummaryCard({required this.offer});

  final _FlightOffer offer;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final baseFare = offer.price - 570;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Fare summary',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '1 adult',
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FareRow(label: 'Base fare', value: _inr(baseFare)),
          const SizedBox(height: 8),
          _FareRow(label: 'Taxes and fees', value: _inr(570)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'Total',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const Spacer(),
              Text(
                _inr(offer.price),
                style: TextStyle(
                  fontSize: 18,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: cs.onSurface,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _FareRow extends StatelessWidget {
  const _FareRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: cs.onSurface,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

final class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      label,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: cs.onSurfaceVariant,
      ),
    );
  }
}

Color _airlineColor(String code, ColorScheme cs) {
  if (code.startsWith('6E')) return cs.secondary;
  if (code.startsWith('QP')) {
    return cs.brightness == Brightness.dark
        ? const Color(0xFFFB923C)
        : const Color(0xFFC2410C);
  }
  if (code.startsWith('AI')) return cs.error;
  return cs.onSurfaceVariant;
}

String _inr(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return '₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  final head = digits.substring(0, digits.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) buffer.write(',');
    buffer.write(head[i]);
  }
  return '₹$buffer,$lastThree';
}
