{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, nixpkgs-unstable, rust-overlay, ... }: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      modules = [
        /etc/nixos/configuration.nix
        ({ pkgs, ... }:
          let
            unstable = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
          in {
            nixpkgs.hostPlatform = "aarch64-linux";
            nix.settings.experimental-features = [ "nix-command" "flakes" ];
            nixpkgs.overlays = [ rust-overlay.overlays.default ];

            environment.systemPackages = [
              (pkgs.rust-bin.stable.latest.default.override {
                extensions = [ "rust-src" "rust-analyzer" ];
              })
              (unstable.neovim.override { viAlias = true; vimAlias = true; })
              pkgs.gcc # Rust linker, treesitter parsers
              pkgs.ripgrep
              pkgs.ghostty.terminfo # xterm-ghostty, for connecting from the Mac

              # Neovim plugins
              pkgs.fzf
              unstable.tree-sitter

              # Scripts in ~/config
              pkgs.tmux
              pkgs.uv
              pkgs.python314
            ];

            environment.variables.EDITOR = "nvim";

            environment.etc."xdg/nvim/init.lua".text = ''
              local shared = vim.fn.expand('~/config/neovim')
              if vim.uv.fs_stat(shared) then
                  vim.g.load_plugins = 1
                  vim.opt.runtimepath:prepend(shared)
                  dofile(shared .. '/init.lua')
                  vim.cmd.colorscheme('retrobox')
                  vim.env.BAT_THEME = 'gruvbox-dark'
              end
            '';

            programs.git = {
              enable = true;
              config = {
                user.name = "Will Cassella";
                user.email = "wcassella@gmail.com";
                init.defaultBranch = "main";
                pull.rebase = true;
                push.autoSetupRemote = true;
                core.fsmonitor = true;
                core.untrackedCache = true;
              };
            };

            programs.direnv = {
              enable = true;
              enableFishIntegration = false; # config.fish already adds the hook
            };

            programs.fish = {
              enable = true;
              interactiveShellInit = ''
                if test -r ~/config/fish/config.fish
                    fish_add_path --global --path ~/config/git/bin ~/config/linux/bin ~/config/tmux/bin
                    source ~/config/fish/config.fish
                end
              '';
            };

            programs.bash.interactiveShellInit = ''
              if [ -r ~/config/fish/launch.sh ]; then
                . ~/config/fish/launch.sh
              fi
            '';
          })
      ];
    };
  };
}
