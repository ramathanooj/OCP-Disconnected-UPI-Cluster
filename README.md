# OCP Virtualization Cluster Implementation

Deployment, disconnected installation, minor-version upgrade, and Day-2 operational configurations for an enterprise **Red Hat OpenShift Container Platform (OCP) 4.19** virtualization cluster on bare-metal infrastructure.

---

## Architecture Overview

* **Platform:** Red Hat OpenShift Container Platform `4.19` (Upgraded from `4.19.3` to `4.19.17`)
* **Deployment Model:** Disconnected User-Provisioned Infrastructure (UPI) on Bare Metal
* **Compute & Control Plane:**
  * **1 Utility Node (KVM Host):** Hosts Bastion VM, Mirror Registry VM, and temporary Bootstrap VM
  * **3 Control Plane (Master) Nodes:** Bare-metal servers running RHCOS with `etcd` HA
  * **Compute (Worker) Nodes:** Bare-metal servers running RHCOS for OpenShift Virtualization (CNV) workloads
* **Storage:** Red Hat OpenShift Data Foundation (ODF) with Replica-2 & SAN storage integration
* **Networking:** OVN-Kubernetes with LACP NIC bonding (`802.3ad`), VLAN tagging, and Linux bridges (`br0`) managed via NMState/NNCP for VM connectivity
* **Load Balancing:** External F5 Load Balancer (TCP passthrough for API `6443`, Machine Config `22623`, and Ingress `443`)

---

## Implementation Workflow

### Phase 1: Utility Node & Disconnected Mirror Registry
1. **KVM Host Setup:** Configured bridged networking (`br-bond0`) on the RHEL 9.x Utility Server and provisioned three KVM virtual machines: `bastion`, `mirror`, and `bootstrap`.
2. **Mirror Registry Configuration:**
   * Deployed a local container registry on port `8443/tcp` backed by dedicated LVM storage (`/var/lib/registry`).
   * Defined required OCP `4.19.17` release payloads and Operators (OpenShift Virtualization, ODF, MTV, NMState, Logging, Loki, ACM, Submariner) in `imageset-config.yaml`.
   * Mirrored release images and Operator catalogs to disk and pushed them to the internal registry using `oc-mirror`:
     ```bash
     oc mirror --config=imageset-config.yaml file:///image/ --max-per-registry=40 --source-skip-tls --dest-skip-tls
     oc-mirror --from mirror_seq1_000000.tar docker://<MIRROR_REGISTRY_FQDN>:8443
     ```
   * Verified mirrored repositories and tags using `skopeo list-tags`.

### Phase 2: Bastion & Disconnected Cluster Installation (UPI)
1. **Bastion Preparation:** Installed `oc`, `openshift-install`, and Apache HTTPD (`/var/www/html/ignitions`) to serve Ignition files during node provisioning.
2. **Manifests & Ignition Generation:**
   * Configured `install-config.yaml` with `OVNKubernetes`, internal `ImageContentSources`, and the mirror registry's custom CA trust bundle.
   * Generated manifests and Ignition configs:
     ```bash
     ./openshift-install create manifests
     ./openshift-install create ignition-configs
     ```
3. **Node Provisioning (RHCOS):**
   * Booted the KVM **Bootstrap** VM via RHCOS Live ISO and installed with `bootstrap.ign`.
   * Booted bare-metal **Master** and **Worker** nodes via BMC/iLO virtual media, configured bonded VLAN interfaces, and installed RHCOS pointing to `master.ign` and `worker.ign` via `coreos-installer`[cite: 2].
   * Approved pending node Certificate Signing Requests (`oc adm certificate approve`) and verified all Cluster Operators (`oc get co`) and MachineConfigPools (`oc get mcp`) reached a healthy `Ready` state[cite: 2].

### Phase 3: Cluster Upgrade (`4.19.3` → `4.19.17`)
1. Mirrored the `4.19.17` release payload and updated `CatalogSource` / `ImageContentSourcePolicy` resources on the cluster[cite: 2].
2. **ODF Replica-2 Upgrade Procedure:** Paused all MachineConfigPools (MCPs) prior to initiating the upgrade, then unpaused and drained sequentially in order: **Master → ODF → Worker**[cite: 2].
3. Triggered the disconnected upgrade using the mirrored release digest:
   ```bash
   oc adm upgrade --allow-explicit-upgrade \
     --to-image <MIRROR_REGISTRY_FQDN>:8443/ocp41917/openshift/release-images@sha256:<RELEASE_SHA256>

---


---

## Reference Documentation

* [OCP Cluster Config & Consulting Engagement Report (Google Drive — Restricted Access)](https://drive.google.com/file/d/1wTaeicScnjbBnKtRENw9S4n6Iw9_nsUN/view?usp=drive_link)

---

## Reference Documentation

* [OCP Cluster Config & Consulting Engagement Report (Google Drive — Restricted Access)](https://drive.google.com/file/d/1wTaeicScnjbBnKtRENw9S4n6Iw9_nsUN/view?usp=drive_link)
