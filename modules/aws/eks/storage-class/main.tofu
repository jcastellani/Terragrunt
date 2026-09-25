# ------------------------------------------------------------------------------------------------
# StorageClass for EKS Auto Mode's built-in EBS support.
#
# Auto Mode only provisions volumes for the ebs.csi.eks.amazonaws.com provisioner. The gp2 class
# EKS ships uses the old in-tree kubernetes.io/aws-ebs provisioner, which needs the self-managed
# EBS CSI driver Auto Mode doesn't install, so PVCs using it stay Pending forever.
# ------------------------------------------------------------------------------------------------
resource "kubernetes_storage_class_v1" "this" {
  metadata {
    name = var.name
    annotations = {
      # PVCs that don't name a StorageClass get this one.
      "storageclass.kubernetes.io/is-default-class" = tostring(var.is_default)
    }
  }

  storage_provisioner = "ebs.csi.eks.amazonaws.com"
  # Create the volume only once a pod is scheduled, in that pod's AZ (EBS volumes are zonal).
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true
  reclaim_policy         = var.reclaim_policy

  parameters = {
    type      = var.volume_type
    encrypted = "true"
  }

  # Only Auto Mode nodes can attach volumes from this provisioner.
  allowed_topologies {
    match_label_expressions {
      key    = "eks.amazonaws.com/compute-type"
      values = ["auto"]
    }
  }
}
