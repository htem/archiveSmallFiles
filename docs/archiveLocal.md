# Archiving Local Data for Cold Storage

How to move a finished dataset from a local lab server (e.g. `emlode18`) to HMS **Cold** storage.

**Questions:** Kevin Delgado. For Cold storage itself: rdmhelp@hms.harvard.edu.

## Why we tar

HMS storage struggles with huge **file counts**, not just big sizes. Before data goes to Cold, we bundle each top-level folder into a single `.tar` file, which turns millions of files into a handful.

Cold storage is for data we're done with. Getting files back is slow and has to go through an HMS IT request. If people still need the data, ask for **Standby** storage instead. See [HMS IT: Research Data Storage](https://it.hms.harvard.edu/service/research-data-storage).

## Before you start

- [ ] Nothing is writing to the dataset anymore (acquisition and pipelines are finished).
- [ ] Everyone using it agrees it can go to Cold.
- [ ] Staging has enough free space, about the same size as the dataset: `df -h /n/data3_vast/hms/neurobio/htem`

## Step 1: Tar the data into staging

Run this **on the local server**, inside `tmux` so it keeps running if you disconnect. It can take days.

```bash
tmux new -s archive

SRC=/emlode18_pool1/emlode18_tank1
DST=/n/data3_vast/hms/neurobio/htem/cold_staging/emlode18_tank1_tar_$(date +%Y%m%d)

/n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles/bin/tar_and_copy.sh --verify "$SRC" "$DST" 2>&1 | tee "$DST.log"
```

- For now, `DST` goes in `cold_staging`. Once HMS IT gives us a Standby mount, `DST` will be a Standby path instead, and this doc will be updated.
- Each folder becomes `name.tar` plus a checksum file, `name.tar.sha256`. The original data is not changed.
- If it stops or anything fails, **run the same command again**. Finished folders are skipped and the rest are redone.
- It's done when the last line says `failed=0`.

## Step 2: Check it

```bash
cd "$DST"
shopt -s dotglob && sha256sum -c *.sha256 | grep -v ': OK$'   # should print nothing
du -sh .                                                       # total size, for the request
```

## Step 3: Request Cold storage

Log in with your HMS account and submit a request here:
https://harvardmed.service-now.com/stat?id=sc_category&sys_id=539b37aedb890c10b642f27139961947&catalog_id=727d2e79db2b7300b642f271399619b5

Include the staging path (`$DST`), the total size, the PI, and why the data is going to Cold (e.g. "project complete, raw data kept for retention").

**Don't touch the staging folder** until HMS IT confirms the move is finished.

## Step 4: Clean up

After HMS IT confirms the data is in Cold:

1. Delete the staging folder.
2. Check with the PI, then delete the data from the local server.
3. Note the dataset, date and ticket number in the lab records.
