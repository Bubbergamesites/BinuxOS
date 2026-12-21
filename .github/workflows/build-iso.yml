name: Build Binux ISO

on:
  workflow_dispatch:
    inputs:
      kubuntu_release:
        description: "Kubuntu release to base Binux on (folder name on cdimage.ubuntu.com)"
        default: "24.04"
        required: true
      publish_release:
        description: "Also publish the ISO as a GitHub Release (split into <2 GB parts)"
        type: boolean
        default: false

permissions:
  contents: write

jobs:
  build:
    runs-on: ubuntu-24.04
    timeout-minutes: 240
    steps:
      - name: Check out repo
        uses: actions/checkout@v4

      - name: Free up disk space
        run: |
          sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /opt/hostedtoolcache/CodeQL /usr/local/share/boost
          sudo docker image prune --all --force || true
          df -h /

      - name: Install build tools
        run: |
          sudo apt-get update
          sudo apt-get install -y squashfs-tools xorriso rsync zstd

      - name: Build Binux.iso
        env:
          KUBUNTU_RELEASE: ${{ inputs.kubuntu_release }}
        run: sudo -E bash build/build-iso.sh

      - name: Upload ISO as a workflow artifact
        uses: actions/upload-artifact@v4
        with:
          name: Binux-ISO
          path: |
            out/Binux.iso
            out/Binux.iso.sha256
          compression-level: 0
          retention-days: 7
          if-no-files-found: error

      - name: Publish GitHub Release (optional)
        if: ${{ inputs.publish_release }}
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          sudo chown -R "$(id -u):$(id -g)" out
          cd out
          split -b 1900M -d Binux.iso Binux.iso.part
          gh release create "binux-${{ github.run_number }}" Binux.iso.part* Binux.iso.sha256 \
            --title "Binux build ${{ github.run_number }}" \
            --notes "Download every .partNN file, join them into Binux.iso (Windows: copy /b Binux.iso.part00+Binux.iso.part01+Binux.iso.part02 Binux.iso | Linux/Mac: cat Binux.iso.part* > Binux.iso), then flash with balenaEtcher."
