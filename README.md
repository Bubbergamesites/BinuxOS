# Binux ISO builder + remote updates

Builds **Binux** (Kubuntu + KDE Plasma, purple/black glass theme, Bubber) as a bootable ISO on GitHub's
servers, and lets you **update every Binux machine remotely** by changing files in this repo.

## One-time setup
1. Create a **public** GitHub repository and upload everything in this folder (include the hidden `.github` folder).
2. **Turn on the update server:** repo **Settings -> Pages -> Source: GitHub Actions**.
3. **Actions -> Publish Binux update -> Run workflow.** Wait for green. (This puts the first update online.)
4. **Actions -> Build Binux ISO -> Run workflow.** When it is green, download **Binux-ISO** from Artifacts,
   flash `Binux.iso` to a USB stick (balenaEtcher / Rufus) and boot it.

## Pushing an update to everyone
Change any file in `assets/` or `package/` (the GitHub web editor is fine: open the file, pencil icon, Commit).
**Publish Binux update** runs by itself, and a minute or two later the update is online. Binux machines get it:
- automatically (Ubuntu's background updater also installs Binux updates), or
- when the user opens **Discover** (Updates), or
- when they run **Update Binux** from the start menu (or `binux-update` in a terminal).

What you can change this way: theme and colours, wallpaper, logo, app names, login/boot look, scripts,
and the list of extra apps (add them to `Depends:` in `package/DEBIAN/control`).
The branding is also re-applied after **every** package update, so Ubuntu updates cannot undo it.
Everything else on the system (security fixes, KDE, apps) updates through the normal Ubuntu servers.

Settings that live in a person's own home folder are not touched by a normal update. For those, add a script
named like `0001-something.sh` to `package/usr/lib/binux/migrations.d/` - each user runs it once at next login
(see the README.txt in that folder).

## Good to know
- Only ISOs built **after** this change can receive updates. Older USB sticks need to be re-flashed once.
- Whoever can edit this repo can change every Binux machine (updates run as administrator). Turn on
  two-step login (2FA) for your GitHub account and don't give strangers write access.
- The update server is served over HTTPS but the package list is not signed by default. To sign it (optional,
  needs a GPG key): add repo secrets `APT_GPG_PRIVATE_KEY` (armored private key) and, if it has a password,
  `APT_GPG_PASSPHRASE`. Machines switch to the signed setup on the next update.
- The update address is `https://<your-username>.github.io/<repo-name>/apt`.

## Options when you click Run workflow (Build Binux ISO)
- **patch_live_splash** (default on): Bubber boot animation on the live USB too. Untick if the USB won't boot.
- **publish_release**: also publishes the ISO as split parts on the Releases page.

## If something fails
Open the failed run, click the red step, copy the last ~40 lines.

## What's where
- `package/` - what gets installed on Binux machines (apply-branding script, update hooks, login tasks)
- `assets/` - Bubber images, wallpaper, colour scheme, boot splash (`make_assets.py` regenerates the images)
- `build/make-deb.sh`, `build/make-apt-repo.sh` - build the update package and the update server files
- `build/build-iso.sh`, `build/chroot-customize.sh` - build the ISO
- `.github/workflows/` - `build-iso.yml` (ISO) and `publish-update.yml` (updates)
