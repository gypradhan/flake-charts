# CHECKS: `nix flake check` proves the framework's behavior — positive (the
# happy path this consumer's instances rely on) and negative (every hard error
# the framework promises stays a hard error). This replaces the README's old
# "try these misconfigurations by hand" verification surface.
#
# Mechanics: the assertions are pure eval-time facts. Each check is a trivial
# runCommand whose env includes the assertion result, so *instantiating* the
# derivation forces every assertion; a failure throws with the failing names.
# The assertion sets live in this module-level let, so the thunks are shared
# across the per-system check instances (evaluated once, not once per system).
#
# Negative cases build throwaway flakes with the same default-catalog shape as a
# resource flake and assert that forcing the relevant output throws (all
# framework validation errors are `throw`-based, which builtins.tryEval catches).
{ lib, inputs, ... }:
let
  fixtureCatalog = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [
      inputs.self.flakeModules.core
      (inputs.import-tree ./fixtures/catalog/nix/components)
      (inputs.import-tree ./fixtures/catalog/nix/profiles)
    ];
  };
  mkFixture = modules:
    let
      fixtureInputs = inputs // { catalog = fixtureCatalog; };
    in
    inputs.flake-parts.lib.mkFlake { inputs = fixtureInputs; } {
      imports = [ inputs.self.flakeModules.core ] ++ modules;
    };
  missingCatalogConsumer = inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [
      inputs.self.flakeModules.core
      inputs.self.flakeModules.defaultCatalogConsumer
    ];
  };
  malformedCatalogConsumer = catalog: inputs.flake-parts.lib.mkFlake {
    inputs = inputs // { inherit catalog; };
  } {
    imports = [ inputs.self.flakeModules.core ];
  };
  catalogWithoutComponents = malformedCatalogConsumer { profiles = fixtureCatalog.profiles; };
  catalogWithoutProfiles = malformedCatalogConsumer { components = fixtureCatalog.components; };
  resourceModules = [
    (inputs.import-tree ./fixtures/resources/nix/hosts)
    (inputs.import-tree ./fixtures/resources/nix/homes)
    (inputs.import-tree ./fixtures/resources/nix/users)
    (inputs.import-tree ./fixtures/resources/nix/dev-shells)
  ];
  flk = mkFixture resourceModules;
  exampleSshKey = "ssh-ed25519 AAAAC3NzaREPLACEMEwithyourrealkey alice@example.com";
  hasPkgNamed = name: lib.any (p: (p.name or "") == name);
  templateRoot = ../templates;
  templateExpectedFiles = {
    catalog = [ "flake.nix" "README.md" "components/.gitkeep" "profiles/.gitkeep" ];
    resources = [ "flake.nix" "README.md" "hosts/.gitkeep" "homes/.gitkeep" "users/.gitkeep" "dev-shells/.gitkeep" ];
    standalone-devshell = [ "flake.nix" ];

    component-devshell = [ "default.nix" ];
    component-nixos = [ "default.nix" ];
    component-darwin = [ "default.nix" ];
    component-homeManager = [ "default.nix" ];
    component-user = [ "default.nix" ];

    profile-devshell = [ "default.nix" ];
    profile-nixos = [ "default.nix" ];
    profile-darwin = [ "default.nix" ];
    profile-homeManager = [ "default.nix" ];
    profile-user = [ "default.nix" ];

    instance-devshell = [ "default.nix" ];
    instance-nixos = [ "default.nix" ];
    instance-darwin = [ "default.nix" ];
    instance-home = [ "default.nix" ];
    instance-user = [ "default.nix" ];
  };
  templateNames = lib.attrNames templateExpectedFiles;
  templateFileExists = templateName: file:
    builtins.pathExists (templateRoot + "/${templateName}/${file}");

  # Narrow repository lint: shipped components should not declare package policy.
  componentRoot = ./fixtures/catalog/nix/components;
  componentNixFiles = dir:
    lib.concatMap
      (name:
        let
          path = dir + "/${name}";
          type = (builtins.readDir dir).${name};
        in
        if type == "directory" then componentNixFiles path
        else lib.optional (type == "regular" && lib.hasSuffix ".nix" name) path)
      (lib.attrNames (builtins.readDir dir));
  componentPolicyOffenders = map
    (path: lib.removePrefix "${componentRoot}/" (toString path))
    (lib.filter
      (path: lib.hasInfix "framework.pkgs" (builtins.readFile path))
      (componentNixFiles componentRoot));

  # ---- positive: the verified happy path -------------------------------------
  positive = {
    shipped-components-declare-no-package-policy =
      if componentPolicyOffenders == [ ] then true
      else throw "component package-policy lint failed; direct framework.pkgs declaration(s): ${lib.concatStringsSep ", " componentPolicyOffenders}";

    catalog-inert =
      fixtureCatalog ? components && fixtureCatalog ? profiles
      && !(fixtureCatalog ? modules)
      && !(fixtureCatalog ? frameworkReport)
      && (fixtureCatalog.nixosConfigurations or { }) == { }
      && (fixtureCatalog.darwinConfigurations or { }) == { }
      && (fixtureCatalog.homeConfigurations or { }) == { }
      && lib.all (shells: shells == { }) (lib.attrValues (fixtureCatalog.devShells or { }));

    # Class-qualified report: alice on all three targets, backup-agent ONLY on
    # the server-role nixos hosts (never darwin.laptop).
    report-shape = flk.frameworkReport.aggregates.user == {
      darwin.laptop = [ "alice" ];
      nixos = {
        example1 = [ "alice" "backup-agent" ];
        web = [ "alice" "backup-agent" ];
      };
    };

    # Tier model: instance values (plain, 100) beat admin's mkDefault wheel.
    alice-groups =
      flk.nixosConfigurations.example1.config.users.users.alice.extraGroups
        == [ "wheel" "video" ];

    # Service profile: no implicit groups; its daemon rides in instance values.
    service-no-groups =
      flk.nixosConfigurations.example1.config.users.users.backup-agent.extraGroups == [ ];
    service-unit-user =
      flk.nixosConfigurations.example1.config.systemd.services.backup-probe.serviceConfig.User
        == "backup-agent";

    # Forward-compatible secret-file REFERENCE, lowered on NixOS only.
    alice-hashed-password-file =
      flk.nixosConfigurations.example1.config.users.users.alice.hashedPasswordFile
        == "/run/secrets/alice-password";
    darwin-no-hashed-password-file =
      (flk.darwinConfigurations.laptop.config.users.users.alice.hashedPasswordFile or null)
        == null;

    # Darwin humans are managed accounts: knownUsers + required uid + ssh keys.
    darwin-known-users =
      lib.elem "alice" flk.darwinConfigurations.laptop.config.users.knownUsers;
    darwin-uid =
      flk.darwinConfigurations.laptop.config.users.users.alice.uid == 1000;
    darwin-ssh-keys =
      flk.darwinConfigurations.laptop.config.users.users.alice.openssh.authorizedKeys.keys
        == [ exampleSshKey ];

    # Output naming: multi-system host-style instances fan out as
    # "<name>@<system>"; single-system keys stay bare. attrNames sorts, so
    # these are exact-key assertions.
    nixos-output-keys =
      lib.attrNames flk.nixosConfigurations
        == [ "example1" "web@aarch64-linux" "web@x86_64-linux" ];
    darwin-output-keys = lib.attrNames flk.darwinConfigurations == [ "laptop" ];
    home-output-keys =
      lib.attrNames flk.homeConfigurations
        == [ "alice" "alice-multi@aarch64-darwin" "alice-multi@x86_64-linux" ];

    # Output key = deployment identity; home.username = USER identity — the
    # logical user, never name@system.
    home-single-username = flk.homeConfigurations.alice.config.home.username == "alice";
    home-multi-username-linux =
      flk.homeConfigurations."alice-multi@x86_64-linux".config.home.username == "alice";
    home-multi-username-darwin =
      flk.homeConfigurations."alice-multi@aarch64-darwin".config.home.username == "alice";
    home-username-has-no-system-suffix =
      !(lib.hasInfix "@" flk.homeConfigurations."alice-multi@x86_64-linux".config.home.username);

    # Profile-owned package policy: the example profiles declare
    # framework.pkgs.{overlays,config} and CONSUME pkgs.policy-marker; each
    # class must deliver the policy-applied pkgs end to end.
    policy-devshell =
      hasPkgNamed "policy-marker" flk.devShells.x86_64-linux.dev.nativeBuildInputs;
    policy-home =
      hasPkgNamed "policy-marker" flk.homeConfigurations.alice.config.home.packages;
    policy-nixos =
      flk.nixosConfigurations.example1.config.environment.etc."policy-marker".source.name
        == "policy-marker"
      && flk.nixosConfigurations.example1.config.nixpkgs.config.allowUnfree == true;
    policy-darwin =
      flk.darwinConfigurations.laptop.config.environment.etc."policy-marker".source.name
        == "policy-marker"
      && flk.darwinConfigurations.laptop.config.nixpkgs.config.allowUnfree == true;

    profiles-export-shape =
      lib.attrNames flk.profiles.devshell == [ "example" "unfree-bad" ]
      && lib.attrNames flk.components.devshell == [ "git" "node" ];

    core-auto-adopts-default-catalog =
      flk.components ? devshell
      && flk.components.devshell ? git
      && flk.profiles ? devshell
      && flk.profiles.devshell ? example;

    templates-exported =
      lib.all (name: inputs.self.templates ? ${name}) templateNames;

    template-files-exist =
      lib.all
        (name: lib.all (templateFileExists name) templateExpectedFiles.${name})
        templateNames;
  };

  # ---- negative: fail-loud behavior may not regress --------------------------
  # `fails` asserts that forcing a path into a fixture's outputs throws.
  fails = v: !(builtins.tryEval (builtins.deepSeq v true)).success;

  # Minimal valid host so reports exist and aggregate machinery runs.
  baseHost.flake.instances.nixos.h1 = {
    profiles = "example";
    systems = [ "x86_64-linux" ];
    roles = [ "server" ];
  };

  negative = {
    # CONTROL: a valid fixture must NOT fail. Guards against the fixture
    # machinery itself breaking, which would make every case below pass
    # vacuously (everything would throw).
    fixture-control-valid-config-evaluates =
      !(fails (builtins.attrNames (mkFixture [ baseHost ]).nixosConfigurations))
      && !(fails (mkFixture [
        baseHost
        { flake.instances.user.u1 = { profiles = "human"; targets.roles = [ "server" ]; }; }
      ]).frameworkReport);

    user-no-targets = fails
      (mkFixture [ baseHost { flake.instances.user.u1 = { profiles = "human"; }; } ])
        .frameworkReport;

    unknown-targets-hosts = fails
      (mkFixture [
        baseHost
        { flake.instances.user.u1 = { profiles = "human"; targets.hosts = [ "webz" ]; }; }
      ]).frameworkReport;

    # Service users are NixOS-only: matching a darwin host is a hard error.
    missing-darwin-fragment = fails
      (mkFixture [{
        flake.instances.darwin.d1 = {
          profiles = "example";
          systems = [ "aarch64-darwin" ];
          roles = [ "server" ];
        };
        flake.instances.user.u1 = { profiles = "service"; targets.roles = [ "server" ]; };
      }]).darwinConfigurations.d1.config.system.stateVersion;

    bad-aggregate-into = fails
      (mkFixture [
        baseHost
        { framework.classes.badagg = { aggregateInto = [ "nixso" ]; mkContribution = _: [ ]; }; }
      ]).frameworkReport;

    aggregate-into-aggregate = fails
      (mkFixture [
        baseHost
        { framework.classes.badagg = { aggregateInto = [ "user" ]; mkContribution = _: [ ]; }; }
      ]).frameworkReport;

    invalid-accepts-class = fails
      (mkFixture [{
        flake.instances.nixos.h1 = {
          profiles = "example";
          systems = [ "x86_64-linux" ];
          accepts.devshell = { };
        };
      }]).nixosConfigurations.h1.config.system.stateVersion;

    unknown-accepts-names = fails
      (mkFixture [{
        flake.instances.nixos.h1 = {
          profiles = "example";
          systems = [ "x86_64-linux" ];
          accepts.user.names = [ "ghost" ];
        };
      }]).nixosConfigurations.h1.config.system.stateVersion;

    zero-systems = fails (builtins.attrNames
      (mkFixture [{
        flake.instances.nixos.h1 = { profiles = "example"; systems = [ ]; };
      }]).nixosConfigurations);

    wrong-kind-targets-on-output-instance = fails (builtins.attrNames
      (mkFixture [{
        flake.instances.nixos.h1 = {
          profiles = "example";
          systems = [ "x86_64-linux" ];
          targets.roles = [ "server" ];
        };
      }]).nixosConfigurations);

    wrong-kind-accepts-on-aggregate-instance = fails
      (mkFixture [
        baseHost
        {
          flake.instances.user.u1 = {
            profiles = "human";
            targets.roles = [ "server" ];
            accepts.user.roles = [ "staff" ];
          };
        }
      ]).frameworkReport;

    wrong-kind-systems-on-aggregate-instance = fails
      (mkFixture [
        baseHost
        {
          flake.instances.user.u1 = {
            profiles = "human";
            targets.roles = [ "server" ];
            systems = [ "x86_64-linux" ];
          };
        }
      ]).frameworkReport;

    # Two instances claiming one output key — proves collision detection uses
    # the same "<name>@<system>" key function as the build.
    output-collision = fails (builtins.attrNames
      (mkFixture [{
        flake.instances.nixos.web = {
          profiles = "example";
          systems = [ "x86_64-linux" "aarch64-linux" ];
        };
        flake.instances.nixos."web@x86_64-linux" = {
          profiles = "example";
          systems = [ "x86_64-linux" ];
        };
      }]).nixosConfigurations);

    # Components are not an instance API: the resolver only reads profiles, so
    # component names fail as unknown profiles.
    component-name-not-instantiable = fails
      (mkFixture [{
        flake.instances.devshell.bad = {
          profiles = "git";
          systems = [ "x86_64-linux" ];
        };
      }]).devShells.x86_64-linux.bad;

    component-name-not-instantiable-for-aggregate = fails
      (mkFixture [
        baseHost
        { flake.instances.user.u1 = { profiles = "base"; targets.roles = [ "server" ]; }; }
      ]).nixosConfigurations.h1.config.system.stateVersion;

    # Darwin human without uid: nix-darwin manages accounts via knownUsers, which
    # needs an explicit uid — the human profile throws its darwin fragment.
    darwin-human-without-uid = fails
      (mkFixture [{
        flake.instances.darwin.d1 = {
          profiles = "example";
          systems = [ "aarch64-darwin" ];
          roles = [ "workstation" ];
        };
        flake.instances.user.u1 = { profiles = "human"; targets.roles = [ "workstation" ]; };
      }]).darwinConfigurations.d1.config.system.stateVersion;

    # Package-policy gate: an unfree package with no allowUnfree policy must throw.
    unfree-without-policy = fails
      (mkFixture [{
        flake.instances.devshell.bad = {
          profiles = "unfree-bad";
          systems = [ "x86_64-linux" ];
        };
      }]).devShells.x86_64-linux.bad;

    default-catalog-consumer-requires-catalog =
      fails missingCatalogConsumer.components;

    core-requires-default-catalog-components =
      fails catalogWithoutComponents.components;

    core-requires-default-catalog-profiles =
      fails catalogWithoutProfiles.profiles;

  };

  assertAll = kind: asserts:
    let failed = lib.attrNames (lib.filterAttrs (_: ok: ok != true) asserts);
    in
    if failed == [ ]
    then "all ${toString (lib.length (lib.attrNames asserts))} ${kind} assertions hold"
    else throw "framework ${kind} checks failed: ${lib.concatStringsSep ", " failed}";
in
{
  perSystem = { pkgs, ... }: {
    checks.framework-positive = pkgs.runCommand "framework-positive"
      { result = assertAll "positive" positive; } ''echo "$result" > $out'';
    checks.framework-negative = pkgs.runCommand "framework-negative"
      { result = assertAll "negative" negative; } ''echo "$result" > $out'';
  };
}
