# Le .deb officiel embarque son Electron et son libvulkan. Ce chargeur ne
# connaît pas /run/opengl-driver : sans ICD NVIDIA, Wayland + Vulkan avorte
# (SIGTRAP). On pointe le pilote de la machine et on désactive Vulkan, chemin
# qu'Electron refuse sur Wayland. Le rendu passe par EGL.
{
  stdenvNoCC,
  makeWrapper,
  addDriverRunpath,
  grok-bot,
}:

let
  driver = addDriverRunpath.driverLink;
in
stdenvNoCC.mkDerivation {
  pname = "grok-bot";
  inherit (grok-bot) version;

  dontUnpack = true;
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/share/applications
    ln -s ${grok-bot}/share/icons $out/share/icons

    makeWrapper ${grok-bot}/bin/grok-bot $out/bin/grok-bot \
      --prefix LD_LIBRARY_PATH : ${driver}/lib \
      --set VK_DRIVER_FILES ${driver}/share/vulkan/icd.d/nvidia_icd.json \
      --set __EGL_VENDOR_LIBRARY_FILENAMES ${driver}/share/glvnd/egl_vendor.d/10_nvidia.json \
      --add-flags "--disable-features=Vulkan"

    ln -s grok-bot $out/bin/sand

    substitute ${grok-bot}/share/applications/grok-bot.desktop \
      $out/share/applications/grok-bot.desktop \
      --replace-fail ${grok-bot}/bin/grok-bot $out/bin/grok-bot

    runHook postInstall
  '';

  meta = {
    inherit (grok-bot.meta) description homepage license platforms mainProgram;
  };
}
