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

Run this **on the local server**, inside `tmux` or `screen` so it keeps running if you disconnect. It can take days.

```bash
tmux new -s archive

SRC=/emlode18_pool1/emlode18_tank1
DST=/n/data3_vast/hms/neurobio/htem/cold_staging/emlode18_tank1_tar_20261208   # today's date; keep it fixed

/n/data3_vast/hms/neurobio/htem/archive/archiveSmallFiles/bin/tar_and_copy.sh --verify "$SRC" "$DST" 2>&1 | tee -a "$DST.log"
```

- Each folder becomes `name.tar` plus a checksum file, `name.tar.sha256`. `--verify` checks every tar against the original data as it goes. The original data is not changed.
- If it stops or anything fails, **run the exact same command again**, with the same `DST`. Finished folders are skipped and the rest are redone.
- For now, `DST` goes in `cold_staging`. Once HMS IT gives us a Standby mount, `DST` will be a Standby path instead.

## Step 2: Check it finished

```bash
tail -1 "$DST.log"   # must say failed=0
du -sh "$DST"        # total size, for the request
```

If it doesn't say `failed=0`, the log lists the folders that failed. Run the step 1 command again.

Then do a final checksum check of every tar. This re-reads all the data, so it can take days. Run it in `tmux` too. It writes one line per tar to a log file instead of the terminal.

```bash
cd "$DST"
shopt -s dotglob   # makes * also match hidden files (names starting with .)
stdbuf -oL sha256sum -c *.sha256 > "$DST.check.log" 2>&1
```

From any other terminal, you can check on it:

```bash
DST=/n/data3_vast/hms/neurobio/htem/cold_staging/emlode18_tank1_tar_20261208   # same DST as step 1
grep -cE ": (OK|FAILED)" "$DST.check.log"   # tars checked so far
ls -A "$DST" | grep -c '\.sha256$'    # total to check
grep -v ': OK$' "$DST.check.log"      # problems; should print nothing
```

It's done when the first two numbers match. Nothing should be printed by the last command.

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
