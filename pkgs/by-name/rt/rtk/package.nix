{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  pkg-config,
  sqlite,
  gitMinimal,
  curl,
  jq,
  coreutils,
  writableTmpDirAsHomeHook,
  versionCheckHook,
  nix-update-script,
  # The default build is the Apache-2.0 edition upstream ships as rtk-oss:
  # command rewriting and the built-in output filters. `withEngine = true`
  # enables upstream's default `engine` cargo feature, which links the
  # BUSL-1.1 `rtk-engine` crate (pipelines, the PostToolUse compressor,
  # model routing) and makes the package unfree.
  withEngine ? false,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rtk";
  version = "1.4.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "rtk-ai";
    repo = "rtk";
    tag = "v${finalAttrs.version}";
    hash = "sha256-4YEhT+ATTsIAxdHz6RWZL+KvAVxETXJEjMa5MNLJ1NM=";
  };

  cargoHash = "sha256-j2dmb7a7Yf7jhOn3X1ehHT++jmV4MQTvUCU402AC4z0=";

  buildNoDefaultFeatures = !withEngine;

  postPatch = ''
    substituteInPlace tests/exec_equivalence_test.rs \
      --replace-fail '#!/usr/bin/env bash' '#!${stdenv.shell}'
    substituteInPlace tests/run_shell_test.rs \
      --replace-fail /usr/bin/printf ${lib.getExe' coreutils "printf"} \
      --replace-fail /bin/echo ${lib.getExe' coreutils "echo"} \
      --replace-fail /bin/true ${lib.getExe' coreutils "true"} \
      --replace-fail /bin/false ${lib.getExe' coreutils "false"}
  '';

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];

  buildInputs = [
    sqlite
  ];

  env.LIBSQLITE3_SYS_USE_PKG_CONFIG = "1";
  # Both licenses require their text to accompany every redistributed copy.
  postInstall = ''
    wrapProgram $out/bin/rtk \
      --prefix PATH : ${
        lib.makeBinPath [
          gitMinimal
        ]
      }
    install -Dm444 LICENSE $out/share/licenses/rtk/LICENSE
  ''
  + lib.optionalString withEngine ''
    install -Dm444 engine/LICENSE $out/share/licenses/rtk/LICENSE-ENGINE
  '';

  # The upstream suite depends on timing and the sandbox; passthru.tests runs it.
  doCheck = false;

  nativeCheckInputs = [
    curl
    gitMinimal
    jq
    writableTmpDirAsHomeHook
  ];

  checkFlags = [
    # Waits on a shim subprocess that never gets scheduled inside the build sandbox, so it only ever
    # fails on its own 60s timeout.
    "--skip=signalled_run_still_prints_captured_output"
    # Pass under `cargo test --no-default-features` outside the build sandbox in
    # both the debug and release profiles; fail only inside it.
    "--skip=analytics::gain::tests::test_render_failures_unscoped_labels_are_distinct"
    "--skip=hooks::init::tests::test_atomic_write_drops_special_mode_bits"
    # Four tests that fail on some runs inside the build sandbox, in both
    # editions; no failure in 40 full runs outside it.
    "--skip=cmds::system::ctest_cmd::tests::caps_"
  ];

  __darwinAllowLocalNetworking = true;

  nativeInstallCheckInputs = [
    versionCheckHook
  ];
  doInstallCheck = true;

  passthru = {
    tests.withCheck = finalAttrs.finalPackage.overrideAttrs { doCheck = true; };
    updateScript = nix-update-script {
      # Upstream also publishes `dev-<version>-rc.<n>` prerelease tags.
      extraArgs = [
        "--version-regex"
        "^v([0-9.]+)$"
      ];
    };
  };

  meta = {
    description = "CLI proxy that reduces LLM token consumption by 60-90% on common dev commands";
    homepage = "https://github.com/rtk-ai/rtk";
    changelog = "https://github.com/rtk-ai/rtk/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = with lib.licenses; [ asl20 ] ++ lib.optional withEngine bsl11;
    maintainers = with lib.maintainers; [ GaetanLepage ];
    mainProgram = "rtk";
  };
})
