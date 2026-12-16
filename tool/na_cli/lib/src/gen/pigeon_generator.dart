import 'package:na_cli/src/check/package_manifest.dart';
import 'package:na_cli/src/cli_context.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/fs/file_text.dart';
import 'package:na_cli/src/process/command_line.dart';
import 'package:na_cli/src/process/executable.dart';
import 'package:na_cli/src/tools/shell.dart';
import 'package:na_cli/src/workspace/workspace_loader.dart';
import 'package:na_cli/src/workspace/workspace_member.dart';

final class PigeonGenerator {
  const PigeonGenerator({required this.context});

  static const String tool = 'pigeon';
  static const String schemaDirectory = 'pigeons';

  final CliContext context;

  Future<void> generate() async {
    for (final member in _membersWithPigeon()) {
      for (final schema in _schemasOf(member: member)) {
        await Shell(context: context).passThroughOrFail(
          command: CommandLine.at(
            executable: const Executable('dart'),
            arguments: [
              'run',
              tool,
              '--input',
              schema.relativeTo(member.directory),
            ],
            workingDirectory: member.directory,
          ),
        );
      }
      await Shell(context: context).passThroughOrFail(
        command: CommandLine.at(
          executable: const Executable('dart'),
          arguments: const ['format', '--line-length=80', 'lib'],
          workingDirectory: member.directory,
        ),
      );
    }
  }

  List<FilePath> _schemasOf({required WorkspaceMember member}) {
    final schemas = member.directory.join(schemaDirectory);
    return List.unmodifiable(
      context.files
          .entries(directory: schemas)
          .where((final entry) => entry.extension == '.dart')
          .toList()
        ..sort((final a, final b) => a.value.compareTo(b.value)),
    );
  }

  List<WorkspaceMember> _membersWithPigeon() => List.unmodifiable(
    WorkspaceLoader(context: context).members().where(
      (final member) =>
          switch (context.files.readText(path: member.pubspecPath)) {
            TextRead(:final text) => switch (PackageManifest.parse(
              pubspecText: text,
              lockFile: LockFilePresence.absent,
            )) {
              PackageManifestParsed(:final manifest) =>
                manifest.devDependencies.contains(tool),
              PackageManifestRejected() => false,
            },
            NoSuchFile() => false,
          },
    ),
  );
}
