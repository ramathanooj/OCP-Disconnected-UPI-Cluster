# RHACM Disaster Recovery (DRPolicy) & ODF Regional DR (RDR)

End-to-end configuration and failover/relocation workflow for **Red Hat Advanced Cluster Management (RHACM)** and **OpenShift Data Foundation (ODF) Regional Disaster Recovery (RDR)** across Production (DC) and Disaster Recovery (DR) OpenShift Virtualization clusters.

---

## 1. Architecture Overview

* **Hub Orchestration:** RHACM Hub Cluster manages lifecycle, governance, Submariner networking, and Ramen/ODF DR orchestration across paired Primary (DC) and Secondary (DR) clusters.
* **Inter-Cluster Networking (Submariner):** Broker-based Submariner deployment (`stable-0.21`) configured for air-gapped environments to establish encrypted tunnels between DC and DR clusters without Globalnet.
* **Storage & Metadata Replication:**
  * **ODF Async Block Replication:** Replicates Ceph RBD VM disks (`ocs-virt-pool-replica-2`) on a 5-minute or 15-minute `DRPolicy` schedule.
  * **OADP / Velero + Ramen:** Backs up Kubernetes/KubeVirt object metadata to NooBaa S3 object buckets (`s3profile-dc` / `s3profile-dr`) for automated failover and relocation.

---

## 2. Step-by-Step DR & RDR Configuration

### Phase 1: Import Clusters & Configure Submariner
1. **Import Managed Clusters:** Generate the import command on the RHACM Hub and apply the Klusterlet manifests on both Primary (`<DC_CLUSTER>`) and Secondary (`<DR_CLUSTER>`) clusters until both show **Ready**.
2. **Deploy Submariner Broker & Add-ons:** Apply `01-submariner-broker.yaml` on the Hub (`dc-dr-cluster-broker` namespace) and deploy `ManagedClusterAddOn` + `SubmarinerConfig` (`airGappedDeployment: true`) for both clusters.
3. **Exchange Ingress CA Certificates:** Extract the default ingress CA certificates from both clusters and combine them into the `rdr-ca-bundle` ConfigMap in `openshift-config` on the Hub:
bash
oc get cm default-ingress-cert -n openshift-config-managed -o jsonpath="{['data']['ca-bundle.crt']}" > primary.crt
oc get cm default-ingress-cert -n openshift-config-managed -o jsonpath="{['data']['ca-bundle.crt']}" > secondary.crt
### Phase 2: Validate ODF RDR Prerequisites & Install Orchestrator
1. Verify Submariner connectivity and ODF/NooBaa health on both managed clusters:
bash
odf get dr-prereq


### F. Detailed OADP Secrets & DataProtectionApplication (DPA) Validation
Run these checks on both Production (`<DC_CLUSTER>`) and Disaster Recovery (`<DR_CLUSTER>`) clusters to verify S3 repository credentials and Velero reconciliation:

```bash
$ oc get secrets -n openshift-adp
NAME                                       TYPE     DATA   AGE
v260edbcc3c75517b06666ff202f9b28b7e69973   Opaque   1      43d
v71057e32e2ad2f48ed691d7833c856d6a0c354f   Opaque   1      53d
vb90f799efa5786cb7b1a8f658a5fe98908f44ef   Opaque   1      53d
vde456f57bd346c5b2d3bca45a9975b2a34f95e2   Opaque   1      43d
velero-repo-credentials                    Opaque   1      55d

$ oc get DataProtectionApplication -A
NAMESPACE       NAME     RECONCILED   AGE
openshift-adp   velero   True         41s

$ oc get pods,dpa -n openshift-adp
NAME                                                    READY   STATUS    RESTARTS   AGE
pod/openshift-adp-controller-manager-564765cdfd-fhpmp   1/1     Running   0          21h
pod/velero-5864fc476d-jfnhw                             1/1     Running   0          80s

NAME                                                    RECONCILED   AGE
dataprotectionapplication.oadp.openshift.io/velero      True         80s
