import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_pc/services/linux/system_executable.dart';
import 'package:quick_remote_pc/services/powershell_runner.dart';
import 'package:quick_remote_pc/services/server/network/windows_network.dart';

/// Programs are started from the system folders, never through PATH, where a
/// folder of the user's (~/.local/bin) may come first.
void main() {
  test('no program is started by its bare name', () {
    final byName = RegExp(r'''Process\.(run|start|runSync)\(\s*['"]''');
    final found = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && byName.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(found, isEmpty, reason: 'use runSystem or systemExecutable');
  });

  test('pkexec gets its shell by path: it looks a bare name up in the PATH of the user', () {
    final bareShell = RegExp(r'''pkexec['"]\s*,\s*\[\s*['"](?!/)''');
    final found = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && bareShell.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(found, isEmpty);
  });

  group('systemExecutable', () {
    test('finds a program in the system folders', () {
      expect(systemExecutable('sh'), startsWith('/'));
    }, testOn: 'linux');

    test('also looks where Debian and Fedora keep network tools', () {
      expect(systemDirs, containsAll(['/usr/bin', '/usr/sbin', '/sbin']));
    });

    test('falls back to the name of a program that is not there', () {
      expect(systemExecutable('quickremote-no-such-program'), 'quickremote-no-such-program');
    });
  });

  test('runSystem runs the program with the given environment', () async {
    final result = await runSystem('sh', ['-c', r'echo $QR_TEST'], environment: {'QR_TEST': 'yes'});
    expect((result.stdout as String).trim(), 'yes');
  }, testOn: 'linux');

  test('Windows programs are named by their full path', () {
    expect(PowerShellRunner.executable, endsWith(r'\System32\WindowsPowerShell\v1.0\powershell.exe'));
    expect(WindowsNetwork.explorer, matches(RegExp(r'^.+\\explorer\.exe$')));
  });

  test('the certificate leaves the Windows store together with its private key', () {
    expect(WindowsNetwork.certScript, contains(r'Remove-Item -Path $path -DeleteKey -ErrorAction Stop'));
  });
}
