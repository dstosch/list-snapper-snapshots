# Snapper Snapshot Size Analyzer

A shell script that displays the exclusive size and details of all Snapper snapshots across all configured Snapper configurations.

## Features

- **Display all Snapper configurations**: Automatically detects and iterates through all configurations in `/etc/snapper/configs/`
- **Show exclusive size**: Displays the exclusive (non-shared) disk usage for each snapshot using `btrfs filesystem du`
- **Human-readable format**: Outputs sizes in KiB, MiB, GiB, or TiB
- **Summary total**: Calculates and displays the total exclusive space used by all snapshots per configuration
- **Clean table format**: Well-formatted table output with clear separation between configurations
- **No quota required**: Works without enabling btrfs quotas
- **English output**: All output is in English

## Installation

### Prerequisites

```bash
# Ensure snapper is installed
apt-get update && apt-get install -y snapper

# Ensure btrfs tools are installed
apt-get install -y btrfs-progs
```

### Install the script

```bash
# Copy script to bin directory
sudo cp list_snapper_snapshots.sh /usr/local/bin/list_snapper_snapshots.sh

# Make executable
sudo chmod +x /usr/local/bin/list_snapper_snapshots.sh
```

### Run the script

```bash
# Run as root (required for btrfs filesystem du)
sudo list_snapper_snapshots.sh
```

## Usage

### Basic usage

```bash
sudo list_snapper_snapshots.sh
```

### Output example

```
==========================================================================================================================================
  CONFIG     SNAP   TYPE      DATE                        EXCLUSIVE   DESCRIPTION
==========================================================================================================================================

>>> Configuration: root (Mountpoint: /)

  root       0      single                            -           current
  root       1      single    Mon 18 May 2026 11:20:59  128.00KiB   Manual Snapshot
  root       2      single    Mon 18 May 2026 12:00:02  20.00KiB    timeline
  root       3      single    Mon 18 May 2026 13:00:01  32.67MiB    timeline

    Total exclusive size: 32.80 MiB

>>> Configuration: docker (Mountpoint: /srv/dev-disk-by-uuid-f91dbe7a-8b82-40e8-9fce-9a435f858552)

  docker     256    single    Mon 18 May 2026 14:52:01  1.20GiB     docker-backup
  docker     257    single    Mon 18 May 2026 15:00:01  1.35GiB     timeline
  docker     258    single    Mon 18 May 2026 16:00:01  1.42GiB     timeline
  docker     259    single    Mon 18 May 2026 17:00:01  1.38GiB     timeline

    Total exclusive size: 5.35 GiB

>>> Configuration: home (Mountpoint: /home)

  home       0      single                            -           current
  home       10     single    Sun 17 May 2026 08:30:00  2.45GiB     post-apt-upgrade
  home       11     single    Mon 18 May 2026 08:00:01  2.51GiB     timeline

    Total exclusive size: 4.96 GiB

==========================================================================================================================================

Created: 2026-05-18 19:15:00
```

## Configuration

### Snapper configurations

The script automatically reads all Snapper configurations from `/etc/snapper/configs/`. To view or modify configurations:

```bash
# List all configurations
snapper list-configs

# View specific configuration
snapper -c root get-config

# Modify configuration
snapper -c root set-config TIMELINE_LIMIT_HOURLY="12"
```

### Timeline limits

Each configuration has timeline limits that control automatic snapshot cleanup:

| Variable | Default | Description |
|----------|---------|-------------|
| `TIMELINE_LIMIT_HOURLY` | 10 | Number of hourly snapshots to keep |
| `TIMELINE_LIMIT_DAILY` | 10 | Number of daily snapshots to keep |
| `TIMELINE_LIMIT_WEEKLY` | 0 | Number of weekly snapshots to keep |
| `TIMELINE_LIMIT_MONTHLY` | 10 | Number of monthly snapshots to keep |
| `TIMELINE_LIMIT_YEARLY` | 10 | Number of yearly snapshots to keep |

### Add new configuration

```bash
# Create new configuration for /srv/data (run as root)
sudo snapper create-config /srv/data

# Configure timeline limits for the new config (replace 'data' with your config name)
sudo snapper -c data set-config TIMELINE_LIMIT_DAILY="7"
```

## Output Columns

| Column | Description |
|--------|-------------|
| `CONFIG` | Snapper configuration name |
| `SNAP` | Snapshot number |
| `TYPE` | Snapshot type (single, pre, post, timeline) |
| `DATE` | Creation date/time (English format) |
| `EXCLUSIVE` | Exclusive disk usage (non-shared data) |
| `DESCRIPTION` | Snapshot description |

## Notes

- **Exclusive size**: The amount of data unique to this snapshot (not shared with other snapshots)
- **Root required**: The script needs root privileges to read snapshot sizes via `btrfs filesystem du`
- **Btrfs only**: Works only with btrfs filesystems
- **Total calculation**: Sum of all exclusive sizes per configuration

## Troubleshooting

### "mountpoint not displayed"

Check the Snapper configuration:
```bash
snapper -c <config_name> get-config
```

Ensure `SUBVOLUME=` is set correctly.

### No snapshots displayed

Verify Snapper is working:
```bash
snapper -c root list
```

### Script too slow

The script calculates sizes for each snapshot individually. For systems with many snapshots, this may take time. It avoids external calculators by using built-in shell and `awk` processing.

## License

MIT License - Feel free to modify and distribute.
