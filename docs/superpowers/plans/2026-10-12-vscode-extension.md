# FKIT VS Code Extension Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and package the official FKIT VS Code Extension in `vscode-extension/`, providing Command Palette actions, File Explorer context menus, QuickPick wizards, and background CLI execution streaming into an Output Channel.

**Architecture:** A modular TypeScript extension bundled with `esbuild`. Includes a CLI detection and runner engine (`fkitRunner`, `fkitDetector`), dedicated command modules (`createProject`, `newFeature`, `makeComponent`, `manageAssets`, `runDoctor`, `configureFlavors`), and workspace utilities for Flutter projects.

**Tech Stack:** TypeScript 5.x, VS Code Extension API (`@types/vscode` ^1.85.0), `esbuild`, `@vscode/test-electron`, Mocha, Node.js `child_process`.

**Spec:** [docs/superpowers/specs/2026-10-12-vscode-extension-design.md](file:///Users/hamza/Work/fkit/docs/superpowers/specs/2026-10-12-vscode-extension-design.md)

## Global Constraints
- Extension directory is `vscode-extension/` at the root of `fkit-cli`.
- Commands must be prefixed with `fkit.` (e.g. `fkit.createProject`, `fkit.newFeature`).
- Command labels displayed in VS Code must begin with `FKIT: `.
- Background process output must stream to the `"FKIT"` OutputChannel.
- Must support PATH lookup, standard pub cache directories (`~/.pub-cache/bin/fkit`), and fallback `dart pub global run fkit_cli:fkit`.
- Automatic install prompt when CLI is missing: `dart pub global activate fkit_cli`.
- TypeScript strict mode enabled (`"strict": true`).
- All tests must pass with zero failures.

---

### Task 1: Extension Scaffold & Tooling Setup

**Files:**
- Create: `vscode-extension/package.json`
- Create: `vscode-extension/tsconfig.json`
- Create: `vscode-extension/esbuild.js`
- Create: `vscode-extension/.gitignore`
- Create: `vscode-extension/.vscode/launch.json`
- Create: `vscode-extension/.vscode/tasks.json`

**Interfaces:**
- Produces: Project build pipeline (`npm run compile`, `npm run watch`, `npm run package`, `npm test`), basic package manifest with extension activation.

- [ ] **Step 1: Create `vscode-extension/package.json`**
  Write manifest defining name (`fkit-vscode`), displayName (`FKIT — Flutter Companion`), publisher, version (`0.1.0`), engines (`vscode: ^1.85.0`), categories (`["Programming Languages", "Snippets", "Other"]`), scripts, and devDependencies (`typescript`, `esbuild`, `@types/vscode`, `@types/node`, `@types/mocha`, `mocha`, `@vscode/test-electron`).

- [ ] **Step 2: Create `vscode-extension/tsconfig.json`**
  Configure TypeScript with target `ES2022`, module `commonjs`, lib `["ES2022"]`, strict type checking, `sourceMap: true`, and `outDir: "./dist"`.

- [ ] **Step 3: Create `vscode-extension/esbuild.js`**
  Build script configuring `esbuild.build` for `src/extension.ts` targeting Node, CJS format, bundling external dependencies (`vscode` marked as external).

- [ ] **Step 4: Create `.gitignore`, `.vscode/launch.json`, and `.vscode/tasks.json`**
  Add ignore rules for `node_modules`, `dist`, `*.vsix`. Add VS Code extension launch configuration ("Run Extension" with `--extensionDevelopmentPath=${workspaceFolder}`).

- [ ] **Step 5: Install dependencies and verify compilation**
  Run `npm install` inside `vscode-extension/` and test `npm run compile`.

- [ ] **Step 6: Commit**
  ```bash
  git add vscode-extension/
  git commit -m "chore(extension): scaffold vscode extension project and build tooling"
  ```

---

### Task 2: Core Logging & Project Utilities

**Files:**
- Create: `vscode-extension/src/utils/logger.ts`
- Create: `vscode-extension/src/utils/projectDetector.ts`
- Test: `vscode-extension/test/unit/projectDetector.test.ts`

**Interfaces:**
- Consumes: `vscode.OutputChannel`
- Produces:
  - `class Logger`: `log(msg)`, `info(msg)`, `error(msg)`, `show()`
  - `isFlutterProject(directory: string): Promise<boolean>`
  - `getFkitConfig(directory: string): Promise<Record<string, unknown> | null>`
  - `findWorkspaceRoot(activeUri?: vscode.Uri): string | undefined`

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/projectDetector.test.ts`**
  Test `isFlutterProject` returns `true` when `pubspec.yaml` exists, `false` otherwise; test `getFkitConfig` parses `.fkit.json` correctly.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit` inside `vscode-extension/`
  Expected: FAIL (`projectDetector` module not found).

- [ ] **Step 3: Implement `vscode-extension/src/utils/logger.ts`**
  Implement singleton or managed `Logger` wrapping `vscode.window.createOutputChannel('FKIT')`.

- [ ] **Step 4: Implement `vscode-extension/src/utils/projectDetector.ts`**
  Implement `isFlutterProject`, `getFkitConfig`, and `findWorkspaceRoot` using `fs.promises` and `path`.

- [ ] **Step 5: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 6: Commit**
  ```bash
  git add vscode-extension/src/utils/ vscode-extension/test/unit/
  git commit -m "feat(extension): add logger and project detector utilities with tests"
  ```

---

### Task 3: CLI Process Execution Engine (`fkitRunner`)

**Files:**
- Create: `vscode-extension/src/cli/processResult.ts`
- Create: `vscode-extension/src/cli/fkitRunner.ts`
- Test: `vscode-extension/test/unit/fkitRunner.test.ts`

**Interfaces:**
- Consumes: `Logger`
- Produces:
  - `interface ProcessResult { exitCode: number; stdout: string; stderr: string; success: boolean; }`
  - `class FkitRunner`:
    - `runCommand(executable: string, args: string[], options: { cwd?: string; title?: string; cancellable?: boolean }): Promise<ProcessResult>`

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/fkitRunner.test.ts`**
  Test execution of child processes, capturing stdout/stderr, non-zero exit code reporting, and working directory propagation.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL (`fkitRunner` not implemented).

- [ ] **Step 3: Implement `src/cli/processResult.ts` & `src/cli/fkitRunner.ts`**
  Implement child process spawning using Node's `child_process.spawn`. Stream output chunks line-by-line into `logger.log(...)`. Handle process error events and cancellation tokens.

- [ ] **Step 4: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 5: Commit**
  ```bash
  git add vscode-extension/src/cli/ vscode-extension/test/unit/
  git commit -m "feat(extension): add fkitRunner child process execution engine with tests"
  ```

---

### Task 4: CLI Detection & Installation (`fkitDetector` & `installCli`)

**Files:**
- Create: `vscode-extension/src/cli/fkitDetector.ts`
- Create: `vscode-extension/src/commands/installCli.ts`
- Test: `vscode-extension/test/unit/fkitDetector.test.ts`

**Interfaces:**
- Consumes: `FkitRunner`, `Logger`
- Produces:
  - `interface CliResolution { available: boolean; executable: string; argsPrefix: string[]; version?: string; }`
  - `class FkitDetector`:
    - `resolveCli(): Promise<CliResolution>`
    - `promptInstallIfMissing(): Promise<boolean>`
  - `installOrUpdateCli(): Promise<boolean>` (executes `dart pub global activate fkit_cli`)

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/fkitDetector.test.ts`**
  Test `resolveCli()` finding `fkit` binary in PATH, fallback to pub-cache directory, and returning `available: false` when absent.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL (`fkitDetector` not found).

- [ ] **Step 3: Implement `src/cli/fkitDetector.ts`**
  Implement detection checking PATH (`which fkit` or `where fkit`), standard pub cache paths, and fallback `dart pub global run fkit_cli:fkit`.
  Implement `promptInstallIfMissing()` asking user to activate `fkit_cli` with a one-click action.

- [ ] **Step 4: Implement `src/commands/installCli.ts`**
  Implement `installOrUpdateCli()` spawning `dart pub global activate fkit_cli` with a progress notification and success notification.

- [ ] **Step 5: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 6: Commit**
  ```bash
  git add vscode-extension/src/cli/ vscode-extension/src/commands/installCli.ts vscode-extension/test/unit/
  git commit -m "feat(extension): implement fkitDetector and installCli command with tests"
  ```

---

### Task 5: Interactive Prompt Utilities

**Files:**
- Create: `vscode-extension/src/utils/promptUtils.ts`
- Test: `vscode-extension/test/unit/promptUtils.test.ts`

**Interfaces:**
- Consumes: `vscode.window`
- Produces:
  - `promptInput(options: { prompt: string; placeholder?: string; validate?: (value: string) => string | undefined }): Promise<string | undefined>`
  - `promptQuickPick<T extends vscode.QuickPickItem>(items: T[], options: { placeholder: string; title?: string }): Promise<T | undefined>`
  - `promptFolder(options: { openLabel: string; title: string }): Promise<string | undefined>`

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/promptUtils.test.ts`**
  Test project name validator (regex `^[a-z][a-z0-9_]*$`), non-empty validators, and path sanitization.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL (`promptUtils` not found).

- [ ] **Step 3: Implement `src/utils/promptUtils.ts`**
  Implement wrapper functions providing consistent VS Code InputBox, QuickPick, and OpenDialog interactions.

- [ ] **Step 4: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 5: Commit**
  ```bash
  git add vscode-extension/src/utils/promptUtils.ts vscode-extension/test/unit/promptUtils.test.ts
  git commit -m "feat(extension): add prompt and input validation utilities with tests"
  ```

---

### Task 6: Project Creation Wizard Command (`fkit.createProject`)

**Files:**
- Create: `vscode-extension/src/commands/createProject.ts`
- Test: `vscode-extension/test/unit/createProject.test.ts`

**Interfaces:**
- Consumes: `FkitRunner`, `FkitDetector`, `promptUtils`
- Produces:
  - `registerCreateProjectCommand(context: vscode.ExtensionContext, runner: FkitRunner, detector: FkitDetector): vscode.Disposable`
  - Command ID: `fkit.createProject`

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/createProject.test.ts`**
  Test parameter aggregation from wizard steps: constructs expected CLI arguments `create <name> --org <org> --output <dir> --architecture <arch> --state <state> --routing <routing>`.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL (`createProject` not found).

- [ ] **Step 3: Implement `src/commands/createProject.ts`**
  - Prompt project name (validate snake_case).
  - Prompt target directory via folder dialog.
  - Prompt architecture (Feature-First, Layer-First, Modular, MVVM, MVC).
  - Prompt state management (BLoC, Riverpod, Provider, GetX, None).
  - Prompt routing (go_router, auto_route, standard).
  - Prompt org (default `com.example`).
  - Execute `fkit create ...` via `runner.runCommand`.
  - On success, display notification: *"Project created successfully!"* with `Open in New Window` / `Open in Current Window`.

- [ ] **Step 4: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 5: Commit**
  ```bash
  git add vscode-extension/src/commands/createProject.ts vscode-extension/test/unit/createProject.test.ts
  git commit -m "feat(extension): implement fkit.createProject wizard command with tests"
  ```

---

### Task 7: Feature & Component Generation Commands (`fkit.newFeature` & `fkit.makeComponent`)

**Files:**
- Create: `vscode-extension/src/commands/newFeature.ts`
- Create: `vscode-extension/src/commands/makeComponent.ts`
- Test: `vscode-extension/test/unit/componentCommands.test.ts`

**Interfaces:**
- Consumes: `FkitRunner`, `FkitDetector`, `projectDetector`, `promptUtils`
- Produces:
  - `registerNewFeatureCommand(...)`: Command ID `fkit.newFeature`
  - `registerMakeComponentCommand(...)`: Command ID `fkit.makeComponent`

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/componentCommands.test.ts`**
  Test argument construction for `fkit feature <name> -p <path>` and `fkit make <type> <name> -p <path>`.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL.

- [ ] **Step 3: Implement `src/commands/newFeature.ts`**
  - Resolves target project directory from selected explorer URI or workspace root.
  - Verifies workspace is a Flutter project (`isFlutterProject`).
  - Prompts for feature name.
  - Runs `fkit feature <name> -p <path>`.
  - Shows success notification toast.

- [ ] **Step 4: Implement `src/commands/makeComponent.ts`**
  - Prompts for component type: `screen`, `controller`, `model`, `service`, `component`.
  - Prompts for component name.
  - Runs `fkit make <type> <name> -p <path>`.
  - Shows success notification toast.

- [ ] **Step 5: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 6: Commit**
  ```bash
  git add vscode-extension/src/commands/newFeature.ts vscode-extension/src/commands/makeComponent.ts vscode-extension/test/unit/componentCommands.test.ts
  git commit -m "feat(extension): implement newFeature and makeComponent commands with tests"
  ```

---

### Task 8: Assets, Flavors & Doctor Commands

**Files:**
- Create: `vscode-extension/src/commands/manageAssets.ts`
- Create: `vscode-extension/src/commands/configureFlavors.ts`
- Create: `vscode-extension/src/commands/runDoctor.ts`
- Test: `vscode-extension/test/unit/miscCommands.test.ts`

**Interfaces:**
- Consumes: `FkitRunner`, `FkitDetector`, `Logger`
- Produces:
  - `fkit.manageAssets`: Prompts Generate vs Clean, runs `fkit assets`
  - `fkit.configureFlavors`: Runs `fkit flavor`
  - `fkit.runDoctor`: Runs `fkit doctor -p <path>`, reveals OutputChannel

- [ ] **Step 1: Write failing unit test in `vscode-extension/test/unit/miscCommands.test.ts`**
  Test command argument mappings for assets, flavors, and doctor.

- [ ] **Step 2: Run unit test to verify it fails**
  Run: `npm run test:unit`
  Expected: FAIL.

- [ ] **Step 3: Implement `manageAssets.ts`, `configureFlavors.ts`, and `runDoctor.ts`**
  - `manageAssets`: QuickPick option for generate / clean, executes `fkit assets [--clean] -p <path>`.
  - `configureFlavors`: Executes `fkit flavor -p <path>`.
  - `runDoctor`: Shows progress, brings OutputChannel into focus, runs `fkit doctor -p <path>`.

- [ ] **Step 4: Run unit test to verify it passes**
  Run: `npm run test:unit`
  Expected: PASS

- [ ] **Step 5: Commit**
  ```bash
  git add vscode-extension/src/commands/manageAssets.ts vscode-extension/src/commands/configureFlavors.ts vscode-extension/src/commands/runDoctor.ts vscode-extension/test/unit/miscCommands.test.ts
  git commit -m "feat(extension): implement manageAssets, configureFlavors, and runDoctor commands"
  ```

---

### Task 9: Extension Entry Point & Manifest Integration

**Files:**
- Create: `vscode-extension/src/extension.ts`
- Modify: `vscode-extension/package.json`
- Create: `vscode-extension/test/suite/extension.test.ts`
- Create: `vscode-extension/test/suite/index.ts`
- Create: `vscode-extension/test/runTest.ts`

**Interfaces:**
- Produces:
  - `activate(context: vscode.ExtensionContext): void`
  - `deactivate(): void`
  - Contributed commands and Explorer context menus in `package.json`.

- [ ] **Step 1: Write integration test `vscode-extension/test/suite/extension.test.ts`**
  Test that `vscode.commands.getCommands()` contains all `fkit.*` commands after extension activation.

- [ ] **Step 2: Implement `vscode-extension/src/extension.ts`**
  Initialize `Logger`, `FkitRunner`, `FkitDetector`. Register all 7 commands into `context.subscriptions`. Run background non-blocking CLI health check.

- [ ] **Step 3: Update `package.json` with all contributes sections**
  Declare commands, icons, activation events, and `menus.explorer/context`.

- [ ] **Step 4: Run integration test and compiler**
  Run: `npm run compile && npm test`
  Expected: All extension registration tests PASS.

- [ ] **Step 5: Commit**
  ```bash
  git add vscode-extension/
  git commit -m "feat(extension): assemble extension entry point, commands, and manifest"
  ```

---

### Task 10: Extension Documentation & VSIX Packaging Verification

**Files:**
- Create: `vscode-extension/README.md`
- Modify: `README.md` (root fkit-cli README to mention the official VS Code extension)

- [ ] **Step 1: Create `vscode-extension/README.md`**
  Document extension features, command list, context menu usage, prerequisites, and settings.

- [ ] **Step 2: Update root `README.md`**
  Add a section under IDE Integrations showcasing the FKIT VS Code extension and how to launch it.

- [ ] **Step 3: Build production bundle and package VSIX**
  Run `npm run package` inside `vscode-extension/` and package via `@vscode/vsce package` (or verify zero bundle errors and valid vsix generation).

- [ ] **Step 4: Commit**
  ```bash
  git add vscode-extension/README.md README.md
  git commit -m "docs: add vscode extension documentation and packaging guide"
  ```
