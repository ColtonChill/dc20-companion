# New ZFS volume for the SQLite DB and content JSON
incus storage volume create zfs-incus dc20-companion-data

# Launch a Debian container (matching your Foundry setup)
incus launch images:debian/13 dc20-companion --storage zfs-incus

# Static IP, adjacent to Foundry
incus config device override dc20-companion eth0
incus config device set dc20-companion eth0 ipv4.address 10.10.10.111

# Proxy the app port
incus config device add dc20-companion 3000-proxy proxy \
    listen=tcp:0.0.0.0:3000 \
    connect=tcp:127.0.0.1:3000

incus config set dc20-companion boot.autostart=true

# Attach the data volume
incus config device add dc20-companion dc20-companion-data disk \
    pool=zfs-incus \
    source=dc20-companion-data \
    path=/opt/dc20-companion/data
