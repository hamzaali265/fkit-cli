import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/project_config.dart';
import 'skill_catalog.dart';

/// Supported AI coding assistant target layouts for `fkit skills init`.
enum SkillTarget {
  /// Standard cross-agent `.agents/skills/` layout plus `AGENTS.md`.
  agents('agents', '.agents/skills'),

  /// Claude Code `.claude/skills/` layout plus `CLAUDE.md`.
  claude('claude', '.claude/skills'),

  /// Cursor `.cursor/rules/*.mdc` layout.
  cursor('cursor', '.cursor/rules'),

  /// GitHub Copilot `.github/instructions/*.instructions.md` plus `.github/copilot-instructions.md`.
  copilot('copilot', '.github/instructions'),

  /// Gemini CLI / Antigravity `.gemini/skills/` plus `GEMINI.md`.
  gemini('gemini', '.gemini/skills'),

  /// Windsurf `.windsurf/rules/*.md` layout.
  windsurf('windsurf', '.windsurf/rules'),

  /// Installs into all supported agent targets.
  all('all', 'all targets');

  const SkillTarget(this.key, this.label);

  /// CLI key used with `--target`.
  final String key;

  /// Human-readable location description.
  final String label;

  /// Parses a CLI target key into a [SkillTarget].
  static SkillTarget fromKey(String key) {
    switch (key.trim().toLowerCase()) {
      case 'agents':
      case 'agent':
      case 'codex':
      case 'opencode':
        return SkillTarget.agents;
      case 'claude':
      case 'claude-code':
        return SkillTarget.claude;
      case 'cursor':
        return SkillTarget.cursor;
      case 'copilot':
      case 'github':
      case 'github-copilot':
        return SkillTarget.copilot;
      case 'gemini':
      case 'gemini-cli':
      case 'antigravity':
        return SkillTarget.gemini;
      case 'windsurf':
        return SkillTarget.windsurf;
      case 'all':
        return SkillTarget.all;
      default:
        throw ArgumentError('Unknown skill target: $key');
    }
  }
}

/// Summary of files written and skipped during skill installation.
class SkillInstallResult {
  /// Creates a skill install result.
  const SkillInstallResult({
    required this.writtenFiles,
    required this.skippedFiles,
  });

  /// Relative paths of files created or updated.
  final List<String> writtenFiles;

  /// Relative paths of files skipped because they already existed.
  final List<String> skippedFiles;
}

/// Installs curated Flutter skills and project guides into a Flutter workspace.
class SkillInstaller {
  /// Creates a [SkillInstaller].
  const SkillInstaller();

  /// Loads `.fkit.json` from [projectDir] if present and valid.
  static ProjectConfig? tryLoadProjectConfig(Directory projectDir) {
    final configFile = File(p.join(projectDir.path, '.fkit.json'));
    if (!configFile.existsSync()) return null;
    try {
      final json =
          jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
      return ProjectConfig.fromJson(json, targetDirectory: projectDir.path);
    } catch (_) {
      return null;
    }
  }

  /// Writes [skills] for [target] inside [projectDir].
  SkillInstallResult install({
    required Directory projectDir,
    required SkillTarget target,
    required List<SkillDefinition> skills,
    ProjectConfig? config,
    bool force = false,
  }) {
    final written = <String>[];
    final skipped = <String>[];
    final resolvedConfig = config ?? tryLoadProjectConfig(projectDir);

    final effectiveTargets = target == SkillTarget.all
        ? const [
            SkillTarget.agents,
            SkillTarget.claude,
            SkillTarget.cursor,
            SkillTarget.copilot,
            SkillTarget.gemini,
            SkillTarget.windsurf,
          ]
        : [target];

    void writeIfNeeded(String relativePath, String content) {
      final file = File(p.join(projectDir.path, relativePath));
      if (file.existsSync() && !force) {
        skipped.add(relativePath);
        return;
      }
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(content);
      written.add(relativePath);
    }

    for (final current in effectiveTargets) {
      switch (current) {
        case SkillTarget.agents:
          for (final skill in skills) {
            writeIfNeeded(
              p.join('.agents', 'skills', skill.name, 'SKILL.md'),
              skill.renderSkillMd(resolvedConfig),
            );
          }
          writeIfNeeded(
            'AGENTS.md',
            SkillCatalog.renderProjectGuide(resolvedConfig, skills),
          );
          break;
        case SkillTarget.claude:
          for (final skill in skills) {
            writeIfNeeded(
              p.join('.claude', 'skills', skill.name, 'SKILL.md'),
              skill.renderSkillMd(resolvedConfig),
            );
          }
          writeIfNeeded(
            'CLAUDE.md',
            SkillCatalog.renderProjectGuide(resolvedConfig, skills),
          );
          break;
        case SkillTarget.cursor:
          for (final skill in skills) {
            writeIfNeeded(
              p.join('.cursor', 'rules', '${skill.name}.mdc'),
              skill.renderCursorRule(resolvedConfig),
            );
          }
          break;
        case SkillTarget.copilot:
          for (final skill in skills) {
            writeIfNeeded(
              p.join(
                '.github',
                'instructions',
                '${skill.name}.instructions.md',
              ),
              skill.renderCopilotInstruction(resolvedConfig),
            );
          }
          writeIfNeeded(
            p.join('.github', 'copilot-instructions.md'),
            SkillCatalog.renderProjectGuide(resolvedConfig, skills),
          );
          break;
        case SkillTarget.gemini:
          for (final skill in skills) {
            writeIfNeeded(
              p.join('.gemini', 'skills', skill.name, 'SKILL.md'),
              skill.renderSkillMd(resolvedConfig),
            );
          }
          writeIfNeeded(
            'GEMINI.md',
            SkillCatalog.renderProjectGuide(resolvedConfig, skills),
          );
          break;
        case SkillTarget.windsurf:
          for (final skill in skills) {
            writeIfNeeded(
              p.join('.windsurf', 'rules', '${skill.name}.md'),
              skill.renderMarkdownRule(resolvedConfig),
            );
          }
          break;
        case SkillTarget.all:
          break;
      }
    }

    return SkillInstallResult(writtenFiles: written, skippedFiles: skipped);
  }
}
