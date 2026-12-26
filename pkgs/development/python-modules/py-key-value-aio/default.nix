{
  lib,
  buildPythonPackage,
  fetchFromGitHub,

  # build-system
  uv-build,

  # dependencies
  beartype,
  typing-extensions,

  # optional-dependencies
  # memory
  cachetools,
  # disk
  diskcache,
  pathvalidate,
  # filetree
  aiofile,
  anyio,
  # redis
  redis,
  # mongodb
  pymongo,
  # valkey
  # valkey-glide,
  # vault
  hvac,
  # types-hvac,
  # memcached
  aiomcache,
  # elasticsearch
  elasticsearch,
  aiohttp,
  # opensearch
  opensearch-py,
  # dynamodb, s3
  aiobotocore,
  types-aiobotocore-dynamodb,
  types-aiobotocore-s3,
  # azure-tables
  azure-data-tables,
  azure-core,
  # keyring, keyring-linux
  keyring,
  # pydantic
  pydantic,
  # rocksdb
  rocksdict,
  # duckdb
  duckdb,
  pytz,
  # postgresql
  asyncpg,
  # firestore
  google-cloud-firestore,
  google-auth,
  # wrappers-encryption
  cryptography,

  # tests
  dirty-equals,
  inline-snapshot,
  pytest-asyncio,
  pytestCheckHook,
}:

buildPythonPackage (finalAttrs: {
  pname = "py-key-value-aio";
  version = "0.5.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "strawgate";
    repo = "py-key-value";
    tag = finalAttrs.version;
    hash = "sha256-wZFmT0juml528hS9gPNAQ6AWkEGKo6zACSsgZzz2Zmc=";
  };

  # Tests fail when using pytest-xdist ('Worker crashes')
  # https://github.com/strawgate/py-key-value/issues/266
  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail \
        '"-n=auto",' "" \
      --replace-fail \
        '"--dist=loadfile",' "" \
      --replace-fail \
        "uv_build>=0.11.4,<0.12" uv_build
  '';

  build-system = [
    uv-build
  ];

  dependencies = [
    beartype
    typing-extensions
  ];

  optional-dependencies = {
    memory = [
      cachetools
    ];
    disk = [
      diskcache
      pathvalidate
    ];
    filetree = [
      aiofile
      anyio
    ];
    redis = [
      redis
    ];
    mongodb = [
      pymongo
    ];
    valkey = [
      # valkey-glide (unpackaged)
    ];
    vault = [
      hvac
      # types-hvac (unpackaged)
    ];
    memcached = [
      aiomcache
    ];
    elasticsearch = [
      elasticsearch
      aiohttp
    ];
    opensearch = [
      opensearch-py
    ]
    ++ opensearch-py.optional-dependencies.async;
    dynamodb = [
      # types-aiobotocore-lite (unpackaged); its aiobotocore extra:
      aiobotocore
      types-aiobotocore-dynamodb
    ];
    s3 = [
      # types-aiobotocore-lite (unpackaged); its aiobotocore extra:
      aiobotocore
      types-aiobotocore-s3
    ];
    azure-tables = [
      azure-data-tables
      azure-core
    ];
    keyring = [
      keyring
    ];
    # Alias of keyring; no dbus-python since 0.5.0.
    keyring-linux = [
      keyring
    ];
    pydantic = [
      pydantic
    ];
    aerospike = [
      # aerospike (unpackaged)
    ];
    rocksdb = [
      rocksdict
    ];
    duckdb = [
      duckdb
      pytz
    ];
    chdb = [
      # chdb (unpackaged)
    ];
    postgresql = [
      asyncpg
    ];
    firestore = [
      google-cloud-firestore
      google-auth
    ];
    wrappers-encryption = [
      cryptography
    ];
  };

  # Prevent Beartype's import hook from writing non-reproducible bytecode.
  env.PYTHONDONTWRITEBYTECODE = 1;

  pythonImportsCheck = [ "key_value.aio" ];

  nativeCheckInputs = [
    dirty-equals
    inline-snapshot
    pytest-asyncio
    pytestCheckHook
  ]
  ++ finalAttrs.passthru.optional-dependencies.filetree
  ++ finalAttrs.passthru.optional-dependencies.memory
  ++ finalAttrs.passthru.optional-dependencies.pydantic
  # tests/stores/filetree imports the encryption wrapper
  ++ finalAttrs.passthru.optional-dependencies.wrappers-encryption;

  pytestFlags = [
    "tests/stores/filetree"
    "tests/stores/memory"
  ];

  meta = {
    description = "Async Key-Value";
    homepage = "https://github.com/strawgate/py-key-value";
    changelog = "https://github.com/strawgate/py-key-value/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ GaetanLepage ];
  };
})
