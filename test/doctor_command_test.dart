import 'dart:convert';
import 'dart:io';
import 'package:fkit_cli/fkit_cli.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('DoctorCommand', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fkit_doctor_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'runs doctor successfully in a project with pubspec.yaml and .fkit.json',
      () async {
        File(
          p.join(tempDir.path, 'pubspec.yaml'),
        ).writeAsStringSync('name: test_app\n');
        File(
          p.join(tempDir.path, '.fkit.json'),
        ).writeAsStringSync('{"name": "test_app"}');

        final runner = FkitCommandRunner();
        final exitCode = await runner.run(['doctor', '-p', tempDir.path]);

        expect(exitCode, equals(0));
      },
    );

    test('fkit doctor --json emits structured report', () async {
      File(
        p.join(tempDir.path, 'pubspec.yaml'),
      ).writeAsStringSync('name: test_app\n');
      File(
        p.join(tempDir.path, '.fkit.json'),
      ).writeAsStringSync('{"name": "test_app"}');

      final logger = _JsonCapturingLogger();
      final runner = FkitCommandRunner(logger: logger);
      final exitCode = await runner.run([
        'doctor',
        '--json',
        '-p',
        tempDir.path,
      ]);

      expect(exitCode, equals(0));
      final payload = jsonDecode(logger.logs.single) as Map<String, dynamic>;
      expect(payload['checks'], isA<List>());
      expect(payload['project'], isA<Map<String, dynamic>>());
      expect(payload['project']['fkitConfig'], equals('valid'));
    });
  });
}

class _JsonCapturingLogger extends Logger {
  final List<String> logs = [];

  @override
  void info(String? message, {LogStyle? style}) {
    if (message != null) logs.add(message);
  }
}
