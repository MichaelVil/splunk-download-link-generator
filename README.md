# Splunk Download Link Generator

An interactive Bash script to resolve **Splunk Enterprise** and **Splunk Universal Forwarder** versions (`8`, `9`, `10`, or `latest`), look up corresponding build hashes from community-maintained lists, and generate direct `download.splunk.com` URLs for Linux `.tgz`, `.rpm`, and `.deb` packages.

> **Platform Scope:** Currently, this script generates download URLs for **Linux** builds only. Support for additional operating systems (such as macOS, Windows, FreeBSD and etc.) is planned for future releases.

## Features

- **Splunk Enterprise & Universal Forwarder Support:** Choose between **Splunk Enterprise** (`products/splunk`) and **Splunk Universal Forwarder** (`products/universalforwarder`) while sharing the same version-linked build hash lookup.
- **Interactive Menu with Back Navigation:** Step smoothly through product, version (`8`, `9`, `10`, or `latest`), and package type (`tgz`, `rpm`, or `deb`) menus.
- **Direct CLI Argument Support:** Bypass the interactive menus by passing product, version, and package type directly as command-line arguments.
- **Combined List Normalization:** Fetches `version.list` and `historical.list` (skipping the `historical.list` header line), strips `\r` and trailing whitespace, and extracts unique version numbers in proper version order.
- **Version-Scoped Build Hash Lookup:** Anchors the lookup to each exact version token so build hashes are never accidentally reused across unrelated versions, checking both before and after the version string on matching lines.
- **Safe Placeholder Fallback:** Keeps `<BUILD_HASH>` in the output URL when no build hash is recorded for a given version in the source lists.

## Requirements

- `bash`
- `curl`
- Standard POSIX utilities: `grep`, `sed`, `sort`, `tail`, `tr`, `xargs`

## Setup

1. Download the 'get_splunk_url.sh':
2. Make the script executable:
   ```bash
   chmod +x get_splunk_url.sh
   ```
   
## Usage

### Interactive Mode

Run the script without arguments to launch the interactive menus:

```bash
./get_splunk_url.sh
```

Menu flow:
1. **Product:** `1) Splunk Enterprise`, `2) Splunk Universal Forwarder`, `0) Exit`
2. **Version:** `1) 8`, `2) 9`, `3) 10`, `4) latest`, `0) Back to previous menu`
3. **Package Type:** `1) tgz`, `2) rpm`, `3) deb`, `0) Back to previous menu`

### Command-Line Mode

Pass `<product> <version> <pkg_type>` directly:

```bash
# Latest Splunk Enterprise release (.tgz)
./get_splunk_url.sh "Splunk Enterprise" latest tgz
./get_splunk_url.sh enterprise latest tgz

# All Splunk Universal Forwarder 9 releases (.rpm)
./get_splunk_url.sh "Splunk Universal Forwarder" 9 rpm
./get_splunk_url.sh uf 9 rpm

# All Splunk Enterprise 10 releases (.deb)
./get_splunk_url.sh splunk 10 deb
```

Accepted product aliases:
- **Splunk Enterprise:** `"Splunk Enterprise"`, `enterprise`, `splunk`
- **Splunk Universal Forwarder:** `"Splunk Universal Forwarder"`, `universalforwarder`, `uf`, `forwarder`

## Important Notes

- **Docker Hub vs. Build Hashes:** Docker Hub tags and image labels (`splunk/splunk`) do not expose Splunk's internal installer `BUILD_HASH`, and container `sha256` digests cannot be substituted into `download.splunk.com` filenames.
- **Package Naming Variations:** Installer filenames can occasionally vary by release or architecture (for example, `Linux-x86_64`, `linux-amd64`, or `aarch64`).
- **Missing Build Hashes:** If `<BUILD_HASH>` remains in a generated URL, no hash was listed for that version in the upstream lists. You can obtain the exact link through Splunk's authenticated download portal or inspect an existing instance with `/opt/splunk/bin/splunk version`.

## Credits & References

- **Original Author & Upstream Version Lists:** [ryanadler/downloadSplunk](https://github.com/ryanadler/downloadSplunk)
  - [`version.list`](https://github.com/ryanadler/downloadSplunk/blob/main/version.list)
  - [`historical.list`](https://github.com/ryanadler/downloadSplunk/blob/main/historical.list)
- **Official Splunk Enterprise Downloads:** [splunk.com/en_us/download/splunk-enterprise.html](https://www.splunk.com/en_us/download/splunk-enterprise.html)
- **Official Splunk Universal Forwarder Downloads:** [splunk.com/en_us/download/universal-forwarder.html](https://www.splunk.com/en_us/download/universal-forwarder.html)
- **Splunk Docker Hub Repository:** [hub.docker.com/r/splunk/splunk](https://hub.docker.com/r/splunk/splunk)
