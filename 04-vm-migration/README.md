# VMware to OpenShift Virtualization Migration (MTV)

End-to-end guide for migrating legacy VMware vSphere virtual machines into **Red Hat OpenShift Virtualization (CNV)** using the **Migration Toolkit for Virtualization (MTV) 2.10** Operator.

---

## 1. Architecture & Prerequisites

* **Operator:** Migration Toolkit for Virtualization (`mtv-operator`, channel `release-v2.10`) installed via OperatorHub into the `openshift-mtv` namespace.
* **Core CRDs Deployed:** `Provider`, `NetworkMap`, `StorageMap`, `Plan`, and `Migration`.
* **Network & Storage Readiness:**
  * Network connectivity established between the OpenShift worker/migration network and the VMware vCenter API (`https://<VCENTER_FQDN>/sdk`).
  * Target `NetworkAttachmentDefinition` (NAD) resources created on Linux bridges (`br0`) for VLAN-backed VM traffic.
  * Target OpenShift Data Foundation (ODF) or LVMS `StorageClass` configured (Replica-2) for persistent VM disks.
  * VMware Virtual Disk Development Kit (**VDDK**) init image mirrored to the internal registry for accelerated disk transfer.

---

## 2. Step-by-Step Migration Workflow

### Step 1: Verify MTV Operator Status
1. In the OpenShift Web Console, navigate to **Operators → Installed Operators** and select project `openshift-mtv`.
2. Confirm **Migration Toolkit for Virtualization Operator** shows **Succeeded** and **Virtualization → Migration for Virtualization** appears in the left navigation menu.

### Step 2: Add Source VMware vCenter Provider
1. Go to **Virtualization → Migration for Virtualization → Providers → Create provider**.
2. Select **VMware** as the provider type and configure:
   * **Provider resource name:** `<VCENTER_PROVIDER_NAME>` (e.g., `vcenter-ent`)
   * **Endpoint type:** `vCenter`
   * **URL:** `https://<VCENTER_FQDN>/sdk`
   * **VDDK init image:** `<MIRROR_REGISTRY_FQDN>:8443/mtv/vddk:<TAG>`
   * **Credentials:** Enter vCenter service account username and password (stored automatically as a Kubernetes `Secret`).
   * **TLS Certificate:** Provide the vCenter CA certificate or SHA-1 thumbprint.
3. Click **Create provider** and wait until the status changes to **Ready** and inventory discovery populates Datacenters, Clusters, Datastores, Networks, and VMs.

### Step 3: Create Target NetworkAttachmentDefinition (NAD)
Before mapping networks, create a `NetworkAttachmentDefinition` in the target VM namespace (for example, `vlan-<ID>`) mapped to bridge `br0` so migrated VMs retain Layer-2 VLAN connectivity.

### Step 4: Configure Network & Storage Mappings
1. **NetworkMap (`Maps → Network maps`):** Map source VMware port groups/VLANs to the corresponding OpenShift `NetworkAttachmentDefinition` (or Pod network).
2. **StorageMap (`Maps → Storage maps`):** Map source VMware VMFS/NFS datastores to the target OpenShift **ODF / LVMS `StorageClass`**.

### Step 5: Create and Execute the Migration Plan
1. Navigate to **Migration for Virtualization → Migration plans → Create migration plan**.
2. **General & VMs:** Select the source vCenter provider, choose the target OpenShift namespace, and filter/select the target virtual machines from the discovered inventory.
3. **Network & Storage Maps:** Attach the `NetworkMap` and `StorageMap` created in Step 4.
4. **Migration Type & Options:**
   * Select **Cold migration** (shuts down source VM before final disk copy) or **Warm migration** (uses VMware Changed Block Tracking for minimal cutover downtime).
   * Enable **Preserve static IPs** (for Windows VMs) and verify **Root device** selection.
5. Click **Create plan**, then click **Start** to execute the migration and monitor disk transfer progress until the VMs boot natively in **Virtualization → VirtualMachines**.
