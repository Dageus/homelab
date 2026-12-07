# State migration from one-module-per-file to module.lxc["<hostname>"].
moved {
  from = module.actual_budget
  to   = module.lxc["actual-budget"]
}
moved {
  from = module.adguard
  to   = module.lxc["adguard"]
}
moved {
  from = module.arr_stack
  to   = module.lxc["arr-stack"]
}
moved {
  from = module.authentik
  to   = module.lxc["authentik"]
}
moved {
  from = module.blog
  to   = module.lxc["blog"]
}
moved {
  from = module.caddy
  to   = module.lxc["caddy"]
}
moved {
  from = module.cloudflared
  to   = module.lxc["cloudflared"]
}
moved {
  from = module.gatus
  to   = module.lxc["gatus"]
}
moved {
  from = module.glance
  to   = module.lxc["glance"]
}
moved {
  from = module.immich
  to   = module.lxc["immich"]
}
moved {
  from = module.jellyfin
  to   = module.lxc["jellyfin"]
}
moved {
  from = module.nextcloud
  to   = module.lxc["nextcloud"]
}
moved {
  from = module.overleaf
  to   = module.lxc["overleaf"]
}
moved {
  from = module.paperless_ngx
  to   = module.lxc["paperless-ngx"]
}
moved {
  from = module.romm
  to   = module.lxc["romm"]
}
moved {
  from = module.syncthing
  to   = module.lxc["syncthing"]
}
moved {
  from = module.vaultwarden
  to   = module.lxc["vaultwarden"]
}
moved {
  from = module.wireguard
  to   = module.lxc["wireguard"]
}
