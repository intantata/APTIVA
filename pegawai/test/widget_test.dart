
import 'package:flutter_test/flutter_test.dart';
import 'package:pegawai/main.dart';

void main() {
  testWidgets('APTIVA menampilkan halaman login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const AptivaApp());

    expect(find.text('APTIVA'), findsOneWidget);
    expect(find.text('Selamat Datang!'), findsOneWidget);
    expect(find.text('ID Karyawan'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
  });
}
