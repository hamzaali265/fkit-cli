# FKIT VS Code Extension — Technical Design Specification

- **Date:** 2026-10-12
- **Topic:** VS Code Extension for FKIT CLI
- **Status:** Approved
- **Target Location:** `vscode-extension/`

---

## 1. Overview & Goals

`fkit` is a powerful Flutter scaffolding and project lifecycle companion CLI that bootstraps production-grade Flutter architectures, generates modular components, adds feature slices, manages assets, configures flavors, and runs doctor diagnostics.

The goal of this project is to build an official **VS Code extension** for `fkit` within a monorepo structure (`vscode-extension/`), offering Flutter developers an intuitive, GUI-assisted workflow through:
1. VS Code Command Palette commands (`Cmd+Shift+P` / `Ctrl+Shift+P`).
2. File Explorer context menus (right-click on folders/files to generate features, screens, controllers, models, etc.).
3. Interactive multi-step QuickPick and InputBox wizards.
4. Robust background CLI execution streaming into a dedicated `"FKIT"` Output Channel with progress notifications.
5. Automatic CLI detection with single-click installation (`dart pub global activate fkit_cli`) if missing.

---

## 2. Workspace & Directory Structure

The extension lives in `vscode-extension/` at the root of the `fkit-cli` repository:

```text
fkit/
├── vscode-extension/
│   ├── .vscode/
│   │   ├── launch.json              # Extension debug configurations (F5)
│   │   └── tasks.json               # Build tasks
│   ├── package.json                 # Extension manifest & contributions
│   ├── tsconfig.json                # TypeScript compilation config
│   ├── esbuild.js                   # Fast esbuild bundler script
│   ├── src/
│   │   ├── extension.ts             # Extension activation & deactivation
│   │   ├── cli/
│   │   │   ├── fkitRunner.ts        # Child process execution & streaming
│   │   │   ├── fkitDetector.ts      # PATH & Dart pub cache detection
│   │   │   └── processResult.ts     # Command execution data contracts
│   │   ├── commands/
│   │   │   ├── createProject.ts     # 'fkit.createProject' wizard
│   │   │   ├── newFeature.ts        # 'fkit.newFeature' command
│   │   │   ├── makeComponent.ts     # 'fkit.makeComponent' command
│   │   │   ├── manageAssets.ts      # 'fkit.manageAssets' command
│   │   │   ├── runDoctor.ts         # 'fkit.runDoctor' diagnostics command
│   │   │   ├── configureFlavors.ts  # 'fkit.configureFlavors' command
│   │   │   └── installCli.ts        # 'fkit.installCli' activation helper
│   │   └── utils/
│   │       ├── projectDetector.ts   # Flutter pubspec & .fkit.json detector
│   │       ├── promptUtils.ts       # Reusable QuickPick & InputBox utilities
│   │       └── logger.ts            # VS Code OutputChannel logger
│   └── test/
│       ├── runTest.ts               # Test runner entry point
│       ├── suite/
│       │   ├── extension.test.ts    # Command registration tests
│       │   └── index.ts
│       └── unit/
│           ├── fkitDetector.test.ts # Detection logic unit tests
│           ├── fkitRunner.test.ts   # Process execution unit tests
│           └── projectDetector.test.ts
```

---

## 3. Extension Manifest & Contributions (`package.json`)

### 3.1 Commands
- `fkit.createProject` — **FKIT: Create New Flutter Project**
- `fkit.newFeature` — **FKIT: Add Feature Slice**
- `fkit.makeComponent` — **FKIT: Make Component (Screen, Controller, Model, Service...)**
- `fkit.manageAssets` — **FKIT: Manage Assets (Generate / Clean)**
- `fkit.configureFlavors` — **FKIT: Configure Flavors**
- `fkit.runDoctor` — **FKIT: Run Doctor (Diagnostics)**
- `fkit.installCli` — **FKIT: Install or Update FKIT CLI**

### 3.2 Context Menus (`menus`)
- `explorer/context`:
  - `fkit.newFeature`: Group `fkit_actions@1`, conditional on workspace folder being open.
  - `fkit.makeComponent`: Group `fkit_actions@2`, presets target path to the right-clicked directory.
  - `fkit.manageAssets`: Group `fkit_actions@3`.

### 3.3 Activation Events
- `onCommand:fkit.createProject`
- `onCommand:fkit.newFeature`
- `onCommand:fkit.makeComponent`
- `onCommand:fkit.manageAssets`
- `onCommand:fkit.configureFlavors`
- `onCommand:fkit.runDoctor`
- `workspaceContains:pubspec.yaml`

---

## 4. Subsystem Architectures

### 4.1 CLI Detection & Resolution (`fkitDetector.ts`)
1. **Detection Steps:**
   - Check if `fkit` binary is in system `process.env.PATH`.
   - Check standard Dart global cache directories:
     - POSIX: `path.join(os.homedir(), '.pub-cache', 'bin', 'fkit')`
     - Windows: `path.join(process.env.LOCALAPPDATA || '', 'Pub', 'Cache', 'bin', 'fkit.bat')`
   - Fallback: Test `dart pub global run fkit_cli:fkit --version`.
