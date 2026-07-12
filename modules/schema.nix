# The framework core: the options that define and enforce the schema, the
# output fan-out engine, and the aggregation engine.
#
# Three public authoring surfaces exist:
#   * flake.components.<class>.<name> — building blocks only profiles import
#   * flake.profiles.<class>.<name>   — instantiable catalog API
#   * flake.instances.<class>.<name>  — concrete resources
#
# Aggregate classes: a class may declare `aggregateInto` instead of producing
# flake outputs. Its instances then contribute module fragments into every
# matching instance of the target classes (users -> hosts is the shipped
# example). The engine never learns what a "user" is; it moves opaque module
# lists.
#
# Matching is intersection-based and symmetric on `roles`:
#   * every instance carries `roles`, its identity labels;
#   * an aggregate instance's `targets.roles` are matched against the target's roles;
#   * a target's `accepts.<class>.roles` are matched against the aggregate
#     instance's own roles.
# You always match the other side's `roles`.
#
# Precedence note (ownership rule): the final module list is
#   resolved profiles ++ [ instance values ] ++ aggregate contributions
# and that order does not decide precedence — module-system priorities do
# (mkForce 50 > plain 100 > mkDefault 1000 > option default 1500). Host values
# are not the override surface for user-owned config: if both plain-assign the
# same scalar option, evaluation throws a conflict, which is desired. It forces
# the setting to its rightful owner (host policy in host values, user policy in
# user values/profiles).
{ lib, config, inputs, ... }:

