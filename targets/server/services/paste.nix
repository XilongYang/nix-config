{ pkgs, ... }:
let
  dir = "/var/lib/paste";

  # Named pd because coreutils already owns `paste` in the system path.
  pd = pkgs.writeShellScriptBin "pd" ''
    set -e
    PATH=${pkgs.coreutils}/bin
    # 0644, so the server below can read what this writes.
    umask 0022
    id=$(head -c 5 /dev/urandom | base32 | tr 'A-Z' 'a-z')
    # The suffix is what makes it text/plain instead of a download.
    cat > ${dir}/"$id.txt"
    echo "http://10.5.27.10:8001/$id.txt"
  '';
in
{
  environment.systemPackages = [ pd ];

  # Cleaned by systemd-tmpfiles-clean.timer once a paste goes 7 days untouched.
  systemd.tmpfiles.rules = [ "d ${dir} 0755 xilong users - 7d" ];

  # A second instance of the binary on 8000, which services.static-web-server
  # cannot express.
  systemd.services.paste-web = {
    description = "Static server for pastes";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.static-web-server}/bin/static-web-server"
        + " --host 0.0.0.0 --port 8001 --root ${dir}";
      DynamicUser = true;
      BindReadOnlyPaths = [ dir ];
      ProtectSystem = "strict";
      ProtectHome = true;
      NoNewPrivileges = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
    };
  };
}
