# Terminaux (ghostty par défaut, kitty), invite starship et outils en ligne de commande.
# Couleurs, police et opacité : Stylix (suivent la saison). Accent de saison : config.bureau.accent.
{ config, lib, pkgs, ... }:

let
  accent = "#${config.bureau.accent}";
  c = config.lib.stylix.colors.withHashtag;
  # Icônes Nerd Font par code Unicode (évite les caractères invisibles dans le fichier)
  u = code: builtins.fromJSON ''"\u${code}"'';
  i = {
    gauche = u "e0b6"; droite = u "e0b4"; nixos = u "f313"; branche = u "e0a0";
    node = u "e718"; python = u "e73c"; rust = u "e7a8"; go = u "e627"; dotnet = u "e77f";
    horloge = u "f017"; linux = u "f17c"; fenetre = u "f2d2"; terminal = u "f120";
    puce = u "f2db"; ecran = u "f26c"; memoire = u "f1c0";
  };
in
{
  # ---------- Ghostty (SUPER+Entrée) ----------
  programs.ghostty = {
    enable = true;
    enableBashIntegration = true;
    settings = {
      window-padding-x = 14;
      window-padding-y = 10;
      window-padding-balance = true;
      window-decoration = "none"; # Hyprland dessine les bordures
      gtk-titlebar = false;
      gtk-tabs-location = "bottom";
      gtk-single-instance = true; # nouvelles fenêtres instantanées
      cursor-style = "bar";
      cursor-style-blink = true;
      cursor-color = accent;
      mouse-hide-while-typing = true;
      copy-on-select = "clipboard";
      confirm-close-surface = false;
      unfocused-split-opacity = 0.85;
      font-feature = [ "calt" "liga" ];
      adjust-cell-height = "8%";
      scrollback-limit = 50000000;
      shell-integration-features = "cursor,sudo,title";
      keybind = [
        "ctrl+shift+enter=new_split:auto"
        "ctrl+shift+left=goto_split:left"
        "ctrl+shift+right=goto_split:right"
        "ctrl+shift+up=goto_split:up"
        "ctrl+shift+down=goto_split:down"
      ];
    };
  };

  # ---------- Kitty (SUPER+MAJ+Entrée) ----------
  programs.kitty = {
    enable = true;
    shellIntegration.enableBashIntegration = true;
    settings = {
      window_padding_width = "10 14";
      hide_window_decorations = "yes";
      confirm_os_window_close = 0;
      enable_audio_bell = "no";
      cursor_shape = "beam";
      cursor = accent;
      cursor_trail = 3; # traînée du curseur
      cursor_trail_decay = "0.1 0.4";
      scrollback_lines = 20000;
      copy_on_select = "clipboard";
      mouse_hide_wait = 2;
      modify_font = "cell_height 108%";
      tab_bar_edge = "bottom";
      tab_bar_style = "powerline";
      tab_powerline_style = "round";
      active_tab_background = accent;
      active_tab_foreground = c.base00;
      active_border_color = accent;
      window_border_width = "1pt";
      enabled_layouts = "splits,stack";
    };
    keybindings = {
      "ctrl+shift+enter" = "launch --location=split --cwd=current";
      "ctrl+shift+t" = "new_tab_with_cwd";
    };
  };

  # ---------- Invite starship (aux couleurs de la saison) ----------
  programs.starship = {
    enable = true;
    enableBashIntegration = true;
    settings = {
      add_newline = true;
      format = lib.concatStrings [
        "[${i.gauche}](${accent})"
        "$os"
        "[ $directory](bg:${accent} fg:${c.base00})"
        "[${i.droite}](fg:${accent} bg:${c.base02})"
        "$git_branch$git_status"
        "[${i.droite}](fg:${c.base02} bg:${c.base01})"
        "$nix_shell$nodejs$python$rust$golang$dotnet"
        "[${i.droite}](fg:${c.base01})"
        "$cmd_duration"
        "$line_break$character"
      ];
      os = { disabled = false; style = "bg:${accent} fg:${c.base00}"; format = "[$symbol]($style)"; symbols.NixOS = "${i.nixos} "; };
      directory = { format = "[$path ]($style)"; style = "bg:${accent} fg:${c.base00} bold"; truncation_length = 3; truncation_symbol = "…/"; };
      git_branch = { symbol = i.branche; format = "[ $symbol $branch ]($style)"; style = "bg:${c.base02} fg:${c.base05}"; };
      git_status = { format = "[$all_status$ahead_behind ]($style)"; style = "bg:${c.base02} fg:${c.base09}"; };
      nix_shell = { symbol = i.nixos; format = "[ $symbol $name ]($style)"; style = "bg:${c.base01} fg:${c.base0D}"; };
      nodejs = { symbol = i.node; format = "[ $symbol $version ]($style)"; style = "bg:${c.base01} fg:${c.base0B}"; };
      python = { symbol = i.python; format = "[ $symbol $version ]($style)"; style = "bg:${c.base01} fg:${c.base0A}"; };
      rust = { symbol = i.rust; format = "[ $symbol $version ]($style)"; style = "bg:${c.base01} fg:${c.base09}"; };
      golang = { symbol = i.go; format = "[ $symbol $version ]($style)"; style = "bg:${c.base01} fg:${c.base0C}"; };
      dotnet = { symbol = i.dotnet; format = "[ $symbol $version ]($style)"; style = "bg:${c.base01} fg:${c.base0E}"; };
      cmd_duration = { min_time = 2000; format = " [${i.horloge} $duration]($style)"; style = "fg:${c.base04}"; };
      character = { success_symbol = "[❯](bold ${accent})"; error_symbol = "[❯](bold ${c.base08})"; };
    };
  };

  # ---------- Outils ----------
  programs.fastfetch = {
    enable = true;
    settings = {
      logo = { type = "builtin"; source = "nixos_small"; padding.right = 2; };
      display.separator = "  ";
      modules = [
        { type = "title"; color.user = accent; }
        "separator"
        { type = "os"; key = "${i.nixos} "; keyColor = accent; }
        { type = "kernel"; key = "${i.linux} "; keyColor = accent; }
        { type = "wm"; key = "${i.fenetre} "; keyColor = accent; }
        { type = "terminal"; key = "${i.terminal} "; keyColor = accent; }
        { type = "cpu"; key = "${i.puce} "; keyColor = accent; }
        { type = "gpu"; key = "${i.ecran} "; keyColor = accent; }
        { type = "memory"; key = "${i.memoire} "; keyColor = accent; }
        { type = "uptime"; key = "${i.horloge} "; keyColor = accent; }
        "break"
        "colors"
      ];
    };
  };
  programs.btop = { enable = true; settings = { vim_keys = false; rounded_corners = true; update_ms = 1000; }; };
  programs.cava.enable = true;
  programs.bat.enable = true;
  programs.fzf = { enable = true; enableBashIntegration = true; };
  programs.zoxide = { enable = true; enableBashIntegration = true; };
  programs.eza = { enable = true; enableBashIntegration = true; icons = "auto"; git = true; };
  programs.ripgrep.enable = true;

  home.shellAliases = {
    cat = "bat --paging=never --style=plain";
    cd = "z";
  };
}
