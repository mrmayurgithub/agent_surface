import 'package:agent_surface/core.dart';
import 'package:agent_surface_example/demo_steps.dart';
import 'package:agent_surface_example/grocery_catalog.dart';
import 'package:agent_surface_example/main.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Full run builds expected Paneer butter masala cart totaling ₹586 and opens Cart from sheet footer',
    (tester) async {
      final cart = BasketCart();
      final controller = AgentRunController();
      addTearDown(() async {
        cart.dispose();
        await controller.dispose();
      });

      await tester.pumpWidget(
        AgentSurfaceShowcaseApp(
          stepDelayScale: 0.005,
          cart: cart,
          controller: controller,
        ),
      );

      // Scroll to an unrelated product and add it manually.
      final riceAdd = find.byKey(const ValueKey<String>('add_basmati_rice_1kg'));
      await tester.ensureVisible(riceAdd);
      await tester.pumpAndSettle();
      await tester.tap(riceAdd);
      await tester.pump();
      expect(cart.quantityOf(BasketCatalog.basmatiRice.id), 1);

      // Scroll back up to tap Build cart.
      await tester.fling(find.byType(ListView), const Offset(0, 1200), 2000);
      await tester.pumpAndSettle();
      // Remove manual item so we assert the exact ₹586 recipe cart total.
      cart.decrement(BasketCatalog.basmatiRice.id);
      await tester.pump();
      expect(cart.totalInr, 0);

      await tester.tap(find.text('Build cart'));
      // Pump until the scaled ~10s run completes (~60ms real time).
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }

      expect(controller.state.status, AgentRunStatus.completed);
      expect(cart.totalInr, 586);
      expect(cart.totalQuantity, 9);
      expect(cart.quantityOf(BasketCatalog.paneer.id), 1);
      expect(cart.quantityOf(BasketCatalog.tomatoes.id), 1);
      expect(cart.quantityOf(BasketCatalog.onions.id), 1);
      expect(cart.quantityOf(BasketCatalog.butter.id), 1);
      expect(cart.quantityOf(BasketCatalog.freshCream100.id), 2);
      expect(cart.lineFor(BasketCatalog.freshCream100.id)?.isSubstituted, isTrue);
      expect(cart.quantityOf(BasketCatalog.cashews.id), 1);
      expect(cart.quantityOf(BasketCatalog.gingerGarlicPaste.id), 1);
      expect(cart.quantityOf(BasketCatalog.kasuriMethi.id), 1);
      expect(cart.quantityOf(BasketCatalog.freshCream200.id), 0);

      // Open the completed pill -> substitution reason is expanded by default ->
      // tap "View cart · ₹586" -> pill dismisses and Cart screen opens.
      await tester.tap(find.textContaining('Cart ready: 9 items · ₹586'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Fresh cream 200 ml is out of stock.'),
        findsOneWidget,
      );
      expect(find.textContaining('Replaced Fresh cream 200 ml'), findsOneWidget);
      expect(find.text('View cart · ₹586'), findsOneWidget);

      await tester.tap(find.text('View cart · ₹586'));
      await tester.pumpAndSettle();
      expect(controller.state.isIdle, isTrue);
      expect(find.widgetWithText(AppBar, 'Cart'), findsOneWidget);
      expect(find.text('Total · ₹586'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Substituted for Fresh cream 200 ml'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Substituted for Fresh cream 200 ml'), findsOneWidget);
    },
  );

  testWidgets('Run survives pushing Product detail while pill stays mounted', (
    tester,
  ) async {
    final cart = BasketCart();
    final controller = AgentRunController();
    addTearDown(() async {
      cart.dispose();
      await controller.dispose();
    });

    await tester.pumpWidget(
      AgentSurfaceShowcaseApp(
        stepDelayScale: 0.02,
        cart: cart,
        controller: controller,
      ),
    );

    await tester.tap(find.text('Build cart'));
    await tester.pump(const Duration(milliseconds: 40));
    expect(controller.state.isRunning, isTrue);

    await tester.ensureVisible(find.text('Paneer'));
    await tester.pump();
    await tester.tap(find.text('Paneer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.widgetWithText(AppBar, 'Paneer'), findsOneWidget);
    expect(find.text('Delivery note for this item'), findsOneWidget);

    // Wait for run to finish while still on Product detail.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(controller.state.status, AgentRunStatus.completed);
    expect(cart.totalInr, 586);
    expect(find.textContaining('Cart ready: 9 items · ₹586'), findsWidgets);
  });

  testWidgets('Stop mid-run keeps added items and prevents later cart changes', (
    tester,
  ) async {
    final cart = BasketCart();
    addTearDown(cart.dispose);

    await tester.pumpWidget(
      AgentSurfaceShowcaseApp(
        stepDelayScale: 0.05,
        cart: cart,
      ),
    );

    await tester.tap(find.text('Build cart'));
    // Let reasoning + vegetables finish so at least one item is in the cart.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    // Switch to Headless tab and tap Stop while running.
    await tester.tap(find.text('Headless'));
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('RUNNING'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    final countAtStop = cart.totalQuantity;
    final totalAtStop = cart.totalInr;

    // Pump well past the rest of the original timeline.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(cart.totalQuantity, countAtStop);
    expect(cart.totalInr, totalAtStop);
    expect(find.text('CANCELLED'), findsOneWidget);
    expect(find.textContaining('Stopped ·'), findsWidgets);
  });

  testWidgets(
    'Failure then Retry produces the same ₹586 cart with no duplicate or stale failed steps',
    (tester) async {
      final cart = BasketCart();
      final controller = AgentRunController();
      addTearDown(() async {
        cart.dispose();
        await controller.dispose();
      });

      await tester.pumpWidget(
        AgentSurfaceShowcaseApp(
          stepDelayScale: 0.005,
          cart: cart,
          controller: controller,
        ),
      );

      // Add a manual item to verify failure/retry does not touch it.
      cart.addManual(BasketCatalog.coriander);
      await tester.pump();

      await tester.tap(find.text('Simulate failure'));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }

      expect(controller.state.status, AgentRunStatus.failed);
      expect(
        controller.state.steps.whereType<ErrorStep>().length,
        1,
      );
      expect(
        controller.state.steps
            .whereType<ToolCallStep>()
            .where((s) => s.id == GroceryAgentSimulator.pantryToolStepId)
            .single
            .status,
        StepStatus.failed,
      );

      // Expand pill and tap Retry.
      await tester.tap(find.text('Something went wrong'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }

      expect(controller.state.status, AgentRunStatus.completed);
      // Recipe items (₹586) + manual coriander (₹20) = ₹606.
      expect(cart.totalInr, 586 + BasketCatalog.coriander.priceInr);
      expect(cart.agentQuantityTotal, 9);
      expect(cart.quantityOf(BasketCatalog.coriander.id), 1);

      // No ErrorStep and no failed or duplicate pantry ToolCallStep in timeline.
      expect(controller.state.steps.whereType<ErrorStep>(), isEmpty);
      final pantrySteps = controller.state.steps
          .whereType<ToolCallStep>()
          .where((s) => s.name == 'search_pantry')
          .toList();
      expect(pantrySteps.length, 1);
      expect(pantrySteps.single.status, StepStatus.done);
      expect(
        controller.state.steps.where((s) => s.status == StepStatus.failed),
        isEmpty,
      );
      expect(
        controller.state.steps.whereType<SubstitutionStep>().length,
        1,
      );
    },
  );

  testWidgets('All four modes fit a 360px viewport at 1.4x text scale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const AgentSurfaceShowcaseApp(stepDelayScale: 0.01),
    );
    await tester.tap(find.text('Stress test'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1.4x font scale'));
    await tester.pumpAndSettle();
    expect(find.text('REBUILD COUNTS'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Basket'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Custom steps'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Custom steps'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Headless'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Headless'), findsOneWidget);
    await tester.tap(find.text('Build cart'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('RUNNING'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('CANCELLED'), findsOneWidget);
  });
}
