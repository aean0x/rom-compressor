{
  description = "ROM batch conversion (CHD/GCZ) with Linux tool chain";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }: let
    system = "x86_64-linux";
    pkgs = import nixpkgs { inherit system; };
    witDeb = pkgs.fetchurl {
      name = "wit.deb";
      url = "https://marquis-ng.github.io/wit-wszst-debs/debian/wit_3.05a~git20220827.fc1c0b8_amd64.deb";
      sha256 = "0ff9wm68xrdfkl6g99flf8ib57j5cpvna3dbrm9gsrc392qh6id9";
    };
    wit = pkgs.runCommand "wit" {
      nativeBuildInputs = [ pkgs.dpkg pkgs.makeWrapper ];
      buildInputs = [ pkgs.ncurses ];
    } ''
      dpkg-deb -x ${witDeb} unpack
      mkdir -p $out/bin
      for bin in wit wwt; do
        cp -p unpack/usr/bin/$bin $out/bin/
        wrapProgram $out/bin/$bin --prefix LD_LIBRARY_PATH : ${pkgs.ncurses.out}/lib
      done
    '';
  in {
    devShells.${system}.default = pkgs.mkShell {
      packages = with pkgs; [
        powershell
        p7zip
        mame-tools
        dolphin-emu
        wit
      ];
      shellHook = ''
        export ROM_COMPRESSOR_NONINTERACTIVE=1
        export PATH="$PATH:${pkgs.dolphin-emu}/bin"
        echo "rom-compressor: pwsh, 7z, chdman, dolphin-tool, wit on PATH"
        echo "  ./rom-compressor-linux.sh -S wii -D /path/to/roms"
      '';
    };
  };
}