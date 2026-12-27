{ config, inputs, ... }:
let
  inherit (config.flake.lib) codeRemoteCheck vscodePlacedCommits;
in
{
  flake.modules.homeManager.dev-vscode =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      catalog = inputs.nix-devx.lib.vscodeCatalog pkgs;
      profile = config.programs.vscode.profiles.default;
      blocked = lib.filter (
        ext: !(profile.userSettings."extensions.allowed".${lib.toLower ext.vscodeExtUniqueId} or false)
      ) profile.extensions;

      fontFamily = "'MesloLGMDZ Nerd Font Mono', 'JetBrainsMono NF', 'FiraCode Nerd Font Mono', monospace";

      disableAI = {
        "accessibility.verboseChatProgressUpdates" = false;
        "accessibility.verbosity.inlineChat" = false;
        "accessibility.verbosity.panelChat" = false;
        "accessibility.verbosity.terminalChatOutput" = false;
        "chat.agent.codeBlockProgress" = false;
        "chat.agent.enabled" = false;
        "chat.agentHost.enabled" = false;
        "chat.agent.maxRequests" = 0;
        "chat.agent.thinking.generateTitles" = false;
        "chat.agentsControl.enabled" = "hidden";
        "chat.agentSkillsLocations" = {
          ".agents/skills" = false;
          ".claude/skills" = false;
          ".github/skills" = false;
          "~/.agents/skills" = false;
          "~/.claude/skills" = false;
          "~/.copilot/skills" = false;
        };
        "chat.checkpoints.enabled" = false;
        "chat.detectParticipant.enabled" = false;
        "chat.disableAIFeatures" = true;
        "chat.editRequests" = "none";
        "chat.extensionTools.enabled" = false;
        "chat.extensionUnification.enabled" = false;
        "chat.implicitContext.enabled" = {
          "panel" = "never";
        };
        "chat.implicitContext.suggestedContext" = false;
        "chat.includeApplyingInstructions" = false;
        "chat.instructionsFilesLocations" = {
          ".github/instructions" = false;
        };
        "chat.mcp.access" = "none";
        "chat.mcp.apps.enabled" = false;
        "chat.mcp.autostart" = "never";
        "chat.mcp.discovery.enabled" = {
          "claude-desktop" = false;
          "cursor-global" = false;
          "cursor-workspace" = false;
          "windsurf" = false;
        };
        "chat.mcp.gallery.enabled" = false;
        # Correct ids for the remote agent host. This block previously carried
        # `chat.remoteAgentHosts.enabled`, which is the LOCALIZATION key, not a setting — VS Code drops
        # unknown ids without warning, so it sat here doing nothing. The real id has NO DOT before
        # `Enabled`. Confirmed against microsoft/vscode at tags 1.129.1 and 1.131.0
        # (`RemoteAgentHostsEnabledSettingId`, `default: true`, scope APPLICATION — so USER settings only,
        # workspace will not take). `chat.agentHost.enabled` above is a different, LOCAL-only gate.
        #
        # THESE DO NOT STOP THE REMOTE AGENT-HOST DOWNLOAD. Tested 2026-07-31 with both set false and
        # verified present in settings.json, VS Code fully quit, remote ~/.vscode-server wiped: the ~635MB
        # agent-host server was fetched anyway. The client log shows why — it is fetched by the CLI
        # bootstrap ~4s BEFORE the workbench process exists. The CLI starts the supervisor itself, reading no
        # setting: unconditionally in 1.129.1 (`cli/src/commands/tunnels.rs:165`), and since 1.133.0 lazily but
        # awaited by `handle_serve` on every connect (unchanged in 1.139.1). vscode PR #316701 gates the CONNECT
        # paths behind the setting, not the INSTALL. Filed upstream as microsoft/vscode#328397.
        #
        # Kept because they are the correct ids and AutoConnect does stop unprompted outbound connections to
        # configured remote agent hosts. The download itself was fixed upstream in 1.147.0 (microsoft/vscode#347743,
        # see `vscode-remote.nix`). Undocumented and tagged experimental upstream — re-check after a VS Code update.
        "chat.remoteAgentHostsEnabled" = false;
        "chat.setupFromDialog" = false;
        "chat.tools.edits.autoApprove" = {
          "**/*" = false;
        };
        "chat.tools.terminal.autoApproveWorkspaceNpmScripts" = false;
        "chat.tools.terminal.enableAutoApprove" = false;
        "chat.tools.todos.showWidget" = false;
        "chat.unifiedAgentsBar.enabled" = false;
        "chat.useAgentSkills" = false;
        "chat.useAgentsMdFile" = false;
        "chat.viewSessions.enabled" = false;
        "dataWrangler.experiments.copilot.enabled" = false;
        "github.copilot.editor.enableAutoCompletions" = false;
        "github.copilot.editor.enableCodeActions" = false;
        "github.copilot.enable" = {
          "*" = false;
          "plaintext" = false;
          "markdown" = false;
          "scminput" = false;
        };
        "github.copilot.nextEditSuggestions.enabled" = false;
        "github.copilot.renameSuggestions.triggerAutomatically" = false;
        "githubPullRequests.codingAgent.autoCommitAndPush" = false;
        "githubPullRequests.codingAgent.codeLens" = false;
        "githubPullRequests.codingAgent.enabled" = false;
        "githubPullRequests.codingAgent.uiIntegration" = false;
        "githubPullRequests.experimental.chat" = false;
        "gitlab.duoChat.enabled" = false;
        "inlineChat.holdToSpeech" = false;
        "inlineChat.lineNaturalLanguageHint" = false;
        "notebook.experimental.generate" = false;
        "python.analysis.aiCodeActions" = {
          "convertFormatString" = false;
          "convertLambdaToNamedFunction" = false;
          "generateDocstring" = false;
          "generateSymbol" = false;
          "implementAbstractClasses" = false;
        };
        "python.experiments.enabled" = false;
        "redhat.telemetry.enabled" = false;
        "remote.SSH.experimental.chat" = false;
        "telemetry.feedback.enabled" = false;
        "terminal.integrated.initialHint" = false;
        "terminal.integrated.suggest.enabled" = false;
        "workbench.commandPalette.showAskInChat" = false;
        "workbench.editor.empty.hint" = "hidden";
        "workbench.settings.showAISearchToggle" = false;
        "workbench.secondarySideBar.defaultVisibility" = "hidden";
      };
    in
    {
      # Wins over the `code` programs.vscode puts on PATH.
      home.packages = [ (pkgs.lib.hiPrio (codeRemoteCheck pkgs "${pkgs.vscode}/bin/code")) ];

      # Remote homes place only these servers; a client outside them downloads one into every home.
      assertions = [
        {
          assertion = builtins.elem pkgs.vscode.rev vscodePlacedCommits;
          message = "VS Code ${pkgs.vscode.version} (${pkgs.vscode.rev}) has no hashed pin: run `vscode-pin` in nix-config's dev shell (modules/home/dev/_vscode-pins.nix)";
        }
        {
          # VS Code offers no way to enable one again from its own interface.
          assertion = blocked == [ ];
          message = "VS Code's `extensions.allowed` disables extensions installed here: ${
            lib.concatMapStringsSep ", " (ext: ext.vscodeExtUniqueId) blocked
          }";
        }
      ];

      programs.vscode = {
        enable = true;
        package = pkgs.vscode;
        mutableExtensionsDir = false;

        profiles = {
          default = {
            enableExtensionUpdateCheck = false;
            enableUpdateCheck = false;

            extensions = [
              # Theme and UI
              catalog."dracula-theme.theme-dracula"
              catalog."pkief.material-icon-theme"
              catalog."pkief.material-product-icons"

              # Language Support
              catalog."jnoortheen.nix-ide"

              # Dev containers
              catalog."ms-vscode-remote.remote-containers"

              # Remote-SSH (devbox VM)
              catalog."ms-vscode-remote.remote-ssh"

              # direnv bridge: extensions see the project devshell PATH (local opens)
              catalog."mkhl.direnv"
            ];

            userSettings = disableAI // {
              # A temp hack to avoid errors for extensions which haven't migrated yet
              # https=//code.visualstudio.com/updates/v1_101#_web-environment-detection
              "extensions.supportNodeGlobalNavigator" = true;

              # Disable telemetry
              "telemetry.telemetryLevel" = "off";

              # VS Code disables an extension whose id is not in the catalog, in remote windows too. Only the id counts:
              # what fixes the content is Nix placing it. No versions, so that a remote home still on the previous
              # catalog keeps its extensions. It also ends the "trust this publisher?" question for these ids.
              "extensions.allowed" = lib.mapAttrs (_: _: true) catalog;

              # Update settings
              "extensions.autoUpdate" = "off";
              "extensions.autoCheckUpdates" = false;
              "update.mode" = "none";

              # Don't recomend to install extensions.
              "extensions.ignoreRecommendations" = true;

              # Remote substrate only (peer of direnv-in-VM): everything else is
              # declared per-project in .vscode/extensions.json
              #"remote.SSH.defaultExtensions" = [ "mkhl.direnv" ];

              # Install remote extensions directly from marketplace instead of copying from localhost
              "remote.SSH.localServerDownload" = "off";

              # vscode tries to shove up copilot up your throat by defaul to remote causing cryptic EntryWriteLocked.
              "remote.defaultExtensionsIfInstalledLocally" = [ ];

              # Let Ctrl+B reach the terminal (tmux prefix) instead of toggling the sidebar
              "terminal.integrated.commandsToSkipShell" = [ "-workbench.action.toggleSidebarVisibility" ];

              # Disable executing script on project startup
              "task.allowAutomaticTasks" = "off";

              "json.schemaDownload.enable" = false;
              "window.openFilesInNewWindow" = "on";
              "window.zoomLevel" = 1;

              # Terminal settings
              "terminal.integrated.shellIntegration.enabled" = false;
              "terminal.integrated.fontFamily" = fontFamily;
              "terminal.integrated.fontSize" = 20;
              "terminal.integrated.fontLigatures.enabled" = true;
              "terminal.integrated.autoReplies" = {
                "Done. Press any key to close the terminal." = "\r";
              };

              # Font settings
              "editor.fontFamily" = fontFamily;
              "editor.fontLigatures" = true;
              "editor.fontSize" = 20;
              "editor.lineHeight" = 30;
              "editor.inlayHints.enabled" = "onUnlessPressed";
              "editor.inlineSuggest.enabled" = true;
              "chat.editor.fontFamily" = fontFamily;
              "debug.console.fontFamily" = fontFamily;
              "debug.console.fontSize" = 20;

              # Go
              "[go]" = {
                "editor.codeActionsOnSave" = {
                  "source.organizeImports" = "explicit";
                };
                "editor.formatOnSave" = true;
                "editor.snippetSuggestions" = "none";
              };
              "go.diagnostic.vulncheck" = "Off";
              "go.coverOnSave" = true;
              "go.coverOnSingleTest" = true;
              "go.coverOnSingleTestFile" = true;
              "go.coverageDecorator" = {
                "coveredBorderColor" = "rgba(64,128,128,0.4)";
                "coveredHighlightColor" = "rgba(64,128,128,0.2)";
                "type" = "highlight";
                "uncoveredBorderColor" = "rgba(128,64,64,0.4)";
                "uncoveredHighlightColor" = "rgba(128,64,64,0.2)";
              };
              "go.delveConfig" = {
                "debugAdapter" = "dlv-dap";
                "showGlobalVariables" = true;
              };
              "go.lintTool" = "golangci-lint";
              "go.testFlags" = [ "-v" ];
              "go.testOnSave" = false;
              "go.toolsManagement.autoUpdate" = false;
              "go.useLanguageServer" = true;

              # jetbrains go
              "intellij.go.region" = "europe";
              "intellij.go.dataSharing" = "anonymous";

              # Rust
              "[rust]" = {
                "editor.defaultFormatter" = "rust-lang.rust-analyzer";
                "editor.formatOnSave" = true;
                "editor.inlayHints.enabled" = "onUnlessPressed";
              };
              "rust-analyzer.cargo.features" = "all";
              "rust-analyzer.check.command" = "clippy";
              "rust-analyzer.check.extraArgs" = [ ];
              "rust-analyzer.completion.autoself.enable" = true;
              "rust-analyzer.hover.actions.enable" = true;
              "rust-analyzer.hover.documentation.enable" = true;
              "rust-analyzer.hover.documentation.keywords.enable" = true;
              "rust-analyzer.hover.actions.implementations.enable" = true;
              "rust-analyzer.hover.actions.references.enable" = true;
              "rust-analyzer.hover.actions.run.enable" = true;
              "rust-analyzer.hover.actions.debug.enable" = true;
              "rust-analyzer.inlayHints.parameterHints.enable" = true;
              "rust-analyzer.inlayHints.renderColons" = true;
              "rust-analyzer.inlayHints.typeHints.enable" = true;
              "rust-analyzer.lens.enable" = true;
              "rust-analyzer.lens.run.enable" = true;
              "rust-analyzer.lens.implementations.enable" = true;
              "rust-analyzer.lens.references.adt.enable" = true;
              "rust-analyzer.lens.references.method.enable" = true;
              "rust-analyzer.lens.references.trait.enable" = true;

              # LLDB
              "lldb.commandCompletions" = true;
              "lldb.evaluateForHovers" = true;
              "lldb.launch.terminal" = "integrated";
              "lldb.suppressMissingSourceFiles" = true;

              # Testing
              "testing.coverageToolbarEnabled" = true;
              "testing.showCoverageInExplorer" = true;
              "coverage-gutters.coverageFileNames" = [
                "coverage.out"
                "coverage.html"
                "lcov.info"
              ];
              "coverage-gutters.showGutterCoverage" = true;
              "coverage-gutters.showLineCoverage" = true;
              "coverage-gutters.showRulerCoverage" = true;
              "coverage-gutters.highlightdark" = "rgba(64,128,64,0.4)";

              # File associations
              "files.associations" = {
                "*.go" = "go";
                "*.rs" = "rust";
              };
              "makefile.configureOnOpen" = false;

              # Theme and icon settings
              # Rounded floating panels: default true by 1.139.1 (was false in 1.133.0); an explicit value beats the experiment.
              "workbench.experimental.modernUI" = false;
              "material-icon-theme.activeIconPack" = "nest";
              "material-icon-theme.files.color" = "#42a5f5";
              "material-icon-theme.folders.color" = "#6bc1ff";
              "material-icon-theme.hidesExplorerArrows" = true;
              "workbench.iconTheme" = "material-icon-theme";
              "workbench.productIconTheme" = "material-product-icons";
              "workbench.colorTheme" = "Dracula Theme";
              "workbench.preferredDarkColorTheme" = "Dracula Theme";
            };
          };
        };
      };
    };
}
