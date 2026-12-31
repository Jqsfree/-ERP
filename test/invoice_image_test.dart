import 'dart:ui' as ui;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaibao_sales/domain/models.dart';
import 'package:kaibao_sales/services/invoice_pdf.dart';

Sale sample(int rows, {String code = 'KB56-34', String address = '', String note = ''}) => Sale(id: 1, number: 'XS202611050001', date: '2026-11-05',
  customerId: 1, customerName: '许德新', customerPhone: '', customerAddress: address,
  subtotalCents: 144936 * rows, discountCents: 36, priorDueCents: 0,
  receivedCents: 0, status: 'confirmed', note: note,
  lines: List.generate(rows, (_) => SaleLine(code: code,
    lengthMilli: 37000, widthMilli: 2800, unitPriceCents: 1399)));

Future<({int width, Uint8List pixels})> pixelsOf(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  try {
    final data = (await frame.image.toByteData())!;
    return (width: frame.image.width,
      pixels: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  } finally {
    frame.image.dispose();
    codec.dispose();
  }
}

bool sameBand(Uint8List a, Uint8List b, int width, int firstY, int endY) {
  final stride = width * 4;
  for (var i = firstY * stride; i < endY * stride; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  test('人民币大写使用分计算', () {
    expect(InvoicePdf.chineseMoney(144900), '壹仟肆佰肆拾玖元整');
    expect(InvoicePdf.chineseMoney(0), '零元整');
    expect(InvoicePdf.chineseMoney(100000001), '壹佰万元零壹分');
    expect(InvoicePdf.chineseMoney(101010), '壹仟零壹拾元壹角');
  });
  testWidgets('生成可解码的图片并按明细分页', (tester) async {
    await tester.runAsync(() async {
    final pages = await InvoicePdf.images(sample(10));
    expect(pages, hasLength(2));
    final codec = await ui.instantiateImageCodec(pages.first);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, 2160);
    expect(frame.image.height, 1520);
    frame.image.dispose();
    codec.dispose();
    expect(await InvoicePdf.images(sample(1)), hasLength(1));
    final longModel = (await InvoicePdf.images(sample(1, code: 'ACCEPTANCE-FABRIC'))).single;
    final dir = Directory('build/third-ui-evidence');
    await dir.create(recursive: true);
    await File('${dir.path}/long-model.png').writeAsBytes(longModel);

    });
  });

  testWidgets('图片和 PDF 的字号可调；收货地址在每页表格上方', (tester) async {
    await tester.runAsync(() async {
      final longAddress = List.filled(4, '浙江省绍兴市越城区示例大道一百零二号第二单元').join();
      final sale = sample(18, address: longAddress, note: '九行尾页备注仍须显示');
      final large = await InvoicePdf.images(sale, fontSize: InvoiceFontSize.large);
      final small = await InvoicePdf.images(sale, fontSize: InvoiceFontSize.small);
      final noAddress = await InvoicePdf.images(
        sample(18, note: sale.note), fontSize: InvoiceFontSize.large);
      expect(large, hasLength(2));
      expect(small, hasLength(2));
      for (var page = 0; page < large.length; page++) {
        final a = await pixelsOf(large[page]);
        final b = await pixelsOf(noAddress[page]);
        expect(sameBand(a.pixels, b.pixels, a.width, 288, 374), isFalse,
          reason: '每页的表头区都显示地址');
        expect(sameBand(a.pixels, b.pixels, a.width, 374, 1520), isTrue,
          reason: '地址不侵入表格，也不留在尾页底部');
        final s = await pixelsOf(small[page]);
        expect(sameBand(a.pixels, s.pixels, a.width, 56, 154), isFalse,
          reason: '字号确实改变绘制的单据标题，不只是设置文字');
      }
      final pdf = await InvoicePdf.bytes(sale, fontSize: InvoiceFontSize.large);
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    });
  });
}
