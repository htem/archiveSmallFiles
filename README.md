# Archive Small Files

Tools for bundling datasets with huge file counts into `.tar` files before they move to HMS Standby or Cold storage.

## Which guide do I need?

| Your data is on... | Guide |
|---|---|
| A local lab server (e.g. `emlode18`) | [docs/archiveLocal.md](docs/archiveLocal.md) |
| O2 storage (`/n/data3_vast/...`) | [docs/LAB_GUIDE.md](docs/LAB_GUIDE.md) |

## Using the scripts

Use the lab's shared copy so everyone runs the same version:

```bash
export PATH=/n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles/bin:$PATH
```

To change the scripts, clone this repo to your own space, make your change, push it to `master`, then update the shared copy:

```bash
git -C /n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles pull
```

## Technical reference

- [docs/README_sudo.md](docs/README_sudo.md): the full O2 workflow, for admins with sudo.
- [docs/README_noSudo.md](docs/README_noSudo.md): the same workflow without sudo.

Questions: Kevin Delgado.
