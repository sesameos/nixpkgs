{
  lib,
  stdenv,
  buildPythonPackage,
  fetchFromGitHub,
  writableTmpDirAsHomeHook,

  # build-system
  hatchling,
  uv-dynamic-versioning,

  # dependencies
  fastmcp-slim,
  fastmcp-tasks,

  # tests
  coverage,
  dirty-equals,
  fastapi,
  gitMinimal,
  hypothesis,
  inline-snapshot,
  opentelemetry-sdk,
  psutil,
  pytest-asyncio,
  pytest-env,
  pytest-examples,
  pytest-retry,
  pytest-timeout,
  pytest-xdist,
  pytestCheckHook,
  standardwebhooks,
}:

buildPythonPackage (finalAttrs: {
  pname = "fastmcp";
  version = "4.2.11";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "PrefectHQ";
    repo = "fastmcp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Xhx/U6wcmEuBJTBEej5x6GDuWh9ya0BofJyAC5x9/70=";
  };

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail "timeout = 5" "timeout = 50"
    # These markers override the pyproject timeout
    substituteInPlace tests/client/test_stdio.py \
      --replace-fail "@pytest.mark.timeout(15)" "@pytest.mark.timeout(150)"
  '';

  # Rich wraps CLI error output at the terminal width; the sandbox's narrow
  # default splits long build paths and the markup the tests look for.
  # scripts/public_triage.py records `git rev-parse HEAD` and tests/scripts
  # diff git revisions: run the suite in a one-commit repository of the source.
  preCheck = ''
    export COLUMNS=1000
    git init -q
    git -c user.name=nixbld -c user.email=nixbld@localhost add -A
    git -c user.name=nixbld -c user.email=nixbld@localhost commit -q -m source
  '';

  build-system = [
    hatchling
    uv-dynamic-versioning
  ];

  dependencies = [
    fastmcp-slim
  ]
  ++ fastmcp-slim.optional-dependencies.client
  ++ fastmcp-slim.optional-dependencies.server;

  optional-dependencies = {
    anthropic = fastmcp-slim.optional-dependencies.anthropic;
    apps = fastmcp-slim.optional-dependencies.apps;
    azure = fastmcp-slim.optional-dependencies.azure;
    code-mode = fastmcp-slim.optional-dependencies.code-mode;
    jev = fastmcp-slim.optional-dependencies.jev;
    gemini = fastmcp-slim.optional-dependencies.gemini;
    openai = fastmcp-slim.optional-dependencies.openai;
    tasks = [ fastmcp-tasks ];
  };

  pythonImportsCheck = [ "fastmcp" ];

  # The upstream suite depends on timing and the sandbox;
  # mcp-nixos.tests.fastmcp runs it.
  doCheck = false;

  # The dev dependency group: hypothesis runs tests/pbt, coverage backs
  # tests/test_pbt_coverage.py, pytest-env applies the pyproject's
  # FASTMCP_TEST_MODE=1 test environment; tests/scripts run git.
  nativeCheckInputs = [
    coverage
    dirty-equals
    fastapi
    gitMinimal
    hypothesis
    inline-snapshot
    opentelemetry-sdk
    psutil
    pytest-asyncio
    pytest-env
    pytest-examples
    pytest-retry
    pytest-timeout
    pytest-xdist
    pytestCheckHook
    standardwebhooks
    writableTmpDirAsHomeHook
  ]
  ++ finalAttrs.passthru.optional-dependencies.anthropic
  ++ finalAttrs.passthru.optional-dependencies.apps
  ++ finalAttrs.passthru.optional-dependencies.azure
  ++ finalAttrs.passthru.optional-dependencies.code-mode
  ++ finalAttrs.passthru.optional-dependencies.gemini
  ++ finalAttrs.passthru.optional-dependencies.openai
  ++ finalAttrs.passthru.optional-dependencies.tasks
  ++ inline-snapshot.optional-dependencies.dirty-equals;

  disabledTests = [
    # Requires internet access
    "test_github_api_schema_performance"

    # Requires uv
    "test_uv_transport"
    "test_uv_transport_module"
    "test_ephemeral_prepare_removes_temp_dir_when_setup_fails"

    # Requires prefab-ui (optional dependency)
    # https://github.com/NixOS/nixpkgs/pull/510123 adds the prefab-ui package.
    "test_doc_examples_quality"
    "test_run_dev_apps_log_panel_propagation"
    "test_run_dev_apps_with_host"

    # AssertionError: assert 'INFO' == 'DEBUG'
    "test_temporary_settings"

    # Spawning servers from an MCP config file does not work in the sandbox
    "test_run_mcp_config"
    "test_single_server_config_include_tags_filtering"
    "test_single_server_config_transform_added_tags_filtering"

    # Stdio servers spawned by these tests do a real `import fastmcp`, and
    # `stdio_client` does not forward PYTHONPATH to them: "Connection closed"
    "test_closing_the_client_ends_an_active_push_subscription"
    "test_a_close_timeout_ends_an_active_stdio_push_subscription"
    "test_proxy_served_over_stdio_forwards_every_log"
    "TestFastMCPTransportArguments"
    # Same for a plain `python -c` that imports fastmcp_events, which only the
    # pytest pythonpath setting provides
    "test_the_client_side_imports_without_the_server"

    # Subprocess-based multi-client tests fail in the sandbox
    "test_canonical_multi_client_with_transforms"
    "test_multi_client"
    "test_server_starts_without_auth"
    "test_stdio_advertises_list_changed_for_all_components"

    # Unlike the rest of the module, these spawn a server that does a real
    # `import fastmcp`, and `stdio_client` does not forward PYTHONPATH to it
    "TestLogFile"

    # Server startup is flaky when the suite runs with pytest-xdist
    "test_unauthorized_access"

    # Timing-sensitive and flaky
    "test_medium_schema_performance"
    "test_rate_limiting_recovery_over_time"
    "test_rate_limiting_with_different_operations"
    "test_screening_a_long_query_takes_linear_time"
    "test_single_server_per_call_timeout_overrides_entry"
    "test_timeout"
  ]
  ++ lib.optionals stdenv.hostPlatform.isAarch64 [
    # floating point error
    "test_index_retrieval[float32-quantization1-1-metric0-3]"
  ];

  disabledTestPaths = [
    # Every test here spawns a stdio server, which cannot import fastmcp
    # (see TestLogFile)
    "tests/client/test_stdio_session_kwargs.py"

    # Requires prefab-ui (optional dependency)
    "tests/apps"
    "tests/server/http/test_client_supplied_session_id.py"
    "tests/cli/test_apps_dev_server.py"
    "tests/server/test_session_scope.py"
    "tests/test_apps.py"
    "tests/test_apps_prefab.py"
    "tests/test_fastmcp_app.py"
    # Our anthropic version is to new
    "tests/client/sampling/handlers/test_anthropic_handler.py"
    # asserts exact openai patch version
    "tests/utilities/openapi/test_parser.py::TestOpenAPIParser::test_parse_every_openapi31_patch_version"
  ];

  __darwinAllowLocalNetworking = true;

  meta = {
    description = "Fast, Pythonic way to build MCP servers and clients";
    changelog = "https://github.com/PrefectHQ/fastmcp/releases/tag/${finalAttrs.src.tag}";
    homepage = "https://github.com/PrefectHQ/fastmcp";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ GaetanLepage ];
  };
})
