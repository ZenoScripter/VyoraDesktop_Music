{
  description = "Vyora — independent native Spotify client";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: nixpkgs.legacyPackages.${system};
      version = (builtins.fromTOML (builtins.readFile ./Cargo.toml)).workspace.package.version;

      vyoraFor = system:
        let
          pkgs = pkgsFor system;
          inherit (pkgs) lib;
          runtimeLibs = with pkgs; [
            alsa-lib
            fontconfig
            freetype
            libGL
            libX11
            libXcursor
            libXi
            libXinerama
            libXrandr
            libxkbcommon
            openssl
            vulkan-loader
            wayland
            zlib
            zstd
          ];
        in
        pkgs.rustPlatform.buildRustPackage {
          pname = "vyora";
          inherit version;
          src = self;

          cargoLock.lockFile = ./Cargo.lock;
          cargoBuildFlags = [ "--workspace" ];
          doCheck = false;
          # The build has no repository to ask.
          env.VYORA_COMMIT = self.shortRev or self.dirtyShortRev or "";

          nativeBuildInputs = with pkgs; [
            pkg-config
            makeWrapper
          ];
          buildInputs = with pkgs; [
            alsa-lib
            fontconfig
            freetype
            libGL
            libX11
            libxkbcommon
            openssl
            vulkan-loader
            wayland
            zlib
            zstd
          ];

          postInstall = ''
            install -Dm644 assets/vyora_logo.png \
              $out/share/icons/hicolor/512x512/apps/io.github.zenoscripter.Vyora.png
            install -Dm644 packaging/linux/io.github.zenoscripter.Vyora.desktop \
              $out/share/applications/io.github.zenoscripter.Vyora.desktop
            install -Dm644 packaging/linux/io.github.zenoscripter.Vyora.metainfo.xml \
              $out/share/metainfo/io.github.zenoscripter.Vyora.metainfo.xml

            wrapProgram $out/bin/Vyora \
              --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
          '';

          meta = with lib; {
            description = "Independent native Spotify client with a Liquid Glass UI";
            homepage = "https://github.com/ZenoScripter/Vyora";
            license = with licenses; [ mit cc-by-nc-sa-40 ];
            platforms = platforms.linux;
            mainProgram = "Vyora";
          };
        };
    in
    {
      packages = forAllSystems (system:
        let vyora = vyoraFor system;
        in {
          default = vyora;
          inherit vyora;
        });

      apps = forAllSystems (system:
        let vyora = vyoraFor system;
        in {
          default = {
            type = "app";
            program = "${vyora}/bin/Vyora";
          };
        });

      devShells = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          vyora = vyoraFor system;
        in {
          default = pkgs.mkShell {
            inputsFrom = [ vyora ];
          };
        });

      overlays.default = final: prev: {
        vyora = vyoraFor final.stdenv.hostPlatform.system;
      };
    };
}
