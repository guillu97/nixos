{ pkgs, ... }:

let
  rebootWindowsRoot = pkgs.writeShellScript "reboot-windows-root" ''
    set -eu
    exec ${pkgs.systemd}/bin/systemctl reboot \
      --boot-loader-entry=auto-windows \
      --boot-loader-menu=1s
  '';

  rebootWindowsBin = pkgs.writeShellScriptBin "reboot-windows" ''
    exec /run/wrappers/bin/pkexec ${rebootWindowsRoot}
  '';

  rebootWindows = pkgs.runCommand "reboot-windows-systemd" { } ''
    mkdir -p $out/bin $out/share/applications $out/share/polkit-1/actions
    ln -s ${rebootWindowsBin}/bin/reboot-windows $out/bin/reboot-windows
    cat > $out/share/applications/reboot-windows.desktop << EOF
    [Desktop Entry]
    Type=Application
    Name=Redémarrer sur Windows
    Comment=Choisit Windows pour le prochain démarrage puis revient à NixOS
    Exec=${rebootWindowsBin}/bin/reboot-windows
    Icon=system-reboot
    Terminal=false
    Categories=System;
    Keywords=Windows;reboot;
    StartupNotify=false
    EOF
    cat > $out/share/polkit-1/actions/org.local.reboot-windows.policy << EOF
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN" "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="org.local.reboot-windows">
        <description>Redémarrer sur Windows</description>
        <message>Redémarrer sur Windows</message>
        <defaults>
          <allow_any>no</allow_any>
          <allow_inactive>no</allow_inactive>
          <allow_active>yes</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">${rebootWindowsRoot}</annotate>
        <annotate key="org.freedesktop.policykit.exec.allow_gui">false</annotate>
      </action>
    </policyconfig>
    EOF
  '';
in
{
  environment.systemPackages = [ rebootWindows ];
}
