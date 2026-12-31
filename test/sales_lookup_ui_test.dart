import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaibao_sales/application/sales_store.dart';
import 'package:kaibao_sales/application/payment_request_store.dart';
import 'package:kaibao_sales/domain/payment_request.dart';
import 'package:kaibao_sales/domain/models.dart';
import 'package:kaibao_sales/ui/database_scope.dart';
import 'package:kaibao_sales/ui/pages.dart';

class LookupStore extends Fake implements SalesStore {
  @override Future<List<Sale>> sales() async => [const Sale(id: 1, number: 'XS202611080001', date: '2026-11-08', customerId: 1,
    customerName: '很长的客户名称用于验证查单页面的大字和换行显示', customerPhone: '13800000000', customerAddress: '',
    subtotalCents: 5600, discountCents: 0, priorDueCents: 0, receivedCents: 2000, status: 'confirmed', note: '', lines: [])];
}
const payable = Sale(id: 2, number: '待收单001', date: '2026-11-08', customerId: 1,
  customerName: '待收客户', customerPhone: '', customerAddress: '上海市测试路一号',
  subtotalCents: 5600, discountCents: 0, priorDueCents: 0, receivedCents: 2000, status: 'confirmed', note: '', lines: []);
const settled = Sale(id: 3, number: '结清单002', date: '2026-11-08', customerId: 1,
  customerName: '结清客户', customerPhone: '', customerAddress: '',
  subtotalCents: 5600, discountCents: 0, priorDueCents: 0, receivedCents: 5600, status: 'confirmed', note: '', lines: []);

class ReceivablesStore extends Fake implements SalesStore, PaymentRequestStore {
  @override Future<List<Sale>> sales() async => [payable, settled];
  @override Future<Sale?> saleById(int id) async => id == payable.id ? payable : null;
  @override Future<PaymentRequest?> latestPaymentRequest(int id) async => null;
  @override Future<int> customerOutstanding(int id) async => 3600;
}

void main() {
  testWidgets('360dp/200%：查单换行、电话搜索、未匹配提示和清空', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(DatabaseScope(database: LookupStore(), child: const MaterialApp(home: SalesPage())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), '13800000000'); await tester.pumpAndSettle();
    expect(find.text('共 1 单'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'missing'); await tester.pumpAndSettle();
    expect(find.text('没有找到匹配单据，请修改或清空搜索。'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('清空搜索')); await tester.pumpAndSettle();
    expect(find.text('共 1 单'), findsOneWidget);
  });
  testWidgets('按单收款只列待收款销售单，可直接进入收款页', (tester) async {
    await tester.pumpWidget(DatabaseScope(database: ReceivablesStore(),
      child: const MaterialApp(home: SalesPage(receivablesOnly: true))));
    await tester.pumpAndSettle();
    expect(find.text('待收客户'), findsOneWidget);
    expect(find.text('结清客户'), findsNothing);
    expect(find.text('新开单'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '收款'));
    await tester.pumpAndSettle();
    expect(find.text('填入全部未收金额'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('单据上方有地址和收款，单据字号可以切换', (tester) async {
    await tester.pumpWidget(DatabaseScope(database: ReceivablesStore(),
      child: const MaterialApp(home: SaleDetailPage(sale: payable))));
    await tester.pumpAndSettle();
    expect(find.text('收货地址：上海市测试路一号'), findsOneWidget);
    expect(find.text('登记后续收款'), findsOneWidget);
    final standard = find.widgetWithText(ChoiceChip, '标准');
    final large = find.widgetWithText(ChoiceChip, '大');
    expect(tester.widget<ChoiceChip>(standard).selected, isTrue);
    await tester.ensureVisible(large);
    await tester.tap(large);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(large).selected, isTrue);
    expect(tester.widget<ChoiceChip>(standard).selected, isFalse);
    expect(tester.takeException(), isNull);
  });
}