let
  inherit (lib) mkOption types mkMerge;
  inherit (lib.strings) escapeNixIdentifier;

  # A class registration: either an output class (outputAttr + mkInstance) or
  # an aggregate class (aggregateInto + mkContribution).
  classSubmodule = types.submodule {
    options = {
      systems = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Default systems that instances of this class fan out over (output classes only).";
      };
      outputAttr = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = ''Flake output this class writes into, e.g. "nixosConfigurations". Required unless aggregateInto is set.'';
      };
      perSystemOutput = mkOption {
        type = types.bool;
        default = false;
        description = ''
          When true the result nests as <outputAttr>.<system>.<name> (devShells
          style, since the flake schema already keys those by system). When false
          it is a host-style <outputAttr>.<name> — fanned out as
          <outputAttr>."<name>@<system>" when the instance has multiple systems.
        '';
      };
      mkInstance = mkOption {
        type = types.nullOr (types.functionTo types.raw);
        default = null;
        description = "Output-class builder, called as { name, system, modules }: <flake output value>.";
      };
      aggregateInto = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = ''
          Names of output classes this class contributes into. Non-empty makes
          this an aggregate class: its instances produce no flake outputs;
          instead mkContribution's fragments are appended to matching target
          instances. Cascading (aggregating into another aggregate class) is a
          hard error.
        '';
      };
      mkContribution = mkOption {
        type = types.nullOr (types.functionTo types.raw);
        default = null;
        description = ''
          Aggregate-class builder, called once per (instance x target class) as
          { name, targetClass, modules, values }: -> [ module ]. Contributions
          are memoized across hosts (they may not depend on the specific host).
        '';
      };
      moduleNamespace = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = ''
          flake.profiles.<namespace> this class resolves instance `profiles`
          names against; null = the class name itself. Needed when the module
          system's class tag must differ from the public class name:
          modules are tagged with _class = <attr>, and some builders type-check
          it (home-manager requires class "homeManager"), so the "home" class
          reads profiles from flake.profiles.homeManager.
        '';
      };
    };
  };

  # An instance = a named resource. Output-class instances become flake outputs;
  # aggregate-class instances declare `targets` and land inside matching targets.
  instanceSubmodule = types.submodule {
    options = {
      profiles = mkOption {
        type = types.either types.str (types.listOf types.str);
        description = "Name(s) of profiles in this class's catalog to instantiate (string or list).";
      };
      systems = mkOption {
        type = types.nullOr (types.listOf types.str);
        default = null;
        description = "Systems to build for; null inherits the class default (output classes only).";
      };
      values = mkOption {
        type = types.deferredModule;
        default = { };
        description = ''
          Tier-3 overrides. Plain assignments here (priority 100) beat a
          profile's lib.mkDefault policy (1000) and a component's option
          default (1500). mkForce (50) is the explicit escape hatch. Note that
          PRIORITIES decide precedence, never position in the module list.
        '';
      };
      roles = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = ''
          Identity labels of this instance (a "role" such as "server" or
          "staff"). Matching always reads the other side's roles: aggregate
          targets.roles match a host's roles; a host's accepts.<class>.roles
          match the aggregate instance's roles.
        '';
      };
      targets = mkOption {
        type = types.submodule {
          options = {
            hosts = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Framework instance names to land on — never flake output keys (a multi-system host is one name).";
            };
            roles = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Land on every target instance carrying at least one of these roles.";
            };
            allHosts = mkOption {
              type = types.bool;
              default = false;
              description = "Explicit everywhere-switch. An aggregate instance with no targets at all is a hard error.";
            };
          };
        };
        default = { };
        description = "Where an aggregate-class instance wants to land (meaningless on output-class instances).";
      };
      accepts = mkOption {
        type = types.attrsOf (types.submodule {
          options = {
            names = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Aggregate instance names this target admits.";
            };
            roles = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Admit aggregate instances carrying at least one of these identity roles.";
            };
          };
        });
        default = { };
        description = ''
          Target-side gate, keyed by aggregate class name (accepts.user = ...).
          Empty/omitted = accept everything that targeted me; otherwise an
          aggregate instance must match names or roles to land (intersection
          semantics: both sides must agree).
        '';
      };
    };
  };

  addModuleInfo = kind: class: moduleName:
    if class == "generic" then
      module: module
    else
      module: { ... }: {
        _class = class;
        _file = "#${kind}.${escapeNixIdentifier class}.${escapeNixIdentifier moduleName}";
        imports = [ module ];
      };

  moduleGroupOption = kind: mkOption {
    type = types.lazyAttrsOf (types.lazyAttrsOf types.deferredModule);
    default = { };
    description = "Class-qualified ${kind} published by this flake.";
    apply = lib.mapAttrs (class: lib.mapAttrs (addModuleInfo kind class));
  };

  instancesOf = className: config.flake.instances.${className} or { };

  registeredClasses = lib.concatStringsSep ", " (lib.attrNames config.framework.classes);

  # ---- class registry invariants ---------------------------------------------
  # Each class kind has required fields (the submodule keeps them nullable only
  # because the two kinds need different ones). A class missing its kind's
  # fields would otherwise surface as a cryptic null-call far from the
  # definition. Forced effectively eagerly: allClassSystems reads every class
  # and flake-parts always evaluates `systems`.
  checkedClasses = lib.mapAttrs
    (name: c:
      if c.aggregateInto != [ ] then
        (if c.mkContribution == null
        then throw "framework: aggregate class '${name}' must set mkContribution."
        else c)
      else if c.outputAttr == null || c.mkInstance == null
      then throw "framework: output class '${name}' must set outputAttr and mkInstance (or set aggregateInto to make it an aggregate class)."
      else c)
    config.framework.classes;

  # ---- aggregate-class registry checks (typos, cascading) -------------------
  aggregateClasses = lib.filterAttrs (_: c: c.aggregateInto != [ ]) checkedClasses;

  checkedAggregateClasses = lib.mapAttrs
    (aggName: aggClass: aggClass // {
      aggregateInto = map
        (targetName:
          let
            target = checkedClasses.${targetName} or
              (throw "framework: class '${aggName}' aggregates into unknown class '${targetName}'. Registered classes: ${registeredClasses}");
          in
          if target.aggregateInto != [ ]
          then throw "framework: class '${aggName}' aggregates into '${targetName}', which is itself an aggregate class — cascading aggregation is not supported."
          else targetName)
        aggClass.aggregateInto;
    })
    aggregateClasses;

  # ---- shared helpers --------------------------------------------------------
  resolveProfiles = className: class: instName: inst:
    let
      namespace = if class.moduleNamespace != null then class.moduleNamespace else className;
      catalog = config.flake.profiles.${namespace} or { };
      names = lib.toList inst.profiles;
      profileNames = lib.attrNames catalog;
    in
    map
      (profileName:
        if !(catalog ? ${profileName}) then
          throw ("framework: instance '${className}.${instName}' requests profile "
            + "'${profileName}', but the '${namespace}' catalog exports these profiles: "
            + lib.concatStringsSep ", " profileNames)
        else catalog.${profileName})
      names;

  # Aggregate-instance sanity: must target SOMETHING, named hosts must exist,
  # and output-class-only fields (accepts, systems) are rejected — silently
  # ignoring them would hide typos and wrong mental models.
  checkAggInstance = aggName: aggClass: instName: inst:
    let
      t = inst.targets;
      knownTargets = lib.concatMap (tc: lib.attrNames (instancesOf tc)) aggClass.aggregateInto;
      unknown = lib.subtractLists knownTargets t.hosts;
    in
    if !t.allHosts && t.hosts == [ ] && t.roles == [ ] then
      throw "framework: instance '${aggName}.${instName}' declares no targets. Set targets.hosts, targets.roles, or targets.allHosts = true."
    else if inst.accepts != { } then
      throw "framework: aggregate instance '${aggName}.${instName}' sets accepts, but accepts only applies to output (target) instances."
    else if inst.systems != null then
      throw "framework: aggregate instance '${aggName}.${instName}' sets systems, but aggregate instances produce no outputs to fan out — systems only apply to output-class instances."
    else if unknown != [ ] then
      throw ("framework: instance '${aggName}.${instName}' targets unknown host(s): ${lib.concatStringsSep ", " unknown}. "
        + "Known instances of ${lib.concatStringsSep "/" aggClass.aggregateInto}: ${lib.concatStringsSep ", " knownTargets}")
    else inst;

  # The matching function — intersection semantics, one definition. Used by both
  # the fan-out engine and frameworkReport, so the report can never lie.
  matches = aggName: aggInstName: aggInst: targetName: targetInst:
    let
      t = aggInst.targets;
      a = targetInst.accepts.${aggName} or { names = [ ]; roles = [ ]; };
      wants =
        t.allHosts
        || lib.elem targetName t.hosts
        || lib.intersectLists t.roles targetInst.roles != [ ];
      accepted =
        (a.names == [ ] && a.roles == [ ])
        || lib.elem aggInstName a.names
        || lib.intersectLists aggInst.roles a.roles != [ ];
    in
    wants && accepted;

  # Target-side gate sanity: accepts.<A> only makes sense if A aggregates into
  # this class, and accepts.<A>.names must reference declared instances (roles
  # stay free-form labels by design). Forced (deepSeq) by buildInstance.
  checkAccepts = className: instName: inst:
    lib.mapAttrs
      (aggName: gate:
        let
          agg = checkedAggregateClasses.${aggName} or
            (throw ("framework: instance '${className}.${instName}' declares accepts.${aggName}, but '${aggName}' "
              + "is not an aggregate class. Aggregate classes: ${lib.concatStringsSep ", " (lib.attrNames checkedAggregateClasses)}"));
          knownNames = lib.attrNames (instancesOf aggName);
          unknownNames = lib.subtractLists knownNames gate.names;
        in
        if !(lib.elem className agg.aggregateInto)
        then throw ("framework: instance '${className}.${instName}' declares accepts.${aggName}, but class '${aggName}' "
          + "only aggregates into: ${lib.concatStringsSep ", " agg.aggregateInto}")
        else if unknownNames != [ ]
        then throw ("framework: instance '${className}.${instName}' declares accepts.${aggName}.names with unknown "
          + "instance(s): ${lib.concatStringsSep ", " unknownNames}. Known ${aggName} instances: ${lib.concatStringsSep ", " knownNames}")
        else true)
      inst.accepts;

  # Contributions, memoized per (aggregate instance x target class). Laziness of
  # this attrset IS the memoization: hosts share one evaluation — O(users x
  # classes), never O(users x hosts).
  contributions = lib.mapAttrs
    (aggName: aggClass:
      lib.mapAttrs
        (instName: inst:
          lib.genAttrs aggClass.aggregateInto (targetClass:
            aggClass.mkContribution {
              name = instName;
              inherit targetClass;
              modules = resolveProfiles aggName aggClass instName inst;
              values = inst.values;
            }))
        (instancesOf aggName))
    checkedAggregateClasses;

  # All aggregate fragments destined for one target instance.
  contributionsForTarget = className: instName: inst:
    lib.concatLists (lib.mapAttrsToList
      (aggName: aggClass:
        if !(lib.elem className aggClass.aggregateInto) then [ ]
        else
          lib.concatLists (lib.mapAttrsToList
            (aggInstName: aggInst:
              let checked = checkAggInstance aggName aggClass aggInstName aggInst; in
              if matches aggName aggInstName checked instName inst
              then contributions.${aggName}.${aggInstName}.${className}
              else [ ])
            (instancesOf aggName)))
      checkedAggregateClasses);

  # ---- fan-out (output classes only) -----------------------------------------
  systemsFor = class: inst: if inst.systems != null then inst.systems else class.systems;

  # The output-key function: single source of truth for output naming, used by
  # both output construction and collision detection so they can never drift.
  # Instance name = logical identity; system = deployment target:
  #   perSystemOutput        -> <name>             (nested under <outputAttr>.<system>)
  #   host-style, one system -> <name>             (nixosConfigurations.example1)
  #   host-style, fanned out -> "<name>@<system>"  (nixosConfigurations."web@x86_64-linux")
  outputKeyOf = class: instName: systems: system:
    if !class.perSystemOutput && lib.length systems > 1
    then "${instName}@${system}"
    else instName;

  # Full flake-output path — only for collision detection and its error message.
  outputPathOf = class: instName: systems: system:
    if class.perSystemOutput
    then "${class.outputAttr}.${system}.${outputKeyOf class instName systems system}"
    else "${class.outputAttr}.${outputKeyOf class instName systems system}";

  # The enumeration of output-producing instances — one record per instance,
  # shared by output construction and collision detection. Instance guardrails
  # live here, so they fire as soon as any flake output (or the collision
  # guard) is forced: an instance may not silently vanish via zero systems, and
  # aggregate-only fields are rejected. Aggregate instances are skipped: they
  # have no outputs of their own.
  outputInstances = lib.concatLists (lib.mapAttrsToList
    (className: insts:
      let
        class = checkedClasses.${className} or
          (throw "framework: instances declared for class '${className}', which no class file registered. Registered classes: ${registeredClasses}");
      in
      if class.aggregateInto != [ ] then [ ]
      else lib.mapAttrsToList
        (instName: inst:
          let
            systems = systemsFor class inst;
            t = inst.targets;
          in
          if systems == [ ] then
            throw "framework: instance '${className}.${instName}' resolves to zero systems. Set systems = [ ... ] or give the class a non-empty default."
          else if t.allHosts || t.hosts != [ ] || t.roles != [ ] then
            throw "framework: output instance '${className}.${instName}' sets targets, but targets only apply to aggregate-class instances."
          else { inherit className class instName inst systems; })
        insts)
    config.flake.instances);

  outputEntriesFor = { className, class, instName, inst, systems }:
    let
      modules =
        resolveProfiles className class instName inst
        ++ [ inst.values ]
        ++ contributionsForTarget className instName inst;
      checked = checkAccepts className instName inst;
      entryFor = system:
        let
          key = outputKeyOf class instName systems system;
        in
        {
          inherit key system;
          inherit (class) outputAttr perSystemOutput;
          value = builtins.deepSeq checked
            (class.mkInstance { name = instName; inherit system modules; });
        };
    in
    map entryFor systems;

  # Every output-class instance -> one entry per generated flake output key.
  outputEntries = lib.concatMap outputEntriesFor outputInstances;

  # Output key collision guard: two instances (or fan-out keys) may never claim
  # the same flake output attribute. Same enumeration, same key function as the
  # build above.
  outputPaths = map
    (entry:
      if entry.perSystemOutput
      then "${entry.outputAttr}.${entry.system}.${entry.key}"
      else "${entry.outputAttr}.${entry.key}")
    outputEntries;

  duplicateKeys = lib.attrNames (lib.filterAttrs (_: n: n > 1)
    (lib.foldl' (acc: k: acc // { ${k} = (acc.${k} or 0) + 1; }) { } outputPaths));

  checkedOutputEntries =
    if duplicateKeys == [ ] then outputEntries
    else throw "framework: output key collision: ${lib.concatStringsSep ", " duplicateKeys}";

  entriesByOutputAttr = lib.groupBy (entry: entry.outputAttr) checkedOutputEntries;

  outputValueFor = entries:
    if (builtins.head entries).perSystemOutput then
      let
        systems = lib.unique (map (entry: entry.system) entries);
        entriesForSystem = system: lib.filter (entry: entry.system == system) entries;
        attrsFor = entries': builtins.listToAttrs
          (map (entry: { name = entry.key; value = entry.value; }) entries');
      in
      lib.genAttrs systems (system: attrsFor (entriesForSystem system))
    else
      builtins.listToAttrs
        (map (entry: { name = entry.key; value = entry.value; }) entries);

  generatedOutputs =
    if config.flake.instances == { } then { }
    else lib.mapAttrs (_: outputValueFor) entriesByOutputAttr // { frameworkReport = report; };

  # ---- frameworkReport ---------------------------------------------------------
  # Pure data, computed with the same `matches` function as the engine, so it
  # can only state what the matcher knows. Engine-generic and class-qualified:
  # nixos.laptop and darwin.laptop are distinct targets.
  # frameworkReport.aggregates.<aggregateClass>.<targetClass>.<targetInstance> = [ names ];
  # for the user class this is exactly "usersByHost", per host class.
  report = {
    aggregates = lib.mapAttrs
      (aggName: aggClass:
        lib.genAttrs aggClass.aggregateInto (targetClass:
          lib.mapAttrs
            (targetName: targetInst:
              lib.attrNames (lib.filterAttrs
                (aggInstName: aggInst:
                  matches aggName aggInstName
                    (checkAggInstance aggName aggClass aggInstName aggInst)
                    targetName targetInst)
                (instancesOf aggName)))
            (instancesOf targetClass)))
      checkedAggregateClasses;
  };

  # flake-parts still wants a `systems` list; aggregate classes contribute none.
  # Reading every class through checkedClasses is what makes the class registry
  # invariants effectively eager.
  allClassSystems = lib.unique
    (lib.concatMap (c: c.systems) (lib.attrValues checkedClasses));

  classOutputAttrs = lib.unique
    (lib.concatMap
      (c: lib.optional (c.aggregateInto == [ ] && c.outputAttr != null) c.outputAttr)
      (lib.attrValues checkedClasses));

  isEmptyClassOutput = name: value:
    lib.elem name classOutputAttrs
    && (value == { } || (lib.isAttrs value && lib.all (inner: inner == { }) (lib.attrValues value)));

  baseProcessedFlake = lib.filterAttrs
    (name: value: !(isEmptyClassOutput name value))
    (removeAttrs config.flake [ "instances" ]);
in
{
  options = {
    flake.components = moduleGroupOption "components";
    flake.profiles = moduleGroupOption "profiles";
    flake.instances = mkOption {
      type = types.attrsOf (types.attrsOf instanceSubmodule);
      default = { };
      description = "flake.instances.<class>.<name> — one concrete resource each.";
    };

    framework.classes = mkOption {
      type = types.attrsOf classSubmodule;
      default = { };
      description = "Registry of output and aggregate classes. One class file adds one entry.";
    };

  };

  config = {
    systems = allClassSystems;

    # `flake.instances` is an authoring input, not a final flake output. Dynamic
    # generated output names are emitted through processedFlake after flake-parts
    # has merged the authoring surface.
    processedFlake = baseProcessedFlake // generatedOutputs;
  };
}
