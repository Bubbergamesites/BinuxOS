Per-user update scripts.
Put a file named like 0001-something.sh in this folder (package/usr/lib/binux/migrations.d/ in the repo).
Every user runs each script ONCE, at their next login after the update arrives.
Use it for things that live in a person's own home folder, e.g. re-applying a colour scheme:
    [ "$BINUX_PLASMA_READY" = 1 ] && plasma-apply-colorscheme Binux
Exit 0 when done. A script that exits non-zero is retried at the next login.
