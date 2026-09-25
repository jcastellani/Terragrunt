# ------------------------------------------------------------------------------------------------
# Custom EKS Auto Mode node pools.
#
# The built-in pools can't be edited (e.g. general-purpose is amd64-only), so anything else --
# like Graviton -- needs a NodePool of its own. Defaults mirror the built-in general-purpose pool,
# so a pool here differs from it only in what's overridden. Karpenter tries higher-weight pools
# first; the built-in pools have no weight (0), so any pool here is preferred over them and they
# act as the fallback.
# ------------------------------------------------------------------------------------------------
resource "kubernetes_manifest" "node_pool" {
  for_each = { for p in var.node_pools : p.name => p }

  manifest = {
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = each.key
    }
    spec = {
      weight = each.value.weight
      disruption = {
        budgets             = [{ nodes = "10%" }]
        consolidateAfter    = "30s"
        consolidationPolicy = "WhenEmptyOrUnderutilized"
      }
      template = {
        spec = {
          # Written the way the API server stores them, so they don't show up as a diff every plan.
          expireAfter            = "336h"
          terminationGracePeriod = "24h0m0s"
          nodeClassRef = {
            group = "eks.amazonaws.com"
            kind  = "NodeClass"
            name  = each.value.node_class_name
          }
          requirements = [
            { key = "karpenter.sh/capacity-type", operator = "In", values = each.value.capacity_types },
            { key = "eks.amazonaws.com/instance-category", operator = "In", values = each.value.instance_categories },
            { key = "eks.amazonaws.com/instance-generation", operator = "Gt", values = [tostring(each.value.min_instance_generation)] },
            { key = "kubernetes.io/arch", operator = "In", values = each.value.architectures },
            { key = "kubernetes.io/os", operator = "In", values = ["linux"] },
          ]
        }
      }
    }
  }
}
