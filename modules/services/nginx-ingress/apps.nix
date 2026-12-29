{ config, lib, ... }:
let
  domain = "apps.shaneplunkett.dev";
  dashboard = "coolify.${domain}";
  login = "login.${domain}";
  client = "coolify-apps";
  group = "apps_admins";
  callback = "https://${login}/oauth2/callback";
  secrets = config.age.secrets;
  address = "127.0.0.1:4181";
  proxy = "http://${address}";
  upstream = port: {
    proxyPass = "http://${config.homelab.devices.coolify.ip}:${toString port}";
    proxyWebsockets = true;
    extraConfig = ''
      auth_request /_apps_auth;
      error_page 401 = /_apps_login;
      proxy_set_header Cookie $apps_cookies;
      proxy_read_timeout 3600s;
      proxy_buffering off;
    '';
  };
  tls = {
    useACMEHost = domain;
    forceSSL = true;
  };
  gated =
    locations:
    tls
    // {
      locations = locations // {
        "= /_apps_auth" = {
          proxyPass = "${proxy}/oauth2/auth";
          extraConfig = ''
            internal;
            proxy_pass_request_body off;
            proxy_set_header Content-Length "";
          '';
        };
        "= /_apps_login" = {
          proxyPass = "${proxy}/oauth2/start?";
          extraConfig = ''
            internal;
            proxy_pass_request_body off;
            proxy_set_header Content-Length "";
            proxy_set_header X-Auth-Request-Redirect https://$host$request_uri;
          '';
        };
      };
    };
in
{
  homelab = {
    secrets = [
      "apps-oidc-client-secret"
      "apps-cookie-secret"
    ];
    monitoring.units = [ "apps-oauth2-proxy.service" ];
    oidcClients.${client} = {
      name = "Private apps";
      callbackURLs = [ callback ];
      launchURL = "https://${dashboard}";
      groups = [ group ];
      secret = "apps-oidc-client-secret";
    };
  };

  security.acme.certs.${domain} = {
    domain = "*.${domain}";
    dnsProvider = "cloudflare";
    environmentFile = secrets.cloudflare-dns.path;
    dnsResolver = "1.1.1.1:53";
    group = config.services.nginx.group;
  };

  systemd.services.apps-oauth2-proxy = {
    description = "Pocket ID gate for Coolify and private apps";
    after = [ "nginx.service" ];
    wantedBy = [ "multi-user.target" ];
    startLimitIntervalSec = 0;
    serviceConfig = {
      DynamicUser = true;
      Restart = "always";
      RestartSec = "5s";
      LoadCredential = [
        "client:${secrets.apps-oidc-client-secret.path}"
        "cookie:${secrets.apps-cookie-secret.path}"
      ];
      ExecStart = lib.concatStringsSep " " [
        (lib.getExe config.services.oauth2-proxy.package)
        "--http-address=${address}"
        "--provider=oidc"
        "--oidc-issuer-url=https://auth.shaneplunkett.com"
        "--client-id=${client}"
        "--client-secret-file=%d/client"
        "--cookie-secret-file=%d/cookie"
        "--cookie-name=__Secure-apps"
        "--cookie-domain=.${domain}"
        "--whitelist-domain=.${domain}"
        "--redirect-url=${callback}"
        "'--scope=openid email profile groups'"
        "--allowed-group=${group}"
        "--email-domain=*"
        "--insecure-oidc-allow-unverified-email"
        "--code-challenge-method=S256"
        "--reverse-proxy"
        "--trusted-proxy-ip=127.0.0.1/32"
        "--upstream=static://202"
      ];
    };
  };

  services.nginx = {
    appendHttpConfig = ''
      map $http_cookie $without_apps_session {
        default $http_cookie;
        "~^__Secure-apps=[^;]*(?:; *)?(.*)$" $1;
        "~^(.+?); *__Secure-apps=[^;]*(.*)$" "$1$2";
      }
      map $without_apps_session $apps_cookies {
        default $without_apps_session;
        ~__Secure-apps "";
      }
    '';
    virtualHosts = {
      ${login} = tls // {
        locations."= /oauth2/callback".proxyPass = proxy;
        locations."/".return = "404";
      };
      ${dashboard} = gated {
        "/" = upstream 8000;
        "/app/" = upstream 6001;
        "/terminal/ws" = upstream 6002;
      };
      "*.${domain}" = gated {
        "/" = upstream 80;
      };
    };
  };
}
