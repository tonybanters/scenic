{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {
    self,
    nixpkgs,
  }: let
    inherit (nixpkgs) lib;

    applySystems = lib.genAttrs [
      "x86_64-linux"
      "aarch64-linux"
    ];
    eachSystem = f:
      applySystems (system:
        f {
          inherit system;
          pkgs = nixpkgs.legacyPackages.${system};
        });

    # Builds scn with the given libc; libc is passed to the Makefile as LIBC.
    mkScn = {
      stdenv,
      curl,
      pkg-config,
      libc,
    }:
      stdenv.mkDerivation {
        pname = "scn";
        version = "unstable";
        src = self;

        nativeBuildInputs = [pkg-config];
        buildInputs = [curl];

        makeFlags = [
          "LIBC=${libc}"
          "PROFILE=release"
        ];

        installPhase = ''
          runHook preInstall
          install -Dm755 scn $out/bin/scn
          runHook postInstall
        '';

        meta.mainProgram = "scn";
      };
  in {
    formatter = eachSystem ({pkgs, ...}: pkgs.alejandra);

    packages = eachSystem ({pkgs, ...}: let
      scn = pkgs.callPackage mkScn {libc = "glibc";};
      scn-musl = pkgs.pkgsMusl.callPackage mkScn {libc = "musl";};
    in {
      inherit scn scn-musl;
      default = scn;
    });

    devShells = eachSystem ({
      pkgs,
      system,
    }: {
      default = pkgs.mkShell {
        env = {
          CC = pkgs.stdenv.cc;
          MAKEFLAGS = "-j";
          USE_LOCAL_DIRS = true;
        };

        packages = with pkgs; [
          hl-log-viewer
          compiledb
          gcovr
          pkg-config
          (lib.getDev curl)
        ];
      };
    });
  };
}
