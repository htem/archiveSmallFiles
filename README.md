# Archive Small Files

Tools for bundling datasets with huge file counts into `.tar` files before they move to HMS Standby or Cold storage.

## Guides

| Your data is on... | Guide |
|---|---|
| A local lab server (e.g. `emlode17, emlode18`) | [docs/archiveLocal.md](docs/archiveLocal.md) |
| O2 active storage (`/n/data3_vast/...`) | [docs/archiveO2.md](docs/archiveO2.md) |

> **Note:** HMS IT is currently tarring the data on O2 active storage. That work is separate from archiving local data, so lab members don't need to run the O2 workflow themselves right now.

## Using the scripts

The lab's shared copy of this repo is at:

```
/n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles
```

Use it so everyone runs the same version. Add its `bin/` folder to your PATH:

```bash
export PATH=/n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles/bin:$PATH
```


## Technical reference

- [docs/README_sudo.md](docs/README_sudo.md): the full O2 workflow, for admins with sudo.
- [docs/README_noSudo.md](docs/README_noSudo.md): the same workflow without sudo.

