# based on libxslt from nixpkgs in version 1.1.43
# contributors to original nixpkgs libxslt pakage:
# Adam Joseph , Alexis Hildebrandt , Alyssa Ross , Armijn Hemel , Artturin ,
# Astro , Ben Gamari , Ben Siraphob , Daiderd Jordan , Dan Peebles , Danny
# Wilson , David McFarland , Dmitry Bogatov , Dmitry Kalinkin , Domen Kožar ,
# Eelco Dolstra , Eric Litak , Franz Pletz , Frederik Rietdijk , Ihar
# Hrachyshka , Ivan Babrou , Jan Tojnar , John Ericson , Jörg Thalheim , K900 ,
# Luca Bruno , Marek Mahut , Markus Sütter , Martin Weinelt , Matthew Bauer ,
# Michael Daniels , Michael Raskin , Michael Reilly , Peter Simons , Pjotr
# Prins , R. RyanTM , Rickard Nilsson , Robert Scott , Sandro Jäckel , Sergei
# Trofimovich , Tuomas Tynkkynen , Vladimír Čunát , Will Dietz , Wolfgang
# Walther , Yves Fischer , adisbladis , c0bw3b , volth
{
  lib,
  stdenv,
  fetchurl,
  fetchpatch,
  pkg-config,
  autoreconfHook,
  libxml2,
  findXMLCatalogs,
  gettext,
  libgcrypt,
  cryptoSupport ? false,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libxslt";
  version = "1.1.43";

  outputs = [
    "bin"
    "dev"
    "out"
    "doc"
    "devdoc"
  ];
  outputMan = "bin";

  src = fetchurl {
    url = "mirror://gnome/sources/libxslt/${lib.versions.majorMinor finalAttrs.version}/libxslt-${finalAttrs.version}.tar.xz";
    hash = "sha256-Wj1rODylr8I1sXERjpD1/2qifp/qMwMGUjGm1APwGDo=";
  };

  patches = [
    # Fix use-after-free with key data stored cross-RVT
    # https://gitlab.gnome.org/GNOME/libxslt/-/issues/144
    # Source: https://gitlab.gnome.org/GNOME/libxslt/-/merge_requests/77
    (fetchpatch {
      url = "https://raw.githubusercontent.com/NixOS/nixpkgs/6fe92b4813208e8c6674f6113576ebcc6903f557/pkgs/development/libraries/libxslt/77-Use-a-dedicated-node-type-to-maintain-the-list-of-cached-rv-ts.patch";
      hash = "sha256-VzwiAhNGXoQvKtX4o0Nzo0q0tZhTkajuMmxrmT50Uk4=";
    })
  ];

  strictDeps = true;

  nativeBuildInputs = [
    pkg-config
    autoreconfHook
  ];

  buildInputs = [
    libxml2.dev
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    gettext
  ]
  ++ lib.optionals cryptoSupport [
    libgcrypt
  ];

  propagatedBuildInputs = [
    findXMLCatalogs
  ];

  configureFlags = [
    "--without-debug"
    "--without-python"
    (lib.withFeature cryptoSupport "crypto")
  ];

  enableParallelBuilding = true;

  postFixup = ''
    moveToOutput bin/xslt-config "$dev"
    moveToOutput lib/xsltConf.sh "$dev"
  '';

  meta = with lib; {
    homepage = "https://gitlab.gnome.org/GNOME/libxslt";
    description = "C library and tools to do XSL transformations";
    license = licenses.mit;
    platforms = platforms.all;
    maintainers = with maintainers; [ jtojnar ];
    # broken = pythonSupport && !libxml2.pythonSupport; # see #73102 for why this is not an assert
  };
})
