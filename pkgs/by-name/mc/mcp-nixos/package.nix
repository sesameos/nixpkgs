{
  lib,
  fetchFromGitHub,
  python3Packages,
}:
let
  # mcp-nixos >= 3.1 requires fastmcp >= 4, packaged as fastmcp_4 on mcp v2.
  pythonPackages = python3Packages.overrideScope (
    final: prev: {
      fastmcp = final.fastmcp_4;
      fastmcp-slim = final.fastmcp-slim_4;
    }
  );
in
pythonPackages.buildPythonApplication (finalAttrs: {
  pname = "mcp-nixos";
  version = "3.2.2";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "utensils";
    repo = "mcp-nixos";
    tag = "v${finalAttrs.version}";
    hash = "sha256-d7jyohcj0hvMImn9MSUqrJhCR5WQqxcEyjWcLnApLFM=";
  };

  build-system = [ pythonPackages.hatchling ];

  dependencies = with pythonPackages; [
    beautifulsoup4
    fastmcp
    requests
  ];

  nativeCheckInputs = with pythonPackages; [
    pytestCheckHook
    pytest-asyncio
    pytest-cov-stub
  ];

  disabledTestPaths = [
    # Requires network access
    "tests/test_integration.py"
  ];

  pythonImportsCheck = [ "mcp_nixos" ];

  # fastmcp_4 only evaluates in a scope that also selects fastmcp-slim_4, so
  # its own test suite is attached here.
  passthru.tests.fastmcp = pythonPackages.fastmcp.overridePythonAttrs { doCheck = true; };

  meta = {
    description = "MCP server for NixOS";
    homepage = "https://github.com/utensils/mcp-nixos";
    changelog = "https://github.com/utensils/mcp-nixos/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [
      amadejkastelic
      jamesbrink
    ];
    mainProgram = "mcp-nixos";
  };
})
