import 'dart:async';

import 'package:agent_surface/agent_surface.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'branded_step_cards.dart';
import 'creative_headless_view.dart';
import 'demo_steps.dart';
import 'grocery_catalog.dart';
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
  const AgentSurfaceShowcaseApp({
    super.key,
    this.stepDelayScale = 1.0,
    this.controller,
    this.cart,
  });

  /// Scales simulated delays in [GroceryAgentSimulator] (tests can pass a small
  /// fraction to run the full 10-second scenario rapidly).
  final double stepDelayScale;

  /// Optional externally owned controller for tests.
  final AgentRunController? controller;

  /// Optional externally owned cart for tests.
  final BasketCart? cart;

  @override
  State<AgentSurfaceShowcaseApp> createState() =>
      _AgentSurfaceShowcaseAppState();
}

final class _AgentSurfaceShowcaseAppState
    extends State<AgentSurfaceShowcaseApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final BasketCart _cart;
  late final bool _ownsCart;
  late final AgentRunController _controller;
  late final bool _ownsController;
  late final GroceryAgentSimulator _simulator;

  _ShowcaseTab _tab = _ShowcaseTab.presets;
  bool _darkMode = true;
  bool _largeFontScale = false;

  @override
  void initState() {
    super.initState();
    _ownsCart = widget.cart == null;
    _cart = widget.cart ?? BasketCart();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        AgentRunController(headlineFormatter: _formatHeadline);
    _simulator = GroceryAgentSimulator(
      _controller,
      _cart,
      stepDelayScale: widget.stepDelayScale,
    );
  }

  String _formatHeadline(AgentRunStatus status, List<AgentStep> steps) {
    switch (status) {
      case AgentRunStatus.idle:
        return '';
      case AgentRunStatus.completed:
        final count = _cart.totalQuantity;
        return 'Cart ready: $count ${count == 1 ? 'item' : 'items'} · ${formatInr(_cart.totalInr)}';
      case AgentRunStatus.failed:
        return 'Something went wrong';
      case AgentRunStatus.cancelled:
        final added = _cart.agentQuantityTotal;
        return 'Stopped · $added ${added == 1 ? 'item' : 'items'} added';
      case AgentRunStatus.waitingForUser:
        return 'Needs your approval';
      case AgentRunStatus.running:
        final activeTools = <ToolCallStep>[];
        ReasoningStep? activeReasoning;
        AgentStep? activeOther;
        for (final step in steps) {
          if (!step.isActive) continue;
          if (step is ToolCallStep) {
            activeTools.add(step);
          } else if (step is ReasoningStep) {
            activeReasoning = step;
          } else {
            activeOther = step;
          }
        }
        if (activeTools.length > 1) {
          return 'Checking ${activeTools.length} aisles…';
        }
        if (activeTools.length == 1) return activeTools.first.label;
        if (activeOther != null) return activeOther.displayLabel;
        if (activeReasoning != null) return activeReasoning.displayLabel;
        return 'Working…';
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      unawaited(_controller.dispose());
    }
    if (_ownsCart) {
      _cart.dispose();
    }
    super.dispose();
  }

  void _openCart() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => _CartScreen(cart: _cart),
      ),
    );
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
      textMutedColor: const Color(0xFF71717A),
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
      strings: const AgentSurfaceStrings(agentActivity: 'Basket assistant'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = _buildThemeData(
      brightness: _darkMode ? Brightness.dark : Brightness.light,
    );

    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Basket · agent_surface',
      theme: themeData,
      // Placing AssistantHost in MaterialApp.builder keeps AssistantPill
      // mounted across pushed routes (system Back interception requires an
      // enclosing ModalRoute or ancestor Router).
      builder: (context, child) {
        final appChild = child ?? const SizedBox.shrink();

        Widget host = _tab == _ShowcaseTab.headless
            ? AgentRunScope(controller: _controller, child: appChild)
            : AssistantHost(
                controller: _controller,
                theme: _agentTheme,
                margin: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                bottomOffset: 84,
                sheetMaxHeightFactor: 0.72,
                showConnectors: true,
                onRetry: _simulator.retryGroceryBuild,
                stepBuilder: _tab == _ShowcaseTab.customSteps
                    ? buildCustomStepCard
                    : (context, step, index) {
                        if (step is ReasoningStep &&
                            step.summary == 'Substituting fresh cream') {
                          return ReasoningAccordion(
                            step: step,
                            initiallyExpanded: true,
                            autoCollapseOnDone: false,
                          );
                        }
                        return null;
                      },
                sheetFooterBuilder: (context, state, collapse) {
                  if (state.status != AgentRunStatus.completed) return null;
                  return ListenableBuilder(
                    listenable: _cart,
                    builder: (context, _) => SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          collapse();
                          _controller.reset();
                          _openCart();
                        },
                        icon: const Icon(
                          Icons.shopping_basket_outlined,
                          size: 18,
                        ),
                        label: Text(
                          'View cart · ${formatInr(_cart.totalInr)}',
                        ),
                      ),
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
        cart: _cart,
        simulator: _simulator,
        onTabChanged: (t) => setState(() => _tab = t),
        onToggleTheme: () => setState(() => _darkMode = !_darkMode),
        onToggleLargeFont: () =>
            setState(() => _largeFontScale = !_largeFontScale),
        onOpenCart: _openCart,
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
      contentPadding: const EdgeInsets.all(16),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: scheme.secondary, width: 1.4),
      ),
      labelStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
      hintStyle: TextStyle(
        fontSize: 13,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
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
        minimumSize: const Size.fromHeight(44),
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
  onError: Color(0xFF1F0606),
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
  surfaceContainerLowest: _lightCanvas,
  surfaceContainerLow: Color(0xFFF4F4F5),
  surfaceContainer: _lightCard,
  surfaceContainerHigh: _lightRaised,
  surfaceContainerHighest: Color(0xFFE4E4E7),
  outline: Color(0xFFD4D4D8),
  outlineVariant: _lightBorder,
  error: Color(0xFFDC2626),
  onError: Color(0xFFFFFFFF),
);

final class _ShowcaseShell extends StatelessWidget {
  const _ShowcaseShell({
    required this.tab,
    required this.darkMode,
    required this.largeFontScale,
    required this.controller,
    required this.cart,
    required this.simulator,
    required this.onTabChanged,
    required this.onToggleTheme,
    required this.onToggleLargeFont,
    required this.onOpenCart,
  });

  final _ShowcaseTab tab;
  final bool darkMode;
  final bool largeFontScale;
  final AgentRunController controller;
  final BasketCart cart;
  final GroceryAgentSimulator simulator;
  final ValueChanged<_ShowcaseTab> onTabChanged;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleLargeFont;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    final title = switch (tab) {
      _ShowcaseTab.presets => 'Basket',
      _ShowcaseTab.customSteps => 'Custom steps',
      _ShowcaseTab.headless => 'Headless',
      _ShowcaseTab.stressTest => 'Stress test',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          _CartBadgeButton(cart: cart, onPressed: onOpenCart),
          IconButton(
            tooltip: 'Toggle Light / Dark',
            onPressed: onToggleTheme,
            icon: Icon(darkMode ? Icons.light_mode : Icons.dark_mode),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: switch (tab) {
        _ShowcaseTab.presets || _ShowcaseTab.customSteps => _BasketShopTab(
            cart: cart,
            isCustomSteps: tab == _ShowcaseTab.customSteps,
            onBuildCart: simulator.runGroceryBuild,
            onSimulateFailure: () =>
                simulator.runGroceryBuild(simulateError: true),
          ),
        _ShowcaseTab.headless => CreativeHeadlessView(
            controller: controller,
            cart: cart,
            onRunBuild: simulator.runGroceryBuild,
            onRetry: simulator.retryGroceryBuild,
            onRunError: () => simulator.runGroceryBuild(simulateError: true),
            onOpenCart: onOpenCart,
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
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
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

final class _CartBadgeButton extends StatelessWidget {
  const _CartBadgeButton({
    required this.cart,
    required this.onPressed,
  });

  final BasketCart cart;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final count = cart.totalQuantity;
        return IconButton(
          key: const ValueKey<String>('cart_badge_button'),
          tooltip: 'Cart',
          onPressed: onPressed,
          icon: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              const Icon(Icons.shopping_basket_outlined),
              if (count > 0)
                Positioned(
                  right: -8,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: cs.secondary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      key: const ValueKey<String>('cart_badge_count'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cs.onSecondary,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _BasketShopTab extends StatefulWidget {
  const _BasketShopTab({
    required this.cart,
    required this.isCustomSteps,
    required this.onBuildCart,
    required this.onSimulateFailure,
  });

  final BasketCart cart;
  final bool isCustomSteps;
  final VoidCallback onBuildCart;
  final VoidCallback onSimulateFailure;

  @override
  State<_BasketShopTab> createState() => _BasketShopTabState();
}

final class _BasketShopTabState extends State<_BasketShopTab> {
  GroceryAisle? _selectedAisle;

  List<GroceryProduct> get _visibleProducts {
    if (_selectedAisle == null) return BasketCatalog.all;
    return BasketCatalog.all
        .where((p) => p.aisle == _selectedAisle)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final width = MediaQuery.sizeOf(context).width;
    final stackedActions = textScale > 1.2 || width < 340;
    final products = _visibleProducts;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 160),
      children: <Widget>[
        // Request card for "Paneer butter masala for 4".
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.isCustomSteps
                    ? 'BASKET · CUSTOM STEP CARDS'
                    : 'BASKET GROCERIES',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Paneer butter masala for 4',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Keep browsing products while the assistant adds ingredients to your cart.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
              if (stackedActions) ...<Widget>[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: widget.onBuildCart,
                    child: const Text('Build cart'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: widget.onSimulateFailure,
                    child: const Text('Simulate failure'),
                  ),
                ),
              ] else
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton(
                        onPressed: widget.onBuildCart,
                        child: const Text('Build cart'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: widget.onSimulateFailure,
                        child: const Text('Simulate failure'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Aisle filter pills.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _AisleFilterChip(
                label: 'All',
                selected: _selectedAisle == null,
                onTap: () => setState(() => _selectedAisle = null),
              ),
              for (final aisle in GroceryAisle.values) ...<Widget>[
                const SizedBox(width: 8),
                _AisleFilterChip(
                  label: aisle.label,
                  selected: _selectedAisle == aisle,
                  onTap: () => setState(() => _selectedAisle = aisle),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Product grid.
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 320 && textScale <= 1.25;
            if (!twoColumns) {
              return Column(
                children: <Widget>[
                  for (final product in products)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ProductTile(
                        product: product,
                        cart: widget.cart,
                      ),
                    ),
                ],
              );
            }

            final rows = <Widget>[];
            for (var i = 0; i < products.length; i += 2) {
              final first = products[i];
              final second = i + 1 < products.length ? products[i + 1] : null;
              rows.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(
                          child: _ProductTile(
                            product: first,
                            cart: widget.cart,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: second == null
                              ? const SizedBox.shrink()
                              : _ProductTile(
                                  product: second,
                                  cart: widget.cart,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            return Column(children: rows);
          },
        ),
      ],
    );
  }
}

final class _AisleFilterChip extends StatelessWidget {
  const _AisleFilterChip({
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
    return Material(
      color: selected ? cs.primary : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: selected ? cs.primary : cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? cs.onPrimary : cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

final class _ProductTile extends StatelessWidget {
  const _ProductTile({
    required this.product,
    required this.cart,
  });

  final GroceryProduct product;
  final BasketCart cart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final qty = cart.quantityOf(product.id);
        return Material(
          color: cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _ProductDetailScreen(
                    product: product,
                    cart: cart,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        product.aisle.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.unit,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          formatInr(product.priceInr),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: product.inStock
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      if (!product.inStock)
                        Text(
                          'Out of stock',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: cs.error,
                          ),
                        )
                      else if (qty == 0)
                        _SmallAddButton(
                          productId: product.id,
                          onTap: () => cart.addManual(product),
                        )
                      else
                        _QuantityChip(
                          quantity: qty,
                          onDecrement: () => cart.decrement(product.id),
                          onIncrement: () => cart.addManual(product),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _SmallAddButton extends StatelessWidget {
  const _SmallAddButton({
    required this.productId,
    required this.onTap,
  });

  final String productId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        key: ValueKey<String>('add_$productId'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            'Add',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

final class _QuantityChip extends StatelessWidget {
  const _QuantityChip({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            onTap: onDecrement,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(Icons.remove, size: 13, color: cs.onPrimary),
            ),
          ),
          Text(
            '$quantity',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: cs.onPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          GestureDetector(
            onTap: onIncrement,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(Icons.add, size: 13, color: cs.onPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pushed secondary route where `AssistantPill` stays mounted while the user
/// browses product details.
final class _ProductDetailScreen extends StatelessWidget {
  const _ProductDetailScreen({
    required this.product,
    required this.cart,
  });

  final GroceryProduct product;
  final BasketCart cart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final qty = cart.quantityOf(product.id);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 160),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${product.aisle.label.toUpperCase()} · ${product.unit}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            product.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Text(
                          formatInr(product.priceInr),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.description,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (!product.inStock)
                      Text(
                        'Currently out of stock',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: cs.error,
                        ),
                      )
                    else if (qty == 0)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => cart.addManual(product),
                          child: Text(
                            'Add to cart · ${formatInr(product.priceInr)}',
                          ),
                        ),
                      )
                    else
                      Row(
                        children: <Widget>[
                          Text(
                            'In cart: $qty',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                          const Spacer(),
                          _QuantityChip(
                            quantity: qty,
                            onDecrement: () => cart.decrement(product.id),
                            onIncrement: () => cart.addManual(product),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const TextField(
                decoration: InputDecoration(
                  labelText: 'Delivery note for this item',
                  hintText: 'e.g. Prefer firm pack or ripe tomatoes',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

final class _CartScreen extends StatelessWidget {
  const _CartScreen({required this.cart});

  final BasketCart cart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cart')),
      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final lines = cart.lines;
          if (lines.isEmpty) {
            return Center(
              child: Text(
                'Your Basket cart is empty.',
                style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
              ),
            );
          }

          return Column(
            children: <Widget>[
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final line = lines[index];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: line.isSubstituted
                              ? cs.secondary.withValues(alpha: 0.45)
                              : cs.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${line.product.name} · ${line.product.unit}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${formatInr(line.product.priceInr)} × ${line.quantity}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurfaceVariant,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                formatInr(line.lineTotalInr),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (line.isSubstituted) ...<Widget>[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cs.secondary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Substituted for ${line.substitutedFrom}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: cs.secondary,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Text(
                                line.hasAgentItems && line.manualQuantity > 0
                                    ? 'Added by you and Basket assistant'
                                    : line.hasAgentItems
                                        ? 'Added by Basket assistant'
                                        : 'Added by you',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const Spacer(),
                              _QuantityChip(
                                quantity: line.quantity,
                                onDecrement: () =>
                                    cart.decrement(line.product.id),
                                onIncrement: () =>
                                    cart.addManual(line.product),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  18 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${cart.totalQuantity} ${cart.totalQuantity == 1 ? 'item' : 'items'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Total · ${formatInr(cart.totalInr)}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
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
              ),
            ],
          );
        },
      ),
    );
  }
}
