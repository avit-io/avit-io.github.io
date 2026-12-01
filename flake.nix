{
  description = "avit-io.github.io";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.2511.912939";
    piforge = {
      url   = "github:avit-io/piforge";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    bottega.url = "github:avit-io/bottega";
  };

  outputs = { self, nixpkgs, piforge, bottega }:
    let
      system = "x86_64-linux";
    in
    {
      # Gli strumenti che non sono in nixpkgs: agda (con stdlib) e cornelis, da piforge.
      packages.${system} = {
        agda     = piforge.packages.${system}.agda-28;
        cornelis = piforge.packages.${system}.cornelis-28;
      };

      # Gli strumenti sono quelli che ponteggio.rkt dichiara.
      devShells.${system}.default = bottega.lib.ponteggio {
        file      = ./ponteggio.rkt;
        tools     = self.packages.${system};
        shellHook = ''
          echo "hugo server -D   — dev server (include draft)"
          echo "hugo             — build in public/"
          echo "agda --html      — genera HTML con highlighting semantico"
        '';
      };
    };
}