2. **Missing CLI Flow:**
   - If not found, display a notification:
     *"FKIT CLI is not installed or not in PATH. Would you like to activate it?"*
   - Buttons: `[Install FKIT CLI]`, `[Cancel]`.
   - Clicking `[Install FKIT CLI]` executes `dart pub global activate fkit_cli` with progress indication.

### 4.2 Command Execution Pipeline (`fkitRunner.ts`)
- Spawns background process using Node.js `child_process.spawn`.
- Wraps execution in `vscode.window.withProgress({ location: ProgressLocation.Notification, cancellable: true })`.
- Handles `stdout` and `stderr` streams directly into an OutputChannel named `"FKIT"`.
- Returns a structured `ProcessResult`:
  ```typescript
  interface ProcessResult {
    exitCode: number;
    stdout: string;
    stderr: string;
    success: boolean;
  }
  ```
- If `exitCode !== 0`: shows error toast with `[Show Logs]` button which reveals the OutputChannel.

### 4.3 Command Handlers & Wizard UX

#### `fkit.createProject`
1. Prompt for Project Name via `vscode.window.showInputBox` (validates lowercase snake_case identifier).
2. Prompt for Destination Directory via `vscode.window.showOpenDialog({ canSelectFolders: true })`.
3. Architecture selection via `vscode.window.showQuickPick`:
   - `Clean Architecture (Feature-First)` (`--architecture feature-first`)
   - `Clean Architecture (Layer-First)` (`--architecture layer-first`)
   - `Modular Architecture` (`--architecture modular`)
   - `Model-View-ViewModel (MVVM)` (`--architecture mvvm`)
   - `Lightweight MVC` (`--architecture simple-mvc`)
4. State management selection via QuickPick:
   - `BLoC` (`--state bloc`)
   - `Riverpod` (`--state riverpod`)
   - `Provider` (`--state provider`)
   - `GetX` (`--state getx`)
   - `Vanilla / None` (`--state none`)
5. Routing selection via QuickPick:
   - `go_router` (`--routing go_router`)
   - `auto_route` (`--routing auto_route`)
   - `Standard Navigator` (`--routing standard`)
6. Organization name InputBox: defaults to `com.example`.
7. Spawns `fkit create <name> --org <org> --output <dir> --architecture <arch> --state <state> --routing <routing>`.
8. Post-creation prompt: *"Flutter project '<name>' created successfully! Open project?"* with options `[Open in New Window]`, `[Open in Current Window]`, `[Dismiss]`.

#### `fkit.newFeature`
1. Target path defaults to selected explorer folder, or `lib/features` / workspace root if invoked from Command Palette.
2. Prompt for Feature Name (e.g. `auth`, `profile`, `cart`).
3. Spawns `fkit feature <name> -p <workspacePath>`.
4. Shows notification on completion: *"Feature '<name>' added successfully."*

#### `fkit.makeComponent`
1. QuickPick for Component Type:
   - `Screen` (`fkit make screen <name> -p <path>`)
   - `Controller / Cubit` (`fkit make controller <name> -p <path>`)
   - `Model` (`fkit make model <name> -p <path>`)
   - `Service` (`fkit make service <name> -p <path>`)
   - `Component` (`fkit make component <name> -p <path>`)
2. Prompt for Component Name (e.g. `login`, `user_profile`).
3. Spawns command and displays success toast.

#### `fkit.manageAssets`
1. QuickPick:
   - `Generate Type-Safe Assets` (`fkit assets -p <path>`)
   - `Generate and Clean Unused Assets` (`fkit assets --clean -p <path>`)
2. Spawns command and streams output to OutputChannel.

#### `fkit.runDoctor`
1. Spawns `fkit doctor -p <path>`.
2. Reveals the OutputChannel and streams diagnostic checks in real time.

---

## 5. Testing & Quality Verification

1. **Unit Testing (`npm run test:unit`)**:
   - `fkitDetector`: Mock filesystem and process lookups.
   - `projectDetector`: Test against valid Flutter folders, non-Flutter folders, and missing `pubspec.yaml`.
   - `promptUtils`: Validate input sanitization and default value fallback.
2. **Integration Testing (`npm run test`)**:
   - Automated VS Code extension test runner via `@vscode/test-electron`.
   - Verifies all commands register properly into `vscode.commands.getCommands()`.
3. **Packaging Verification (`npm run package` & `npm run build:vsix`)**:
   - Runs `esbuild` to verify zero bundle errors.
   - Generates `.vsix` package to ensure clean asset and manifest compilation.

---

## 6. Self-Review Checklist
- [x] **Placeholder scan:** No TBDs, TODOs, or unresolved specs.
- [x] **Internal consistency:** Manifest commands, context menus, and CLI flags align with `fkit_cli` args.
- [x] **Scope check:** Sized appropriately for initial release with core lifecycle capabilities.
- [x] **Ambiguity check:** Concrete paths, error handling behaviors, and interactive prompts are explicitly specified.
