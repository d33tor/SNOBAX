{ self, ... }: {
  imports = [
    ./nixos/iso/dualboot/dualboot-installer.pkg.nix
  ];

  perSystem = { system, lib, ... }: {
    packages = lib.optionalAttrs (system == "x86_64-linux") {

      dualboot-iso-image =
        self.nixosConfigurations.dualboot-iso.config.system.build.isoImage;
    };
  };
}
