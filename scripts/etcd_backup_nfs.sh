#!/bin/bash
#
# Automated ETCD backup for OpenShift
# Runs on bastion, connects to master, stores backup on NFS
#

# ===== Configuration =====
master_nodes="<MASTER_01_FQDN> <MASTER_02_FQDN> <MASTER_03_FQDN>"
backup_date=$(date +%F)
remote_backup_dir="/tmp/etcd-backup-$backup_date"

# NFS details
nfs_server="<NFS_SERVER_IP>"
nfs_path="/ent_ocpbackup"
local_mount="/ent_ocpbackup"
local_backup_dir="$local_mount/etcd-backup-$backup_date"

# ===== Script Start =====
echo "Starting ETCD backup for: $backup_date"

# Mount NFS if not mounted
if ! mountpoint -q "$local_mount"; then
    echo "Mounting NFS share $nfs_server:$nfs_path ..."
    mkdir -p "$local_mount"
    mount -t nfs $nfs_server:$nfs_path $local_mount
    if [[ $? -ne 0 ]]; then
        echo "ERROR: Failed to mount NFS share"
        exit 1
    fi
fi

# Pick first available master node
for node in $master_nodes; do
    echo "Checking node $node..."
    if ssh -o BatchMode=yes -o ConnectTimeout=5 core@$node exit 2>/dev/null; then
        echo "Using master node $node"
        master_node=$node
        break
    else
        echo "Node $node not reachable"
    fi
done

# Exit if no node is available
if [[ -z "$master_node" ]]; then
    echo "ERROR: No master node available for backup"
    exit 1
fi

# Run etcd backup on the master node
echo "Running etcd backup on $master_node"
ssh core@$master_node "sudo /usr/local/bin/cluster-backup.sh $remote_backup_dir"

# Allow scp to fetch backup
ssh core@$master_node "sudo chmod -R 755 $remote_backup_dir"

# Ensure NFS backup directory exists
mkdir -p "$local_backup_dir"

# Copy backup to NFS
echo "Copying backup from $master_node to $local_backup_dir"
scp -r core@$master_node:$remote_backup_dir/* "$local_backup_dir/"
if [[ $? -ne 0 ]]; then
    echo "ERROR: Failed to copy backup from $master_node"
    exit 1
fi

# Cleanup master node backup directory
echo "Cleaning up backup files on $master_node"
ssh core@$master_node "sudo rm -rf $remote_backup_dir"

# Cleanup old backups from NFS (older than 7 days)
echo "Removing NFS backups older than 7 days"
find "$local_mount" -maxdepth 1 -type d -name 'etcd-backup-*' -mtime +7 -exec rm -rf {} \;

echo "ETCD backup completed successfully for $backup_date"
