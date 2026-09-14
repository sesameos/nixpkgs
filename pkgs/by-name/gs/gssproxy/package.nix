{
  lib,
  stdenv,
  fetchFromGitHub,
  autoreconfHook,
  nix-update-script,
  pkg-config,
  gettext,
  ding-libs,
  libkrb5,
  libverto,
  popt,
  systemd,
  keyutils,
  libxml2,
  libxslt,
  docbook-xsl-nons,
  docbook_xml_dtd_44,
  versionCheckHook,
  nixosTests,
}:

let
  docbookFiles = "${docbook-xsl-nons}/share/xml/docbook-xsl-nons/catalog.xml:${docbook_xml_dtd_44}/xml/dtd/docbook/catalog.xml";
in

stdenv.mkDerivation (finalAttrs: {
  pname = "gssproxy";
  version = "0.9.2";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "gssapi";
    repo = "gssproxy";
    tag = "v${finalAttrs.version}";
    hash = "sha256-RcT1ge/XxhTaT9hrvcHElAEAbvOtjqep3kdEw5e7WZY=";
  };

  # The daemon's PID file lives in a systemd-managed runtime directory, so the
  # unit needs no tmpfiles rule and the daemon needs no write access to /run.
  postPatch = lib.optionalString stdenv.hostPlatform.isLinux ''
    substituteInPlace systemd/gssproxy.service.in \
      --replace-fail 'PIDFile=/run/gssproxy.pid' 'PIDFile=/run/gssproxy/gssproxy.pid
    RuntimeDirectory=gssproxy'
  '';

  nativeBuildInputs = [
    autoreconfHook
    docbook-xsl-nons
    docbook_xml_dtd_44
    gettext
    libxml2
    libxslt
    pkg-config
  ];

  buildInputs = [
    # Avoid krb5's bundled libverto, whose built-in backend crashes in
    # verto_cleanup. Both libraries must use the standalone implementation.
    (libkrb5.override { withVerto = true; })
    libverto
    ding-libs
    popt
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    systemd
    keyutils
  ];

  preConfigure = ''
    export SGML_CATALOG_FILES="${docbookFiles}"
  '';

  configureFlags = [
    "--localstatedir=/var"
    "--with-pubconf-path=/etc/gssproxy"
    "--disable-static"
    "--disable-rpath"
    "--without-selinux"
    # Use REMOTE_FIRST behavior: try gssproxy daemon first, fall back to local credentials
    "--with-gpp-default-behavior=REMOTE_FIRST"
    "--with-xml-catalog-path=${docbook-xsl-nons}/share/xml/docbook-xsl-nons/catalog.xml"
  ]
  ++ (
    if stdenv.hostPlatform.isLinux then
      [
        "--with-pid-file=/run/gssproxy/gssproxy.pid"
        "--with-initscript=systemd"
        "--with-systemdunitdir=${placeholder "out"}/lib/systemd/system"
        "--with-systemduserunitdir=${placeholder "out"}/lib/systemd/user"
      ]
    else
      [ "--with-initscript=none" ]
  );

  makeFlags = [
    "sbindir=$(out)/bin"
    "SGML_CATALOG_FILES=${docbookFiles}"
    "VERTO_CFLAGS=${libverto}/include"
    "VERTO_LIBS=${libverto}/lib/libverto.so"
  ];

  installFlags = [
    "pubconfpath=$(out)/etc/gssproxy"
    "gpstatedir=$(out)/var/lib/gssproxy"
    "gpclidir=$(out)/var/lib/gssproxy/clients"
    "logpath=$(out)/var/log/gssproxy"
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    "systemdunitdir=$(out)/lib/systemd/system"
    "systemduserunitdir=$(out)/lib/systemd/user"
  ];

  # Upstream example configurations; the NixOS module composes gssproxy.conf.d
  # from these (NFS client, NFS server, proxymech interposer).
  postInstall = ''
    install -Dm644 examples/gssproxy.conf $out/share/gssproxy/gssproxy.conf
    install -Dm644 examples/99-network-fs-clients.conf $out/share/gssproxy/99-network-fs-clients.conf
    install -Dm644 examples/24-nfs-server.conf $out/share/gssproxy/24-nfs-server.conf
    install -Dm644 examples/proxymech.conf $out/share/gssproxy/proxymech.conf
    find $out -type d -empty -delete
  '';

  doInstallCheck = true;

  nativeInstallCheckInputs = [
    versionCheckHook
  ];

  passthru = {
    tests = lib.optionalAttrs stdenv.hostPlatform.isLinux {
      nfs4-gssproxy = nixosTests.nfs4.gssproxy;
    };
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Privilege-separating proxy for GSSAPI credential handling";
    longDescription = ''
      GSS-Proxy provides an abstraction layer between GSSAPI clients and
      credentials.  For NFS, it enables constrained delegation (S4U2Self
      and S4U2Proxy) so that NFS clients can impersonate users who
      authenticated via SSH public key without a Kerberos TGT.
    '';
    homepage = "https://github.com/gssapi/gssproxy";
    changelog = "https://github.com/gssapi/gssproxy/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    mainProgram = "gssproxy";
    platforms = lib.platforms.all;
    maintainers = with lib.maintainers; [
      jlesquembre
      usrbinkat
    ];
  };
})
