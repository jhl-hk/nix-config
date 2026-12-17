{pkgs, ...}:
#############################################################
#
#  Firefox -- dn42 policies for the distro Firefox
#
#  Writes ~/.config/firefox-policies/policies.json. The distro Firefox reads
#  /etc/firefox/policies/policies.json, which is a one-time manual symlink:
#    sudo ln -s ~/.config/firefox-policies/policies.json /etc/firefox/policies/policies.json
#  programs.firefox drops policies on Linux when package = null.
#
#############################################################
let
  # dn42-cacert prepends an `openssl x509 -text` dump, which the Firefox
  # policy importer rejects. Keep only the PEM block.
  dn42Root = pkgs.runCommand "dn42-root-ca.pem" {nativeBuildInputs = [pkgs.openssl];} ''
    openssl x509 -in ${pkgs.dn42-cacert}/etc/ssl/certs/dn42-ca.crt -out $out
  '';
in {
  xdg.configFile."firefox-policies/policies.json".text = builtins.toJSON {
    policies = {
      Certificates.Install = ["${dn42Root}"];
      DNSOverHTTPS.ExcludedDomains = ["dn42"];
      Preferences."browser.fixup.domainsuffixwhitelist.dn42" = {
        Value = true;
        Status = "default";
      };
    };
  };
}
