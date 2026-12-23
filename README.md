# Binux ISO builder

Builds **Binux** (Kubuntu + KDE Plasma, purple/black glass theme, Bubber logo) as a bootable ISO
on GitHub's servers, so your own computer doesn't have to do the work.

## Use it
1. Make a free GitHub account and create a **new PUBLIC repository** (public gives free storage for the ISO).
2. Upload everything in this folder to it, including the hidden `.github` folder
   (Add file -> Upload files, then drag the *contents* of the unzipped folder in).
3. Open the **Actions** tab -> **Build Binux ISO** -> **Run workflow**.
4. Wait 45-90 minutes. When it turns green, open the run and download **Binux-ISO** from *Artifacts*
   (it is a zip containing `Binux.iso`).
5. Flash `Binux.iso` to a USB stick with balenaEtcher or Rufus and boot from it.

## Options when you click Run workflow
- **patch_live_splash** (default on): puts the Bubber boot animation on the live USB too. If the USB ever
  refuses to boot, run again with this unticked.
- **publish_release**: also publishes the ISO as split parts on the Releases page.

## If it fails
Open the failed run, click the red step, and copy the last ~40 lines of the log.

## What's where
- `.github/workflows/build-iso.yml` - the cloud recipe
- `build/build-iso.sh` - downloads Kubuntu, unpacks, repacks into Binux.iso
- `build/chroot-customize.sh` - all the Binux branding and theming
- `assets/` - Bubber images, wallpaper, colour scheme, boot splash (`make_assets.py` regenerates the images)
