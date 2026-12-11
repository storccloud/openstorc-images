# OpenStorc images — agent rules

Read `README.md` first: this repository builds the guest images that OpenStorc
regions clone for customer servers.

## Rules

- **Public repository.** No real infrastructure data: addresses, hostnames,
  inventories and secrets of any real installation never enter it.
- **Open-core boundary.** Commercial code, customer data and internal
  infrastructure details are never added here. A panel address or any other
  installation-specific value is a build variable, never a default.
- **No user in an image.** The build user and its password exist only during the
  build; every image leaves with no users, no SSH host keys, an empty machine-id.
- **The disk layout is a contract** with the control plane
  (`docs/disk-layout.md`). Change it only together with the executor.
- Every image change is cloned and checked in the lab before it is released.
- No commit or push without the operator asking for it in the session.

## Task management: clave

clave project: openstorc
Work as: software
clave MCP: `clave-storc` (tools `mcp__clave-storc__*`, org `storc`). The plain
`clave` entry on this machine belongs to another org — never use it here.
