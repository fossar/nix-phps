nixpkgs:

# These are older versions of PHP removed from Nixpkgs.

final: prev:

let
  packageOverrides = import ./package-overrides.nix prev;

  libxml2_12 = prev.callPackage ./libxml2/2.12.nix { };
  pcre1 = prev.callPackage ./pcre1 { };

  inherit (prev) lib;

  inherit (import ./lib.nix { inherit lib; }) appendStrings mergeEnv;

  inherit (prev.stdenv.cc) isClang;

  # Change to true to force building with Clang, to allow reproducing some Darwin build failures on Linux.
  useClang = false;

  _mkArgs =
    args:

    let
      libxml2 = if lib.versionAtLeast args.version "8.1" then prev.libxml2 else libxml2_12;

      # Use a consistent libxml2 version.
      libxslt =
        (
          if lib.versionAtLeast args.version "8.1" then
            prev.libxslt.override
          else
            prev.callPackage ./libxslt/1.1.43.nix
        )
          { inherit libxml2; };

      pcre2 = if lib.versionAtLeast args.version "7.3" then prev.pcre2 else pcre1;
    in
    {
      inherit packageOverrides libxml2 pcre2;

      phpAttrsOverrides =
        attrs:

        {
          patches =
            attrs.patches or [ ]

            # Avoid state corruption via bailout (CVE-2026-109618, CVE-2026-109619)
            ++ lib.optionals (lib.versions.majorMinor args.version == "7.4") [
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/712e60f9edfd03f0960fc4fc3c2c375f42b90aa2.patch";
                hash = "sha256-hBrt0QH0j6iDQmylpt3Rj//F8266gUeRyHDwxE3DR2A=";
              })
            ]
            ++ lib.optionals (lib.versions.majorMinor args.version == "8.0") [
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/82f8f31b16a035c1b67cc253e79f7cc288f4cc20.patch";
                hash = "sha256-AcxKFJ1pGrTgxvsBu2kXTDAIBMXdRbnQpiG2O8xmxxk=";
              })
            ]
            ++ lib.optionals (lib.versions.majorMinor args.version == "8.1") [
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/1d7dec178a094e6e75b229ce22754045f8c6070a.patch";
                hash = "sha256-qiqMcXTW8jhgPkZCs90m1+BG/4zi0Gxvw8XBLJjZg2I=";
              })
            ]

            ++ lib.optionals (lib.versions.majorMinor args.version == "5.6") [
              # Patch to make it build with autoconf >= 2.72
              # Source: https://aur.archlinux.org/packages/php56-ldap?all_deps=1#comment-954506
              ./patches/php56-autoconf.patch

              # Fix build with Clang 21
              ./patches/php56-ext-ereg-Avoid-K-R-style-function-declarations.patch

              # Fix build of C++ extensions with Clang 21
              # This should be handled by the following patch but zend_hash.h and zend_string.h
              # do not apply cleanly.
              # https://github.com/php/php-src/commit/af66ad28571fc3d55c33bd3b301a5508192bcdac
              ./patches/php56-headers-no-register.patch

              # Remove trailing spaces to allow later patches to apply.
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/b7a7b1a624c97945c0aaa49d46ae996fc0bdb6bc.patch";
                hash = "sha256-seoHNu+8YxyxFRb1MZC2MJEr8n64KvrPs8FtPTjuNJQ=";
                includes = [
                  "main/reentrancy.c"
                ];
              })

              # Fix leak in configure script, required for aa405b7da270595d349d0596ad31305a41d4b1c0.
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/1bdffee820d92f558d883bd1aa41bebc739e2980.patch";
                hash = "sha256-YzrA6vWxTsmby0zCqSiSr5MDqJZwPHsPW0mrGJvc/pQ=";
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "7.1") [
              # Building the bundled intl extension fails with Clang 21
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/af66ad28571fc3d55c33bd3b301a5508192bcdac.patch";
                hash =
                  if lib.versionOlder args.version "7.0" then
                    "sha256-z7AZAjHaox7cqZteYAlYQQqmpFUVCr9wtF5PED1qPcU="
                  else
                    "sha256-Lvt0WJLlHzpCB/3JpVBe75Ljgz1CavBupf8YL8KNX2Y=";
                decode =
                  if lib.versionOlder args.version "7.0" then
                    "sed 's/zend_always_inline/inline/;/register const unsigned char \\*e/{s/$/\\n/}; /\\/main\\/snprintf.h/,$ s/size_t/int/g;s/void \\*))/void * TSRMLS_DC) TSRMLS_DC)/;s/(void);/(TSRMLS_D);/'"
                  else
                    "cat";
                excludes = lib.optionals (lib.versionOlder args.version "7.0") [
                  "ext/standard/php_smart_string.h"
                  # Handled in php56-headers-no-register.patch
                  "Zend/zend_hash.h"
                  "Zend/zend_string.h"
                ];
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "7.2") [
              # Add include guard to php_config.h
              # Prevents linkage issue in C++ extensions on Clang 21
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/8d8d7ed822a01664479aa8e01e3ea05a00c3d628.patch";
                hash = "sha256-wv7gqdYERRRmK46ltZJzTritq5rzffI/FTFPo7dHWQY=";
                decode = "sed 's/configure.ac/configure.in/'";
              })
            ]
            ++ lib.optionals (lib.versions.majorMinor args.version == "7.2") [
              # Building the bundled intl extension fails on Mac OS.
              # See https://bugs.php.net/bug.php?id=76826 for more information.
              (prev.pkgs.fetchurl {
                url = "https://bugs.php.net/patch-display.php?bug_id=76826&patch=bug76826.poc.0.patch&revision=1538723399&download=1";
                hash = "sha256-6JoyxVir3AG3VC6Q0uKrfb/ZFjs9/db+uZg3ssBdqzw=";
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "7.3") [
              # Update autoconf files to prepare for later patches.
              # Picked from https://github.com/php/php-src/commit/4371945b8b71e000ee060b9da668a6eea032df32
              (
                if lib.versionOlder args.version "7.0" then
                  ./patches/php56-autoconf-ifelse.patch
                else if lib.versionOlder args.version "7.1" then
                  ./patches/php70-autoconf-ifelse.patch
                else if lib.versionOlder args.version "7.2" then
                  ./patches/php71-autoconf-ifelse.patch
                else
                  ./patches/php72-autoconf-ifelse.patch
              )

              # Fix sprintf detection
              # https://github.com/php/php-src/commit/aa405b7da270595d349d0596ad31305a41d4b1c0
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/aa405b7da270595d349d0596ad31305a41d4b1c0.patch";
                hash =
                  if lib.versionOlder args.version "7.1" then
                    "sha256-cyjxpX9KATekkdFsmoZN6dxIMDuFpJLKLXBvgobvNc0="
                  else if lib.versionOlder args.version "7.2" then
                    "sha256-OF0jS4SKv+fAA6EMh9D0Vzbx8z5NdkreyKiLAJPozH8="
                  else
                    "sha256-wg2Wk3gjzGAxqCfFa1S7bg5ex4gOR+EJ4XhnVzanPZI=";
                decode =
                  if lib.versionOlder args.version "7.2" then
                    "sed 's/configure.ac/configure.in/;${lib.optionalString (lib.versionOlder args.version "7.1") " s/char buf\\[3\\];/char buf[3]; /; s/if (!dir)/if (!dir) /"}'"
                  else
                    "cat";
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "7.4") [
              # Handle macos versions that don't start with 10.* in libtool.
              # https://github.com/php/php-src/commit/d016434ad33284dfaceb8d233351d34356566d7d
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/d016434ad33284dfaceb8d233351d34356566d7d.patch";
                hash = "sha256-VQfd1sKYX9kzulvnr5CJ0FNl/6Y4mObyzT3GBs4Mq10=";
                includes = [
                  "build/libtool.m4"
                ];
              })

              # Fix build with clang 21
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/2b28f7189144a21e753dbc09efadd571121a82b9.patch";
                hash =
                  if lib.versionOlder args.version "7.0" then
                    "sha256-wajJHBRRi9yvyAiA3ZlOQyn0Xk70U57l4n5TbU8KLxU="
                  else if lib.versionOlder args.version "7.3" then
                    "sha256-neYqTfeTkT+LUqEv8cwTL09EJndQb48suLbVRbbalto="
                  else
                    "sha256-VJBhSc+cta12RcCK42HLhrhEFEpHaN5Rwy/acAGTAsQ=";
                excludes = [
                  "acinclude.m4"
                  "win32/readdir.c"
                ];
                decode =
                  if lib.versionOlder args.version "7.3" then
                    "sed '/int php_scandir/,/size_t/s//int/;/php_gmtime_r/,/#endif/s~~#endif /* BEOS */~${lib.optionalString (lib.versionOlder args.version "7.0") ";s/zend_long maxlifetime/int maxlifetime TSRMLS_DC/;s/zend_stat_t/struct stat/"}'"
                  else
                    "cat";
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "8.1") [
              # Fix build with gcc 15
              # https://github.com/php/php-src/commit/b7356692f69f4ac0a07ea54e83debdd04b426dcb
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/b7356692f69f4ac0a07ea54e83debdd04b426dcb.patch";
                hash =
                  if lib.versionOlder args.version "7.0" then
                    "sha256-purcnjRI1Tc0PeCsAwyWgaa4qBSBXAHDCIckavuhiYg="
                  else
                    "sha256-k1Gao8+zwwydyFQDBtg2SJ/ORsyilSHkb8JhvKiFF8Q=";
                decode =
                  if lib.versionOlder args.version "7.0" then
                    "sed 's/zend_long/long/;s/ZEND_STRTOL_PTR/strtol/;s/ZEND_STRTOUL_PTR/strtoul/'"
                  else
                    "cat";
              })
            ]
            ++ lib.optionals (lib.versionOlder args.version "8.1" && lib.versionAtLeast args.version "7.2") [
              # Fix build with multiple-output libargon2
              # https://github.com/php/php-src/commit/7965bc3656eff9753f45037b2d343017855591ee
              (
                if lib.versionOlder args.version "7.3" then
                  ./patches/php72-argon-pkg-config.patch
                else if lib.versionOlder args.version "7.4" then
                  ./patches/php73-argon-pkg-config.patch
                else
                  prev.pkgs.fetchpatch {
                    url = "https://github.com/php/php-src/commit/7965bc3656eff9753f45037b2d343017855591ee.patch";
                    hash = "sha256-sE7b2XUFXgwA8sXcd+TGSAJE/Y9yXWZpeDi5eSwWBjs=";
                    includes = [
                      "ext/standard/config.m4"
                    ];
                  }
              )
            ]
            ++ lib.optionals (lib.versionOlder args.version "8.2") [
              # Fix build with clang 21
              # https://github.com/php/php-src/commit/04f5da4b772a9d2320e151796a13d800695d3ee5
              (prev.pkgs.fetchpatch {
                url = "https://github.com/php/php-src/commit/04f5da4b772a9d2320e151796a13d800695d3ee5.patch";
                hash =
                  if lib.versionOlder args.version "7.1" then
                    "sha256-mgjlg+8VosOpObBzflidnFRvI8q/ZIhR4YB1RGixDfg="
                  else
                    "sha256-ppLh0LSSEasIF5qL910luXKE7AB2Y33FMOVu5SFir2o=";
                decode = if lib.versionOlder args.version "7.1" then "sed 's/uint32_t/php_uint32/'" else "cat";
              })
            ];

          configureFlags =
            attrs.configureFlags
            ++ lib.optionals (lib.versionOlder args.version "7.4") [
              # phar extension’s build system expects hash or it will degrade.
              "--enable-hash"

              "--enable-libxml"
              "--with-libxml-dir=${libxml2.dev}"
            ]
            ++ lib.optionals (lib.versions.majorMinor args.version == "7.3") [
              # Force use of pkg-config.
              # https://github.com/php/php-src/blob/php-7.3.33/ext/pcre/config0.m4#L14
              "--with-pcre-regex=/usr"
            ]
            ++ lib.optionals (lib.versionOlder args.version "7.3") [
              # Only PCRE 1 supported and no pkg-config.
              "--with-pcre-regex=${pcre1.dev}"
              "PCRE_LIBDIR=${pcre1}"
            ];

          buildInputs =
            attrs.buildInputs
            ++ lib.optionals (lib.versionOlder args.version "7.1") [
              prev.libxcrypt
            ];

          preConfigure =
            lib.optionalString (lib.versionOlder args.version "7.4") ''
              # Workaround “configure: error: Your system does not support systemd.”
              # caused by PHP build system expecting PKG_CONFIG variable to contain
              # an absolute path on PHP ≤ 7.4.
              # Also patches acinclude.m4, which ends up being used by extensions.
              # https://github.com/NixOS/nixpkgs/pull/90249
              for i in $(find . -type f -name "*.m4"); do
                substituteInPlace $i \
                  --replace-quiet 'test -x "$PKG_CONFIG"' 'type -P "$PKG_CONFIG" >/dev/null'
              done
            ''
            + attrs.preConfigure;

          postPatch = appendStrings attrs "postPatch" (
            lib.optional (lib.versionAtLeast args.version "7.3" && lib.versionOlder args.version "7.4") ''
              # Fix “too many arguments to function” error with gcc 15
              substituteInPlace ext/date/php_date.c \
                --replace-fail 'php_time(NULL)' 'php_time()'
            ''
          );

          env = mergeEnv attrs {
            NIX_CFLAGS_COMPILE =
              # Downgrade the following errors to warnings.
              lib.optionals (lib.versionOlder args.version "8.2") [
                "-Wno-compare-distinct-pointer-types"
                "-Wno-implicit-const-int-float-conversion"
                "-Wno-deprecated-declarations"
                "-Wno-incompatible-${lib.optionalString isClang "function-"}pointer-types"
                "-Wno-incompatible-pointer-types-discards-qualifiers"
              ];

            NIX_LDFLAGS =
              lib.optionals (lib.versionOlder args.version "8.0" && prev.stdenv.hostPlatform.isDarwin)
                [
                  # Fix missing symbols
                  "-lresolv"
                ];
          };
        };

      # For passing libxml2 and pcre2 to php-packages.nix.
      callPackage =
        cpFn: cpArgs:

        (prev.callPackage cpFn cpArgs).override (
          prevArgs:

          # Only pass these attributes if the package function actually expects them.
          lib.filterAttrs (key: _v: builtins.hasAttr key prevArgs) (
            {
              inherit libxml2 libxslt pcre2;

              # For passing pcre2 to stuff called with callPackage in php-packages.nix.
              pkgs =
                prev
                // (lib.makeScope prev.newScope (
                  self:
                  {
                    inherit libxml2 libxslt pcre2;
                  }
                  // lib.optionalAttrs useClang {
                    stdenv = prev.clangStdenv;
                  }
                ));
            }
            // lib.optionalAttrs useClang {
              stdenv = prev.clangStdenv;
            }
          )
        );
    }
    // lib.optionalAttrs useClang {
      stdenv = prev.clangStdenv;
    }
    // args;

  generic = "${nixpkgs}/pkgs/development/interpreters/php/generic.nix";
  mkPhp = args: prev.callPackage generic (_mkArgs args);
in
{
  php56 = import ./php/5.6.nix { inherit prev mkPhp; };

  php70 = import ./php/7.0.nix { inherit prev mkPhp; };

  php71 = import ./php/7.1.nix { inherit prev mkPhp; };

  php72 = import ./php/7.2.nix { inherit prev mkPhp; };

  php73 = import ./php/7.3.nix { inherit prev mkPhp; };

  php74 = import ./php/7.4.nix { inherit prev mkPhp; };

  php80 = import ./php/8.0.nix { inherit prev mkPhp; };

  php81 = import ./php/8.1.nix { inherit prev mkPhp; };

  php82 = import ./php/8.2.nix { inherit prev mkPhp; };

  php83 = prev.php83.override {
    inherit packageOverrides;
  };

  php84 = prev.php84.override {
    inherit packageOverrides;
  };

  php85 = prev.php85.override {
    inherit packageOverrides;
  };

  php86 = prev.php86.override {
    inherit packageOverrides;
  };
}
